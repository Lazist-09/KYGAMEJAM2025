# res://scenes/MainMenu.gd
extends Control

func _ready():
	# 连接按钮信号：已经手动连接
	#var start_btn = $VBoxContainer/StartButton
	#var tutorial_btn = $VBoxContainer/TutorialButton
	#var quit_btn = $VBoxContainer/QuitButton
	#
	#if start_btn:
		#start_btn.pressed.connect(_on_start_game)
	#if tutorial_btn:
		#tutorial_btn.pressed.connect(_on_tutorial)
	#if quit_btn:
		#quit_btn.pressed.connect(_on_quit)
	pass

func _on_start_game():
	var main = get_node_or_null("/root/Main")
	if main == null:
		push_error("❌ Main 节点不存在！请确认 Project Main Scene 是 Main.tscn")
		return
	# 确保 EvidenceUI 存在，然后开始主游戏
	main.ensure_evidence_ui_loaded()
	main.ensure_fight_ui_loaded()
	
	GameManager.start_main_game()
	if main.fight_ui_instance:
		main.fight_ui_instance.visible = true

# MainMenu.gd
func _on_tutorial():
	var main = get_node_or_null("/root/Main")
	if main == null:
		push_error("❌ Main 节点不存在！")
		return

	main.hide_main_menu_ui()

	# 确保玩家已创建（教程也需要玩家！）
	if main.player_instance == null:
		main._create_player()
	else:
		main.reset_player()

	# 确保常驻 UI 存在
	main.ensure_evidence_ui_loaded()
	main.ensure_fight_ui_loaded()

	# 加载教程房间
	main.load_room("res://scenes/room_tutorial.tscn")

   

func _on_quit():
	get_tree().quit()
