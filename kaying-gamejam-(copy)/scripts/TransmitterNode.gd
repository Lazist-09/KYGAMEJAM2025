# TransmitterNode.gd
extends Area2D
class_name TransmitterNode

# --- 属性设置 ---
const ATTACH_SPEED = 600
@export var MAX_RANGE = 300.0 : set = _set_max_range
const RECYCLE_GROUP = "RecyclableNode"

var GRAVITY = ProjectSettings.get_setting("physics/2d/default_gravity")
var velocity = Vector2.ZERO
var power_state = false
var source_node = null
var target_node = null

# --- 节点引用 ---
@onready var sprite = $Sprite2D
@onready var range_area = $RangeArea
@onready var range_line = $RangeLine
@onready var line_2d = $Marker2D/Line2D
@onready var ray_cast = $Marker2D/RayCast2D
@onready var interaction_prompt = $InteractionPrompt
@onready var range_area_shape = $RangeArea/CollisionShape2D
@onready var node_attachment_shape = $Body
@onready var connection_point_marker = $Marker2D
@onready var point_light: PointLight2D = $PointLight2D  # 必须存在名为 PointLight2D 的子节点

# 光贴图原始尺寸（64x64 PNG）
const BASE_LIGHT_TEXTURE_SIZE = 64.0


func _set_max_range(new_value: float):
	MAX_RANGE = new_value
	if is_inside_tree():
		_update_range_size()


func _update_range_size():
	# 更新碰撞体半径
	if is_instance_valid(range_area_shape) and range_area_shape.shape is CircleShape2D:
		range_area_shape.shape.radius = MAX_RANGE

	# 更新可视化圆圈
	_generate_circle_line()

	# ✅ 同步光照“范围”：通过 texture_scale 缩放 64x64 贴图
	if is_instance_valid(point_light):
		var scale = MAX_RANGE / BASE_LIGHT_TEXTURE_SIZE
		point_light.texture_scale = scale


func _ready():
	add_to_group("Puzzle_Node")
	add_to_group(RECYCLE_GROUP)
	
	# 初始化 PointLight2D
	if is_instance_valid(point_light):
		point_light.enabled = false
		var scale = MAX_RANGE / BASE_LIGHT_TEXTURE_SIZE
		point_light.texture_scale = scale 
		
	
	_update_range_size()
	
	_generate_circle_line()
	range_area.body_entered.connect(_on_range_area_body_entered)
	range_area.body_exited.connect(_on_range_area_body_exited)
	
	if is_instance_valid(interaction_prompt):
		interaction_prompt.visible = false
	
	_check_transmission()
	_update_visualization()


func _generate_circle_line():
	var num_segments = 32
	var points = PackedVector2Array()
	for i in range(num_segments + 1):
		var angle = i * (TAU / num_segments)
		var x = MAX_RANGE * cos(angle)
		var y = MAX_RANGE * sin(angle)
		points.append(Vector2(x, y))
	range_line.points = points
	


func _on_range_area_body_entered(body: Node2D):
	if body.is_in_group("player"):
		range_line.visible = true


func _on_range_area_body_exited(body: Node2D):
	if body.is_in_group("player"):
		range_line.visible = false


func _process(delta):
	_check_transmission()
	_update_visualization()


func _check_transmission():
	if not power_state:
		if is_instance_valid(target_node):
			target_node.receive_power(false, null)
			target_node = null
		_update_visualization()
		return

	if is_instance_valid(target_node):
		var target_pos = target_node.connection_point_marker.global_position
		var distance_sq = global_position.distance_squared_to(target_pos)

		if distance_sq > MAX_RANGE * MAX_RANGE or _is_line_of_sight_blocked(target_pos, target_node):
			target_node.receive_power(false, null)
			target_node = null
		else:
			_update_visualization()
			return

	var overlaps = range_area.get_overlapping_areas()
	var closest_unpowered_node: TransmitterNode = null
	var min_distance_sq = INF

	for area in overlaps:
		if area is TransmitterNode and area != self:
			if not area.power_state and area.source_node == null:
				var target_pos = area.connection_point_marker.global_position
				var distance_sq = global_position.distance_squared_to(target_pos)
				if not _is_line_of_sight_blocked(target_pos, area):
					if distance_sq < min_distance_sq:
						min_distance_sq = distance_sq
						closest_unpowered_node = area

	if is_instance_valid(closest_unpowered_node):
		target_node = closest_unpowered_node
		target_node.receive_power(true, self)


func _is_line_of_sight_blocked(target_pos: Vector2, node_to_ignore: Node = null) -> bool:
	ray_cast.global_position = global_position
	var target_vector = target_pos - global_position
	ray_cast.target_position = target_vector.rotated(-rotation)
	ray_cast.set_collision_mask_value(1, true)
	ray_cast.force_raycast_update()

	if ray_cast.is_colliding():
		var collider = ray_cast.get_collider()
		if collider != node_to_ignore:
			return true
	return false


func _update_visualization():
	line_2d.clear_points()
	if is_instance_valid(target_node):
		line_2d.add_point(Vector2.ZERO)
		var target_global_pos = target_node.connection_point_marker.global_position
		var current_global_pos = connection_point_marker.global_position
		var world_vector = target_global_pos - current_global_pos
		var corrected_local_vector = world_vector.rotated(-rotation)
		line_2d.add_point(corrected_local_vector)


func receive_power(new_state: bool, new_source: TransmitterNode = null):
	if power_state == true and source_node == new_source and power_state == new_state:
		return

	if power_state == true and new_state == false:
		if is_instance_valid(target_node):
			target_node.receive_power(false, null)
			target_node = null

	power_state = new_state
	source_node = new_source

	# ✅ 控制光源开关
	if is_instance_valid(point_light):
		point_light.enabled = power_state

	_update_visualization()

	if power_state:
		_check_transmission()


func set_initial_power(status: bool):
	power_state = status


func show_interaction_prompt(show: bool):
	if is_instance_valid(interaction_prompt):
		interaction_prompt.visible = show


func interact(player_node: CharacterBody2D):
	set_process(false)
	power_state = false

	if is_instance_valid(target_node):
		target_node.receive_power(false, null)
		target_node = null

	if is_instance_valid(source_node):
		source_node.target_node = null

	if is_instance_valid(get_node_or_null("/root/GameManager")):
		GameManager.add_nodes(1)

	queue_free()


func is_ready_for_interaction() -> bool:
	return true


func recycle():
	queue_free()
