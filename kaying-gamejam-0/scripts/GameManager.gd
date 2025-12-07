# res://scenes/GameManager.gd
extends Node

# --- 信号 ---
signal light_nodes_changed(new_count: int)
signal evidence_ui_state_changed(is_open: bool, allow_selection: bool)
signal boss_spawned(boss)
signal boss_died

# --- 房间配置 ---
const ROOM_SCENES: Array[String] = [
	#"res://scenes/room_puzzle_1.tscn",
	#"res://scenes/room_elite_1.tscn",
	"res://scenes/room_guard_1.tscn",
	#"res://scenes/room_elite_2.tscn",
	#"res://scenes/room_puzzle_3.tscn",
	#"res://scenes/room_elite_3.tscn",
	#"res://scenes/room_boss.tscn"
]


enum GameResult {
	FAILURE,        # 玩家死亡
	Fake_VICTORY,   # 击败 Boss（但未完成辩论）
	TRUE_VICTORY    # 辩论成功（真结局）
}

# --- 游戏状态变量 ---
var _current_notification: Node = null  # ← 新增：跟踪当前正在显示的通知
var current_node_container = null
var collected_evidence: int = 0
var light_nodes: int = 100
var current_player_node: CharacterBody2D = null

var is_game_started: bool = false
var room_queue: Array[String] = []

var evidence_inventory: Array[String] = []
var boss_debuff_percentage: float = 0.0
var is_evidence_ui_open: bool = false
var DEBUFF_PER_CORRECT_ANSWER: float = 0.0

# --- UI 引用（由 Main.gd 设置）---
var evidence_ui: Control = null
var fight_ui : Control = null

const DebateData = preload("res://data/DebateData.gd")

#--tongzhi--
var _notification_queue: Array[String] = []
var _is_showing_notification: bool = false

const NOTIFICATION_ITEM_SCENE = preload("res://scenes/NotifucationItem.tscn")

# 当前 Boss 引用
var current_boss: Node = null
var current_debate_manager = null

func register_debate_manager(dm):
	if is_instance_valid(dm):
		current_debate_manager = dm
		print("【GM】✅ DebateManager 已注册")

func unregister_debate_manager():
	current_debate_manager = null
	print("【GM】DebateManager 已注销")

func _ready():
	var max_segments = DebateData.DEBATE_SEGMENTS.size()
	if max_segments > 0:
		DEBUFF_PER_CORRECT_ANSWER = 1.0 / max_segments
	else:
		DEBUFF_PER_CORRECT_ANSWER = 0.25
	print("【GM】计算得 Debuff 值: ", DEBUFF_PER_CORRECT_ANSWER)


# --- Player 管理 ---
func set_player_node(player_node: CharacterBody2D):
	if player_node and not current_player_node:
		current_player_node = player_node
		print("【GM】✅ 玩家已设置")

func get_player_node() -> CharacterBody2D:
	return current_player_node


# --- 光节点 ---
func add_nodes(amount: int):
	light_nodes = maxi(0, light_nodes + amount)
	light_nodes_changed.emit(light_nodes)
	print("【GM】光节点数量: ", light_nodes)

func set_current_node_container(container: Node2D):
	
	current_node_container = container
	print("current_node_container: ",container)


# --- 证物 ---
func add_evidence_item(item_id: String):
	if item_id not in evidence_inventory:
		evidence_inventory.append(item_id)
		if evidence_ui != null:
			evidence_ui.update_evidence_list(evidence_inventory)
		show_notification("获得了新的思绪碎片，按Q进行查看")
		
		

func has_evidence(item_id: String) -> bool:
	return item_id in evidence_inventory


# --- Boss Debuff ---
func apply_boss_debuff():
	boss_debuff_percentage = clamp(boss_debuff_percentage + DEBUFF_PER_CORRECT_ANSWER, 0.0, 1.0)
	
	print("【GM】Boss 削弱进度: ", boss_debuff_percentage * 100, "%")
	var infor = "当前进度"+str(boss_debuff_percentage * 100)+"%"
	show_notification(infor)
	
func get_boss_debuff_ratio() -> float:
	return boss_debuff_percentage


# --- Boss 生命周期管理 ---
func register_boss(boss: Node):
	if is_instance_valid(boss):
		current_boss = boss
		emit_signal("boss_spawned", boss)
		print("【GM】Boss 已注册")

func unregister_boss():
	if is_instance_valid(current_boss):
		current_boss = null
	emit_signal("boss_died")
	print("【GM】Boss 已死亡")
	


