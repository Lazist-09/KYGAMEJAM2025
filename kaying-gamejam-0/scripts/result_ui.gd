# res://ui/Result_UI.gd
extends Control
@onready var sound = $sound
enum GameResult {
	FAILURE,
	Fake_VICTORY,
	TRUE_VICTORY
}

@onready var result_label = $Panel/MarginContainer/VBoxContainer/result
@onready var return_button = $Panel/MarginContainer/VBoxContainer/Button
@onready var comment_label = $Panel/MarginContainer/VBoxContainer/Comment
func _ready():
	visible = false
	return_button.pressed.connect(_on_return_pressed)

func show_result(result_type: int):
	get_tree().paused = true
	match result_type:
		GameResult.FAILURE:
			result_label.text = "失败"
			comment_label.text = "等待着谁，能够将我的心房轻轻叩击......"
		GameResult.Fake_VICTORY:
			result_label.text = "胜利...?"
			comment_label.text = "被它们压倒了的怪物被杀死了......可她呢？"
		GameResult.TRUE_VICTORY:
			result_label.text = "胜利!"
			comment_label.text = "虽然当时说着是谎言，最后还是变成了好朋友>.<"
		_:
			result_label.text = "未知结果"
			comment_label.text = ""

	visible = true

func _on_return_pressed():
	sound.stop()
	get_tree().paused = false
	# 直接通知 GameManager 返回主菜单（它会清理状态）
	var gm = get_node_or_null("/root/GameManager")
	if gm and gm.has_method("return_to_main_menu"):
		gm.return_to_main_menu()
	else:
		# 保底：直接加载主菜单 UI
		var main = get_node_or_null("/root/Main")
		if main:
			main.load_ui("res://scenes/mainmenu.tscn")
	visible = false  # 隐藏自己
