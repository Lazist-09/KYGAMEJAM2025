# EvidenceUI.gd
extends Control
class_name EvidenceUI

# --- 信号 ---
signal evidence_selected(evidence_id: String)
signal evidence_cancelled()

# --- 节点引用 ---
@onready var panel_root = $Panel
@onready var name_label = $Panel/VBoxContainer/HBoxContainer2/InfoPanel/VBoxContainer/NameLabel 
@onready var desc_label = $Panel/VBoxContainer/HBoxContainer2/InfoPanel/VBoxContainer/DescriptionLabel 
@onready var select_button = $Panel/HBoxContainer4/SelectButton
@onready var exit_button = $Panel/VBoxContainer/HBoxContainer/ExitButton
@onready var prev_button = $Panel/HBoxContainer4/PrevButton
@onready var next_button = $Panel/HBoxContainer4/NextButton
@onready var image_display = $Panel/VBoxContainer/HBoxContainer2/InfoPanel/VBoxContainer/TextRect

# --- 内部状态 ---
var current_page_index: int = 0
var is_selection_mode: bool = false
var selection_callback: Callable = Callable() # 用于 DebateManager 回调
var is_cancellable: bool = true  # 默认可取消

var game_manager: GameManager = null
const EVIDENCE_DATA = preload("res://data/DebateData.gd").EVIDENCE_ITEMS
var all_evidence_keys: Array[String] = []

func _ready():
	print("✅ EvidenceUI 实例创建: ", get_instance_id())
	game_manager = get_node("/root/GameManager")
	game_manager.evidence_ui_state_changed.connect(_on_evidence_ui_state_changed)
	game_manager.add_evidence_item("noob_tutorial")
	select_button.pressed.connect(_on_select_button_pressed)
	exit_button.pressed.connect(_on_exit_button_pressed)
	prev_button.pressed.connect(_on_prev_button_pressed)
	next_button.pressed.connect(_on_next_button_pressed)
	print("信号已连接")
	hide()

# --- 外部接口：供 DebateManager 设置回调 ---
func set_selection_callback(callback: Callable):
	selection_callback = callback

# --- 响应 GameManager 的开关指令 ---
func _on_evidence_ui_state_changed(is_open: bool, allow_selection: bool):
	is_selection_mode = allow_selection
	if is_open:
		show()
		_load_inventory()
	else:
		hide()
		# 注意：不清空 selection_callback，由 DebateManager 管理

# --- 加载证物列表 ---
func _load_inventory():
	
	all_evidence_keys = game_manager.evidence_inventory.duplicate()
	if current_page_index >= all_evidence_keys.size():
		current_page_index = 0
	_update_display()

func _change_page(direction: int):
	print("ChangePage")
	if all_evidence_keys.size() == 0:
		return
	current_page_index = wrapi(current_page_index + direction, 0, all_evidence_keys.size())
	_update_display()

func _on_prev_button_pressed():
	_change_page(-1)

func _on_next_button_pressed():
	_change_page(1)

func _update_display():
	select_button.visible = is_selection_mode
	
	# ✅ 控制退出按钮：非选择模式才显示
	exit_button.visible = not is_selection_mode

	if all_evidence_keys.size() == 0:
		
		name_label.text = "暂无证物"
		desc_label.text = "你需要击败精英怪来获取辩论的证据。"
		prev_button.hide()
		next_button.hide()
		select_button.hide()
		
		return
	print("Prev enabled:", !prev_button.disabled, " Next enabled:", !next_button.disabled)
	
	# 始终显示导航按钮（你说平时和辩论都要能翻页）
	prev_button.show()
	next_button.show()
	prev_button.disabled = false  
	next_button.disabled = false  

	var id = all_evidence_keys[current_page_index]
	var data = EVIDENCE_DATA.get(id, {"name": "未知", "description": "未知"})
	name_label.text = data.name
	desc_label.text = data.description

# --- 按钮回调 ---
func _on_select_button_pressed():
	if not is_selection_mode or all_evidence_keys.size() == 0:
		return
	
	var selected_id = all_evidence_keys[current_page_index]
	
	if selection_callback.is_valid():
		selection_callback.call(selected_id)
	elif evidence_selected.has_connections():
		evidence_selected.emit(selected_id)
	
	game_manager.close_evidence_ui()

# --- 取消/退出按钮 ---
func _on_exit_button_pressed():
	if is_cancellable:
		_handle_cancel_if_needed()
		game_manager.close_evidence_ui()
	else:
		# 强制模式下，点击退出无效（或提示）
		pass

# --- ESC 键支持 ---
func _input(event: InputEvent):
	if visible and event.is_action_pressed("ui_cancel"):
		if is_cancellable:
			_handle_cancel_if_needed()
			game_manager.close_evidence_ui()
		# 否则忽略 ESC

# --- 核心：处理取消逻辑 ---
func _handle_cancel_if_needed():
	if is_selection_mode:
		# 优先使用回调（DebateManager 使用的方式）
		if selection_callback.is_valid():
			selection_callback.call("")  # 空字符串表示取消
		# 兼容信号方式（备用）
		elif evidence_cancelled.has_connections():
			evidence_cancelled.emit()

# --- 外部更新 ---
func update_evidence_list(new_inventory: Array[String]):
	game_manager.evidence_inventory = new_inventory.duplicate()
	_load_inventory()