# --- 流程控制 ---

func _generate_room_sequence():
	room_queue.clear()

	# 1. 定义所有可能的普通房间（不含 Boss 和 Guard）
	var base_rooms : Array[String] = [
		"res://scenes/room_puzzle_1.tscn",
		"res://scenes/room_elite_1.tscn",
		##"res://scenes/room_guard_1.tscn",  # ← Guard 不放在这里！
		"res://scenes/room_elite_2.tscn",
		"res://scenes/room_puzzle_2.tscn",
		"res://scenes/room_puzzle_3.tscn",
	
	]

	# 2. 过滤掉被注释掉的（即不存在或未启用的）
	var available_rooms :Array[String]= []
	for path in base_rooms:
		if ResourceLoader.exists(path):
			available_rooms.append(path)

	# 3. 随机打乱普通房间
	available_rooms.shuffle()

	# 4. 添加 Guard 房（倒数第二）
	var guard_room = "res://scenes/room_guard_1.tscn"
	if ResourceLoader.exists(guard_room):
		available_rooms.append(guard_room)
	else:
		push_error("【GM】Guard 房不存在！")

	# 5. 添加 Boss 房（最后一间）
	var boss_room = "res://scenes/room_boss.tscn"
	if not ResourceLoader.exists(boss_room):
		push_error("【GM】Boss 房不存在！")

	# 6. 构建最终队列：[随机普通房...] + [Guard] + [Boss]
	room_queue = available_rooms.duplicate(true)
	room_queue.append(boss_room)

	print("【GM】生成房间序列: ", room_queue)

func start_main_game():
	if is_game_started:
		return
	is_game_started = true
	
	var main = get_node_or_null("/root/Main")
	if main and main.has_method("start_game"):
		main.start_game()
	
	get_node("/root/Main").clear_ui()
	_generate_room_sequence()
	_load_next_room()
	show_notification("同志，你现在的任务是前进，作为外界与宿主的桥梁，去打开她的心吧！")

func _load_next_room(Truth :bool = false):
	# 清理上一个房间可能残留的 Boss
	if is_instance_valid(current_boss):
		current_boss.queue_free()
		unregister_boss()

	if room_queue.is_empty():
		if Truth:
			pass
		else:
			pass
		return_to_main_menu()
	else:
		get_node("/root/Main").load_room(room_queue.pop_front())

func go_to_next_room():
	_load_next_room()


# --- 返回主菜单 ---
func return_to_main_menu():
	# 清理游戏状态（保持不变）
	if is_instance_valid(current_boss):
		current_boss.queue_free()
	unregister_boss()
	
	evidence_inventory.clear()
	if evidence_ui != null:
		evidence_ui.update_evidence_list(evidence_inventory)  # 假设你有这个方法
		evidence_ui.visible = false 
	boss_debuff_percentage = 0.0
	light_nodes = 100
	collected_evidence = 0
	is_game_started = false
	room_queue.clear()
	
	# 隐藏 fight UI
	var main = get_node_or_null("/root/Main")
	if main and is_instance_valid(main.fight_ui_instance):
		main.fight_ui_instance.visible = false

	# 👇 关键修改：不切换场景，而是加载主菜单 UI
	if main:
		main.load_ui("res://scenes/mainmenu.tscn")
	
	# 可选：隐藏玩家和房间
	if main and main.player_instance:
		main.player_instance.hide()
		if main.player_instance:
			main.player_instance.set_process(false)
			main.player_instance.set_physics_process(false)
			main.player_instance.set_process_input(false)
	if main:
		for child in main.room_container.get_children():
			if child != main.player_instance:
				child.queue_free()
	
	


# --- UI 控制 ---
func open_evidence_ui(for_selection: bool = false, callback: Callable = Callable(), cancellable: bool = true):
	if evidence_ui == null:
		return
	
	evidence_ui.is_cancellable = cancellable  # ← 新增
	
	if for_selection and callback.is_valid():
		evidence_ui.set_selection_callback(callback)
	else:
		evidence_ui.is_selection_mode = false
		
	get_tree().paused = true
	is_evidence_ui_open = true
	evidence_ui.visible = true
	evidence_ui_state_changed.emit(true, for_selection)
	
		
