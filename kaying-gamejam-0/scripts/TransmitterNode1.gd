# TransmitterNode.gd
extends Area2D
class_name TransmitterNode1

# --- 属性设置 ---
const ATTACH_SPEED = 600 # 初始发射速度
@export var MAX_RANGE = 300.0 :set = _set_max_range    # 连线范围半径 (与 RangeArea 的 CollisionShape2D 匹配)
const RECYCLE_GROUP = "RecyclableNode" # 用于玩家回收的组

var GRAVITY = ProjectSettings.get_setting("physics/2d/default_gravity")
var is_attached = false
var velocity = Vector2.ZERO
var power_state = false # 当前节点是否有电
var source_node = null  # <-- 供电来源节点（上游）
var target_node = null  # <--连接的目标节点（下游）

# --- 节点引用 ---
@onready var sprite = $Sprite2D
@onready var range_area = $RangeArea
@onready var range_line = $RangeLine # 
@onready var line_2d = $Line2D
@onready var ray_cast = $RayCast2D # 只需要一个 RayCast，我们会在代码中移动它
@onready var interaction_prompt = $InteractionPrompt # 假设这是用于显示 "按E回收" 的 Sprite 或 Label
@onready var range_area_shape = $RangeArea/CollisionShape2D # 用于范围检测的形状
@onready var node_attachment_shape = $Body # 假设用于附着的 Shape
# -----------------

# 在 MAX_RANGE 属性被修改时自动调用
func _set_max_range(new_value: float):
	MAX_RANGE = new_value
	# 确保节点已准备好（在场景树中）再调用更新函数
	if is_inside_tree():
		_update_range_size()

# 集中更新所有依赖 MAX_RANGE 的组件
func _update_range_size():
	# 1. 更新 RangeArea 的碰撞形状半径
	if is_instance_valid(range_area_shape) and range_area_shape.shape is CircleShape2D:
		range_area_shape.shape.radius = MAX_RANGE

	# 2. 更新 RangeLine 的可视化圆圈
	_generate_circle_line()

func _ready():
	add_to_group("Puzzle_Node") # 加入到节点组
	add_to_group(RECYCLE_GROUP) # 加入到可回收组
	# 设置 RangeArea 的形状半径 (如果未在编辑器中设置)
	# 设置 RangeArea 的 CollisionShape2D 半径
	if range_area.get_child_count() > 0:
		var collision_shape = range_area.get_child(0)
		if collision_shape is CollisionShape2D and collision_shape.shape is CircleShape2D:
			collision_shape.shape.radius = MAX_RANGE
			
	# 初始化 RangeLine 的点以形成一个圆
	_generate_circle_line()
	
	# 连接 RangeArea 的信号
	range_area.body_entered.connect(_on_range_area_body_entered)
	range_area.body_exited.connect(_on_range_area_body_exited)

func _generate_circle_line():
	# 生成一个圆的 Line2D 点
	var num_segments = 32 # 圆的平滑度
	var points = PackedVector2Array()
	for i in range(num_segments + 1):
		var angle = i * (TAU / num_segments) # TAU 是 2 * PI
		var x = MAX_RANGE * cos(angle)
		var y = MAX_RANGE * sin(angle)
		points.append(Vector2(x, y))
	range_line.points = points

func _on_range_area_body_entered(body: Node2D):
	# 当玩家进入范围时
	if body.is_in_group("player"): # 假设玩家被添加到 "player" 组
		range_line.visible = true

func _on_range_area_body_exited(body: Node2D):
	# 当玩家离开范围时
	if body.is_in_group("player"):
		range_line.visible = false


# --- 游戏循环：附着后的连线和传输逻辑 ---

func _process(delta):
	if is_attached:
		_check_transmission()
		_update_visualization()
	else:
		# 节点被发射时的移动逻辑
		global_position += velocity * delta
		velocity.y += GRAVITY * delta

# --- 碰撞/附着逻辑 ---

# 玩家发射子弹后，连接到 Area2D 的 body_entered 信号
func _on_body_entered(body: Node2D) -> void:
	if is_attached:
		return
		
	# 假设静态碰撞体（TileMap/StaticBody2D）位于 World Layer
	if body.is_in_group("World") or body is StaticBody2D: 
		is_attached = true
		velocity = Vector2.ZERO
		# 附着到世界 (将其父节点设置为当前场景根节点或一个 StaticBody2D)
		# ⚠️ 注意：为了简化，这里只停止移动，保持在当前位置


# --- 连线和传输核心逻辑 ---

