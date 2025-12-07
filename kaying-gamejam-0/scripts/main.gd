# res://scenes/Main.gd
extends Node

@onready var ui_container = $UI
@onready var room_container = $WorldContainer
@onready var Aways_ui = $AwaysUI

var evidence_ui_instance: Control = null
var fight_ui_instance: Control = null
var player_instance: CharacterBody2D = null  # 👈 全局唯一玩家



func _ready():
	var cursor_texture = preload("res://resourses/aaa.png")
	
	# 设置为默认鼠标形状（0 表示 ARROW）
	Input.set_custom_mouse_cursor(cursor_texture, Input.CURSOR_ARROW)
	
	load_ui("res://scenes/mainmenu.tscn")


# ===== 玩家管理 =====
# Main.gd

func _create_player():
	if player_instance == null:
		var player_scene = preload("res://scenes/player.tscn")
		player_instance = player_scene.instantiate()
		room_container.add_child(player_instance)
		
		var gm = get_node_or_null("/root/GameManager")
		if gm:
			gm.set_player_node(player_instance)
		print("【Main】✅ 全局玩家已创建并注册")

# 新增：重置已有玩家（不重建）
func reset_player():
	if player_instance != null:
		player_instance.set_process(true)
		player_instance.set_physics_process(true)
		player_instance.set_process_input(true)
		player_instance.show()
		if player_instance.has_method("reset"):
			player_instance.call("reset")
		else:
			player_instance.visible = true  # 至少显示
		# 重置位置？可选
		# player_instance.global_position = Vector2(160, 240)
	else:
		_create_player()


# ===== UI 管理（保持不变）=====
func ensure_evidence_ui_loaded() -> Control:
	if evidence_ui_instance == null:
		var ui_scene = preload("res://ui/evidence_ui.tscn")
		evidence_ui_instance = ui_scene.instantiate()
		print("【DEBUG】正在添加 EvidenceUI 到 Main")
		Aways_ui.add_child(evidence_ui_instance)
		evidence_ui_instance.visible = false
		GameManager.evidence_ui = evidence_ui_instance
	else:
		print("【DEBUG】EvidenceUI 已存在")
	return evidence_ui_instance

func ensure_fight_ui_loaded() -> Control:
	if fight_ui_instance == null:
		var ui_scene = preload("res://ui/fight_ui.tscn")
		fight_ui_instance = ui_scene.instantiate()
		print("【DEBUG】正在添加 fightUI 到 Main")
		Aways_ui.add_child(fight_ui_instance)
		fight_ui_instance.visible = false
		GameManager.fight_ui = fight_ui_instance
	else:
		print("【DEBUG】fightUI 已存在")
	return fight_ui_instance

func ensure_result_ui_loaded() -> Control:
	if not Aways_ui.has_node("ResultUI"):
		var scene = preload("res://scenes/result_ui.tscn")
		var result_ui = scene.instantiate()
		result_ui.name = "ResultUI"  # 👈 关键！命名以便查找
		Aways_ui.add_child(result_ui)
		print("【DEBUG】ResultUI 已加载到 AwaysUI")
		return result_ui
	else:
		return Aways_ui.get_node("ResultUI")

func load_ui(scene_path: String):
	clear_ui()
	var scene = load(scene_path).instantiate()
	ui_container.add_child(scene)

func clear_ui():
	for child in ui_container.get_children():
		child.queue_free()

# Main.gd

func start_game():
	if player_instance == null:
		_create_player()
	else:
		
		
		reset_player()# 👈 关键：重用但重置

	ensure_fight_ui_loaded()
	if fight_ui_instance:
		fight_ui_instance.visible = true

	# 确保玩家在房间中可见
	if player_instance:
		player_instance.show()
	
	# 加载第一个房间（由 GameManager 控制）
	# 注意：此时 GameManager 已调用 _load_next_room()

# ===== 房间加载（关键修改）=====
func load_room(scene_path: String):
	if player_instance == null:
		print("【Main】警告：尝试加载房间但玩家尚未创建")
		return
	# 清空房间内容（但保留 Player！）
	for child in room_container.get_children():
		if child != player_instance:  # 👈 不删除玩家
			child.queue_free()

	# 加载新房间
	var scene = load(scene_path).instantiate()
	room_container.add_child(scene)

	# 将玩家移动到出生点
	if scene.has_node("PlayerSpawn"):
		var spawn = scene.get_node("PlayerSpawn")
		player_instance.global_position = spawn.global_position  # 👈 用 global_position 更可靠
		print("【Main】玩家已传送至出生点:", spawn.global_position)
		
	else:
		# 默认安全位置（建议设为房间中心或入口）
		print("not pS")
		player_instance.global_position = Vector2(160, 240)  # 根据你的地图调整
		
# 在 Main.gd 中添加一个方法来隐藏UI
func hide_main_menu_ui():
	for child in ui_container.get_children():
		if child.name != "AwaysUI": # 假设 AwaysUI 是你需要保留的部分
			child.queue_free()
