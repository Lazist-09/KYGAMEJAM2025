# room_puzzle.gd
extends Node2D
class_name RoomPuzzle

# --- 节点引用 ---
@onready var player = $Player
@onready var spawner: EnemySpawner = $EnemySpawner # 💡 明确类型

# 🔴 关键：房间内的出口节点引用 (假设它是 PowerSourceNode)
@export var exit_node: PowerSourceNode = null 


func _ready():
	var gm = get_node_or_null("/root/GameManager")
	if gm:
		
		gm.set_current_node_container($Node2D)
	# 1. 启动逻辑
	#if is_instance_valid(spawner):
		#spawner.bake_safe_spawn_points() # 这会填充 spawner.baked_spawn_points 数组
	# 2. 检查是否是解密房间，并启动持续生成
	if "puzzle" in name: 
		# 【修改核心】: 动态设置 Spawner 属性为 -1 (持续生成)
		spawner.enemies_to_spawn_total = -1 
		# 【修改核心】: 移除参数
		spawner.start_spawning() 
	
	# 3. 如果是精英房，启动有限波次或立即生成
	if "elite" in name:
		# 【推荐】: 假设精英房只刷一波，总数可以在编辑器中设置，
		# 或者这里设置一个有限值 (例如 10 个)，然后启动。
		# spawner.enemies_to_spawn_total = 10 
		spawner.start_spawning() # 【修改核心】: 移除参数


func _process(_delta):
	# 核心逻辑：持续检查解密是否完成，以便停止生成小怪
	if is_instance_valid(exit_node) and is_instance_valid(spawner) and spawner.is_active:
		print("bbb")
		# 假设 PowerSourceNode (出口节点) 通电后，其 'power_state' 为 true
		if exit_node.power_state:
			print("aaa")
			# 【补全核心】: 当出口节点有电且 Spawner 仍在运行时，停止小怪生成
			spawner.stop_spawning()
			var gm = get_node_or_null("/root/GameManager")
			gm.show_notification("电源已经连通，快去下一个房间吧！")
