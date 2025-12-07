# Room_Guard.gd (用于生存挑战房间的根节点)
extends Node2D
class_name RoomSurvival

@onready var spawner: EnemySpawner = $EnemySpawner # 确保您的场景中有 EnemySpawner 节点
@onready var base_station: BaseStation = $BaseStation # 确保您的场景中有 BaseStation 节点


func _ready():
	var gm = get_node_or_null("/root/GameManager")
	if gm:
		gm.set_current_node_container($Node2D)
	#if is_instance_valid(spawner):
		#spawner.bake_safe_spawn_points()
	# 1. 房间启动时，将 Spawner 注入 BaseStation
	if is_instance_valid(spawner) and is_instance_valid(base_station):
		base_station.spawner = spawner
		# 确保 Spawner 初始是停止的，等待玩家互动
		spawner.stop_spawning() 
		gm.show_notification("看来这就是少女心房前的最后一战了，启动基站打开大门吧！")
	else:
		printerr("错误: 场景中缺少 EnemySpawner 或 BaseStation 节点！")
	
	
