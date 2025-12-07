extends Control
class_name DebateUI

@onready var dialogue_box = $DialogueBox
@onready var speaker_label = $DialogueBox/AdvanceClickArea/MarginContainer/VBoxContainer/SpeakerLabel
@onready var dialogue_text = $DialogueBox/AdvanceClickArea/MarginContainer/VBoxContainer/DialogueText
@onready var timer_bar = $TimerBar
@onready var options_container = $OptionsContainer
@onready var advance_click_area = $DialogueBox/AdvanceClickArea
@onready var cancel_button = $OptionsContainer/ButtonCancel  # ← 新增引用

var option_buttons: Array[Button] = []
var debate_manager: DebateManager = null

var current_segment_data: Dictionary = {}
var current_line_index: int = 0
var current_keyword_tag: String = ""


func _ready():
	advance_click_area.pressed.connect(_on_advance_pressed)
	dialogue_text.meta_clicked.connect(_on_keyword_clicked)
	
	debate_manager = get_node_or_null("/root/Main/WorldContainer/room_boss/DebateManager
")
	if not is_instance_valid(debate_manager):
		debate_manager = get_parent()
		if not (is_instance_valid(debate_manager) and debate_manager is DebateManager):
			printerr("错误：DebateManager 节点未找到或类型错误！")
			return

	debate_manager.debate_ui_update.connect(_on_debate_ui_update)

	# 绑定选项按钮（排除 CancelButton）
	for i in range(options_container.get_child_count()):
		var child = options_container.get_child(i)
		if child is Button and child != cancel_button:
			option_buttons.append(child)
			child.pressed.connect(_on_option_button_pressed.bind(option_buttons.size() - 1))

	# 绑定取消按钮
	if is_instance_valid(cancel_button):
		cancel_button.pressed.connect(_on_cancel_pressed)
	else:
		printerr("【DebateUI】未找到 CancelButton！")

	_reset_ui()
	dialogue_text.clear()
	dialogue_text.bbcode_text = "[url=test]点击我测试[/url]"


func _process(delta):
	if is_instance_valid(debate_manager) and debate_manager.is_active:
		var timer = debate_manager.segment_timer
		if timer:
			timer_bar.value = timer.time_left
		else:
			print("❌ segment_timer is null!")


func _on_advance_pressed():
	if is_instance_valid(debate_manager) and not options_container.visible:
		debate_manager.on_dialogue_next()


func _reset_ui():
	dialogue_box.show()
	timer_bar.hide()
	options_container.hide()
	for btn in option_buttons:
		btn.hide()
	if is_instance_valid(cancel_button):
		cancel_button.hide()


func _on_debate_ui_update(segment_data: Dictionary, line_index: int):
	current_segment_data = segment_data
	current_line_index = line_index

	_reset_ui()
	timer_bar.show()
	timer_bar.max_value = segment_data.time_limit

	var line = segment_data.lines[line_index]
	speaker_label.text = line["speaker"]
	dialogue_text.bbcode_text = null
	dialogue_text.bbcode_text = line["text"]


func _on_keyword_clicked(meta: String):
	print("Clicked meta:", meta)
	if is_instance_valid(debate_manager):
		debate_manager.on_keyword_clicked(meta)


func show_options(options: Array, keyword_tag: String = ""):
	current_keyword_tag = keyword_tag
	_display_challenge_options(options)


func _display_challenge_options(options: Array):
	options_container.show()

	# 显示选项按钮
	for i in range(option_buttons.size()):
		if i < options.size():
			var btn = option_buttons[i]
			var opt = options[i]
			var prefix = char(ord('A') + i) + ". "
			btn.text = prefix + opt["text"]
			#if opt.get("type") == "EVIDENCE":
				#btn.text += " (证物)"
			btn.show()
		else:
			option_buttons[i].hide()

	# 显示取消按钮
	if is_instance_valid(cancel_button):
		cancel_button.show()


func _on_option_button_pressed(index: int):
	options_container.hide()
	if is_instance_valid(debate_manager):
		debate_manager.player_select_option(index, current_keyword_tag)


# 👇 新增：取消逻辑
func _on_cancel_pressed():
	options_container.hide()
	if is_instance_valid(debate_manager):
		# 告诉 DebateManager：用户取消了选择
		debate_manager.on_selection_cancelled()