func close_evidence_ui():
	if evidence_ui == null or not is_evidence_ui_open:
		return
	
	is_evidence_ui_open = false
	evidence_ui.visible = false
	evidence_ui_state_changed.emit(false, false)
	
	var debate_mgr = get_node_or_null("/root/Main/WorldContainer/room_boss/DebateManager
")
	
	#if not (is_instance_valid(debate_mgr) and debate_mgr.is_active):
		#get_tree().paused = false
	if is_instance_valid(current_debate_manager) and current_debate_manager.is_active:
		get_tree().paused = true  # 或保持暂停
	else:
		get_tree().paused = false


# --- 【新增】在辩论结束后生成 Boss ---
func spawn_boss_after_debates():
	# 防止重复生成
	if is_instance_valid(current_boss):
		print("【GM】Boss 已存在，跳过生成")
		return

	# 必须是最后一个房间（Boss 房）
	if not room_queue.is_empty():
		printerr("【GM】错误：尝试在非 Boss 房生成 Boss！剩余房间:", room_queue.size())
		return

	if not is_instance_valid(current_node_container):
		printerr("【GM】无法生成 Boss：current_node_container 为空")
		return

	# 查找生成点
	var spawn_point = current_node_container.get_node_or_null("BossSpawn")
	var pos = spawn_point.global_position if is_instance_valid(spawn_point) else Vector2(640, 360)

	# 实例化 Boss
	var boss_scene = preload("res://scenes/boss.tscn")
	var boss = boss_scene.instantiate()
	boss.global_position = pos
	current_node_container.add_child(boss)

	print("【GM】✅ Boss 已生成，削弱比例: ", boss_debuff_percentage * 100, "%")


# --- 输入处理 ---
func _input(event):
	if event.is_action_pressed("view_evidence"):
		var debate_mgr = get_node_or_null("/root/DebateManager")
		if is_instance_valid(debate_mgr) and debate_mgr.is_active:
			return
		open_evidence_ui(false)
		


# --- 通知系统 ---


# 公共接口：任何地方都可以调用
func show_notification(message: String):
	_notification_queue.push_back(message)
	_process_notification_queue()

# 内部：尝试显示下一条通知
func _process_notification_queue():
	if _is_showing_notification or _notification_queue.is_empty():
		return
	
	var msg = _notification_queue.pop_front()
	_show_single_notification(msg)

# 显示单条通知
func _show_single_notification(message: String):
	# 如果已有通知在显示，直接替换内容（或丢弃）
	if _current_notification and is_instance_valid(_current_notification):
		# 方案 A：替换文本（推荐，避免频繁创建/销毁）
		var label = _current_notification.get_node("MessageLabel")
		if label:
			label.text = message
		# 重置动画（可选）
		var anim_player = _current_notification.get_node("AnimationPlayer")
		if anim_player and anim_player.has_method("play"):
			anim_player.play("SlideInAndOut")
		return

	# 否则创建新通知
	_is_showing_notification = true
	var notif = NOTIFICATION_ITEM_SCENE.instantiate()
	notif.set_message(message)
	notif.process_mode = Node.PROCESS_MODE_ALWAYS

	var always_ui = get_node_or_null("/root/Main/AwaysUI")
	if always_ui:
		always_ui.add_child(notif)
	else:
		add_child(notif)

	# 保存引用
	_current_notification = notif

	# 连接信号（只连一次）
	notif.finished.connect(_on_notification_finished)
	notif.get_node("AnimationPlayer").play("SlideInAndOut")
	
# GameManager.gd 中
# GameManager.gd

func show_result_ui(result_type: int):
	var main = get_node_or_null("/root/Main")
	if not main:
		printerr("【GM】Main 节点不存在，无法显示结果界面")
		return

	# 👇 关键：主动确保 ResultUI 已加载（调用 Main 的方法）
	if main.has_method("ensure_result_ui_loaded"):
		main.ensure_result_ui_loaded()
	else:
		printerr("【GM】Main 没有 ensure_result_ui_loaded 方法！")
		return

	var result_ui = main.get_node_or_null("AwaysUI/ResultUI")
	if not result_ui or not result_ui.has_method("show_result"):
		printerr("【GM】ResultUI 仍无效，检查场景结构或脚本绑定")
		return

	result_ui.show_result(result_type)

# 动画结束回调
func _on_notification_finished(notif_instance: Node):
	notif_instance.sound.stop()
	print("【GM】通知完成回调被调用！")
	# ✅ 先清空内容（防止任何残留）
	var label = notif_instance.get_node("MessageLabel")
	label.text = ""

	# 标记为不再显示
	_is_showing_notification = false

	# 释放节点
	notif_instance.queue_free()

	# 处理下一条
	_process_notification_queue()
