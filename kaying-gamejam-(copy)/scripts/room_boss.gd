# res://scenes/room_boss.gd
extends Node2D
class_name RoomBoss

@onready var debate_manager: DebateManager = $DebateManager
@onready var boss_spawn_point: Node2D = $BossSpawn  # 必须存在！

var game_manager: GameManager = null


func _ready():
	game_manager = get_node_or_null("/root/GameManager")
	if not is_instance_valid(game_manager):
		printerr("【RoomBoss】未找到 GameManager！")
		return

	# 设置当前房间容器（用于后续生成 Boss）
	game_manager.set_current_node_container(self)

	# 【关键】暂停游戏世界（冻结 Player、敌人等）
	get_tree().paused = true

	# 启动辩论
	if is_instance_valid(debate_manager):
		debate_manager.debate_ended.connect(_on_debate_finished)
		debate_manager.start_debate()
	else:
		printerr("【RoomBoss】未找到 DebateManager，跳过辩论")
		var start_battle = true
		_on_debate_finished(start_battle)


func _on_debate_finished(start_battle: bool):
	# 恢复游戏世界
	get_tree().paused = false

	# 注意：Boss 不在这里生成！
	# 它已在 DebateManager._end_debate() → GameManager.spawn_boss_after_debates() 中生成

	if not start_battle:
		# 全胜：直接进入下一房间（无战斗）
		if game_manager:
			game_manager._load_next_room(true)

	# 清理 DebateManager
	if is_instance_valid(debate_manager):
		debate_manager.queue_free()
		debate_manager = null