func _check_transmission():
	# 只有在有电且附着时才尝试传输
	if not power_state or not is_attached:
		# 即使没电，也要确保下游断开（防止在某些情况下残留target_node）
		if is_instance_valid(target_node):
			# 传 false 和 null 表示断电且没有新的电源来源
			target_node.receive_power(false, null) 
			target_node = null
		_update_visualization()
		return

	# --- 1. 检查当前连线是否有效 (维护连线) ---
	if is_instance_valid(target_node):
		var target_pos = target_node.global_position
		var distance_sq = global_position.distance_squared_to(target_pos)

		# 1a. 超出范围或被遮挡，则断开
		# 检查距离和视线遮挡，传入 target_node 自身以排除它作为障碍物
		if distance_sq > MAX_RANGE * MAX_RANGE or _is_line_of_sight_blocked(target_pos, target_node):
			target_node.receive_power(false, null)
			target_node = null # 断开连线
			# 🚨 断开后，代码继续向下运行，立即搜索新目标
		else:
			# 1b. 连线有效，确保目标持续通电
			# target_node.receive_power(true, self) # 保持通电，其实在 target_node 自身逻辑中可以维护
			_update_visualization() # 更新连线显示
			return # 连线有效，本帧无需搜索新目标

	# --- 2. 搜索并建立新连线 (仅当 target_node == null 时执行) ---
	
	var overlaps = range_area.get_overlapping_areas() 
	var closest_unpowered_node: TransmitterNode = null
	var min_distance_sq = INF

	for area in overlaps:
		# 确保物体是另一个节点，并且不是自身
		if area is TransmitterNode and area != self: 
			
			# 🚨 核心逻辑：只连接未通电的节点
			# 并且检查该节点尚未被其他节点供电 (source_node == null)，以确保连接链清晰
			if not area.power_state and area.source_node == null: 
				
				var target_pos = area.global_position
				var distance_sq = global_position.distance_squared_to(target_pos)
				
				# 2a. 检查视线遮挡，传入 area 自身以排除它作为障碍物
				if not _is_line_of_sight_blocked(target_pos, area):
					if distance_sq < min_distance_sq:
						min_distance_sq = distance_sq
						closest_unpowered_node = area
	
	# 3. 找到最近的有效目标，建立连线
	if is_instance_valid(closest_unpowered_node):
		target_node = closest_unpowered_node
		
		# 🚨 关键：给新目标通电，并告诉它“我的电源是你（self）”
		target_node.receive_power(true, self) 
		
	


# 使用 RayCast2D 检测起点和终点之间是否有碰撞体遮挡 (世界几何体)
# node_to_ignore: 在检测时要忽略的节点（即目标节点本身）
func _is_line_of_sight_blocked(target_pos: Vector2, node_to_ignore: Node = null) -> bool:
	ray_cast.global_position = global_position
	# 向量方向和长度
	ray_cast.target_position = to_local(target_pos)
	
	# 仅检测世界几何体 (假设世界几何体在 Layer 1)
	ray_cast.set_collision_mask_value(1, true) 
	
	ray_cast.force_raycast_update()
	
	# 如果击中了任何东西...
	if ray_cast.is_colliding():
		var collider = ray_cast.get_collider()
		
		# ...且击中的不是我们想要忽略的节点 (即障碍物)
		if collider != node_to_ignore:
			return true
			
	return false # 没有碰撞，或碰撞了目标节点本身，不视为阻挡

# --- 视觉反馈 ---

func _update_visualization():
	# 绘制连线
	line_2d.clear_points()
	if is_instance_valid(target_node):
		line_2d.add_point(Vector2.ZERO)
		line_2d.add_point(to_local(target_node.global_position))
		# 💡 根据 power_state 改变 Line2D 的颜色
		line_2d.default_color = Color.GREEN if power_state else Color.YELLOW
	
	# 🔴 范围提示逻辑
	# 您可以在这里添加代码来显示或隐藏 RangeArea 对应的 Sprite/Shape
	# 仅当玩家靠近时：如果玩家在 RangeArea 内，显示范围提示。
	pass

# --- 接收/传输电能 ---

# 外部节点调用此函数来激活或取消激活供电
func receive_power(new_state: bool, new_source: TransmitterNode = null): 
	
	# 1. 通电时，如果状态和来源都没有变化，则不做任何操作
	if power_state == true and source_node == new_source and power_state == new_state:
		return
		
	# 2. 状态从有电变为无电时，需要断开下游连线（递归断电）
	if power_state == true and new_state == false:
		if is_instance_valid(target_node):
			# 递归调用下游节点的断电逻辑
			target_node.receive_power(false, null) 
			target_node = null # 清除下游引用
	
	# 3. 更新电能状态和来源
	power_state = new_state
	
	source_node = new_source

	
	# 4. 视觉反馈更新 (可选：例如改变颜色)
	_update_visualization()
	# ...
	
	# 5. 如果刚通电，立即尝试连接下游节点
	# 这能确保电流能立即沿着链条传下去
	if power_state:
		_check_transmission()
		
	_update_visualization() # 确保连线和节点颜色立即更新

# 初始供电设置 (如果这是初始供电节点)
func set_initial_power(status: bool):
	power_state = status
	
# --- 回收逻辑 ---

func show_interaction_prompt(show: bool):
	# 🔴 在这里实现显示/隐藏 "按F/E回收" 的 Sprite 或 Label
	if is_instance_valid(interaction_prompt):
		interaction_prompt.visible = show
	pass # 替换为实际的提示逻辑
	
func interact(player_node: CharacterBody2D):
	
	# 1. 🚨 核心修复：立即停止处理！防止“僵尸重连”
	# 这行代码禁止 _process 函数在这一帧继续运行
	set_process(false) 
	
	# 2. 逻辑上立即把自己设为无电
	# 这样即使其他函数被调用，也会被 if not power_state 拦截
	power_state = false 
	
	# 3. 通知下游节点 (C) 立即断电
	if is_instance_valid(target_node):
		# target_node (C) 收到 false 信号，触发递归断电
		target_node.receive_power(false, null)
		target_node = null 
		
	# 4. 通知上游节点 (A) (可选但推荐)
	# 主动告诉上游断开，不要等到下一帧
	if is_instance_valid(source_node):
		source_node.target_node = null
		# 让上游在下一帧去处理重连，不要在这里强制调用 _check_transmission

	# 5. 增加资源
	if is_instance_valid(get_node_or_null("/root/GameManager")):
		GameManager.add_nodes(1)
		
	# 6. 移除自身
	queue_free()
	

func recycle():
	# 播放回收动画/音效
	queue_free()
