extends TransmitterNode 
class_name PowerSourceNode

# 🟢 新增开关：是否为出口/终点节点
@export var is_exit_node: bool = false
var gm = null
var has_pass = false


func _ready():
	# 1. 运行父类初始化 (获取引用、加入组、设置 PointLight2D 等)
	super._ready() 
	gm = get_node_or_null("/root/GameManager")
	# 2. 静态设置：不可移动、不可回收
	velocity = Vector2.ZERO
	remove_from_group(RECYCLE_GROUP) 
	
	# 3. 根据类型初始化供电状态
	if is_exit_node:
		power_state = false  # 终点：初始无电
		source_node = null
	else:
		power_state = true   # 起点：初始有电
		source_node = null

	# ✅ 4. 初始化 PointLight2D 开关状态（关键！）
	if is_instance_valid(point_light):
		point_light.enabled = power_state

	# 5. 刷新连线与视觉
	_check_transmission()
	_update_visualization()
	
	# 6. 起点电源不显示交互提示
	if not is_exit_node:
		show_interaction_prompt(false)
		



# --- 交互控制 ---

func show_interaction_prompt(show: bool):
	var should_show = show and is_exit_node and power_state
	super.show_interaction_prompt(should_show)


func interact(player):
	
	
	if is_exit_node and power_state:
		show_interaction_prompt(false)
		
		if gm:
			print("交互ok")
			gm.go_to_next_room()
	# 否则无操作


func is_ready_for_interaction() -> bool:
	
	return is_exit_node and power_state


# --- 供电逻辑覆盖 ---
func receive_power(new_state: bool, new_source: TransmitterNode = null):
	# 只有终点节点需要响应外部供电
	if is_exit_node:
		# 直接调用父类方法 → 它会自动处理：
		# - 更新 power_state
		# - 开关 PointLight2D
		# - 更新连线和可视化
		super.receive_power(new_state, new_source)
	else:
		# 起点电源不应被外部供电（保持常亮）
		pass
