# res://scenes/DebateManager.gd
extends CanvasLayer
class_name DebateManager

signal debate_ended(start_battle: bool)
signal debate_ui_update(segment_data: Dictionary, current_line_index: int)

const DEBATE_DATA_RES = preload("res://data/DebateData.gd")
@onready var segment_timer = $SegmentTimer
@onready var debate_ui = $DebateUI
@onready var sound = $Good

var game_manager: GameManager = null

# --- 基础状态 ---
var current_segment_index: int = 0
var current_line_index: int = 0
var is_active: bool = false
var debate_success_count: int = 0
var current_segment: Dictionary = {}
var is_waiting_for_option_response: bool = false

# --- 时间快照：选项弹出时冻结的剩余时间 ---
var time_snapshot_on_options_show: float = -1.0

# --- 失败回放 ---
var is_playing_failure_lines: bool = false
var failure_lines: Array = []
var failure_line_index: int = 0
var paused_time_left: float = 0.0

# --- 引导台词（选“出示证物”后播放）---
var is_playing_prompt_lines: bool = false
var prompt_lines: Array = []
var prompt_line_index: int = 0
var pending_evidence_id: String = ""

# --- 成功后台词 ---
var is_playing_success_lines: bool = false
var success_lines: Array = []
var success_line_index: int = 0

# --- 标记：是否已进入强制证物流程（不可取消）---
var is_in_mandatory_evidence_flow: bool = false


func _ready():
	game_manager = get_node("/root/GameManager")
	segment_timer.timeout.connect(_on_segment_timer_timeout)
	print("DM初始化")
	print(self.get_path())
	var gm = get_node_or_null("/root/GameManager")
	if gm:
		gm.register_debate_manager(self)


func _exit_tree():
	var gm = get_node_or_null("/root/GameManager")
	if gm:
		gm.unregister_debate_manager()

func start_debate():
	if is_active: return
	is_active = true
	debate_success_count = 0
	current_segment_index = 0
	get_tree().paused = true
	_start_next_segment()


# ✅ 取消选项：恢复倒计时（从快照继续）
func on_selection_cancelled():
	if not is_active or not is_waiting_for_option_response:
		return

	# 恢复计时器（从选项弹出时的时间）
	segment_timer.start(time_snapshot_on_options_show)
	time_snapshot_on_options_show = -1.0  # 清理

	is_waiting_for_option_response = false
	if is_instance_valid(debate_ui):
		debate_ui.set_process_input(true)


func _start_next_segment():
	sound.play()
	if current_segment_index >= DEBATE_DATA_RES.DEBATE_SEGMENTS.size():
		_end_debate()
		return
	current_segment = DEBATE_DATA_RES.DEBATE_SEGMENTS[current_segment_index].duplicate(true)
	current_line_index = 0
	paused_time_left = 0.0
	segment_timer.start(current_segment.time_limit)
	_display_current_line()


func _display_current_line():
	debate_ui_update.emit(current_segment, current_line_index)


func on_dialogue_next():
	if not is_active: return

	if is_playing_prompt_lines:
		prompt_line_index += 1
		if prompt_line_index >= prompt_lines.size():
			_end_prompt_playback_and_open_evidence()
		else:
			_display_prompt_line()
		return

	if is_playing_failure_lines:
		failure_line_index += 1
		if failure_line_index >= failure_lines.size():
			_end_failure_playback_and_restart()
		else:
			_display_failure_line()
		return

	if is_playing_success_lines:
		success_line_index += 1
		if success_line_index >= success_lines.size():
			_end_success_playback_and_next()
		else:
			_display_success_line()
		return

	if is_waiting_for_option_response: return

	current_line_index += 1
	if current_line_index >= current_segment.lines.size():
		call_deferred("_handle_failure")
	else:
		_display_current_line()


func on_keyword_clicked(keyword_tag: String):
	if not is_active or is_waiting_for_option_response: return
	_show_options(keyword_tag)


func _show_options(keyword_tag: String):
	var options = current_segment.get("keyword_options", {}).get(keyword_tag, [])
	if options.is_empty(): 
		return

	# ✅ 关键：选项一出现，立即暂停并保存时间
	time_snapshot_on_options_show = segment_timer.time_left
	print()
	segment_timer.stop()

	is_waiting_for_option_response = true
	debate_ui.show_options(options, keyword_tag)
	debate_ui.set_process_input(false)


func player_select_option(index: int, keyword_tag: String):
	var options = current_segment.keyword_options[keyword_tag]
	var option = options[index]

	# ✅ 计时器已在 _show_options 中停止，此处不操作 timer

	is_waiting_for_option_response = false
	if is_instance_valid(debate_ui):
		debate_ui.set_process_input(true)

	if option.correct:
		if option.get("type") == "EVIDENCE":
			pending_evidence_id = option.evidence_id
			prompt_lines = option.get("prompt_lines")
			prompt_line_index = 0
			is_playing_prompt_lines = true
			_display_prompt_line()
		else:
			_handle_success()
	else:
		call_deferred("_handle_failure")


func _display_prompt_line():
	if not is_playing_prompt_lines or prompt_line_index >= prompt_lines.size():
		return
	var line = prompt_lines[prompt_line_index]
	var fake_seg = {"lines": [line], "time_limit": 999}
	debate_ui_update.emit(fake_seg, 0)


func _end_prompt_playback_and_open_evidence():
	is_playing_prompt_lines = false
	is_in_mandatory_evidence_flow = true
	_open_evidence_selection()


func _open_evidence_selection():
	game_manager.open_evidence_ui(true, Callable(self, "_on_evidence_selected"), false)


# --- 成功处理 ---
func _handle_success():
	if !is_active: return
	segment_timer.stop()

	success_lines = current_segment.get("success_lines", )
	success_line_index = 0
	is_playing_success_lines = true
	_display_success_line()


func _display_success_line():
	if not is_playing_success_lines or success_line_index >= success_lines.size():
		return
	var line = success_lines[success_line_index]
	var fake_seg = {"lines": [line], "time_limit": 999}
	debate_ui_update.emit(fake_seg, 0)


func _end_success_playback_and_next():
	is_playing_success_lines = false
	debate_success_count += 1
	game_manager.apply_boss_debuff()
	current_segment_index += 1
	
	_start_next_segment()
	game_manager.show_notification("讨论前进")
	time_snapshot_on_options_show = -1.0  # 清理快照


# --- 失败处理 ---
func _handle_failure():
	if !is_active: return

	var remaining_time: float

	# ✅ 判断计时器是否还在运行（即：是否从未暂停过）
	if segment_timer.is_stopped():
		# 计时器已停 → 说明是“选选项后失败”，用快照
		remaining_time = time_snapshot_on_options_show
	else:
		# 计时器还在跑 → 说明是“读完台词没操作”，立即暂停并取当前值
		remaining_time = segment_timer.time_left
		segment_timer.stop()  # ⚠️ 立即停止，防止后续变化

	# 安全兜底：确保时间 > 0
	if remaining_time <= 0:
		remaining_time = max(5.0, 0.1 * current_segment.time_limit)

	# 保存到 paused_time_left（或直接传给重启函数）
	paused_time_left = remaining_time

	is_waiting_for_option_response = true
	if is_instance_valid(debate_ui):
		debate_ui.set_process_input(false)

	failure_lines = current_segment.get("failure_lines", [{"speaker": "Hero", "text": "……再想想。"}])
	failure_line_index = 0
	is_playing_failure_lines = true
	_display_failure_line()


func _display_failure_line():
	if not is_playing_failure_lines or failure_line_index >= failure_lines.size():
		return
	var line = failure_lines[failure_line_index]
	var fake_seg = {"lines": [line], "time_limit": 999}
	debate_ui_update.emit(fake_seg, 0)


func _end_failure_playback_and_restart():
	is_playing_failure_lines = false
	is_waiting_for_option_response = false
	if is_instance_valid(debate_ui):
		debate_ui.set_process_input(true)

	
	segment_timer.start(paused_time_left)
	current_line_index = 0
	_display_current_line()

	time_snapshot_on_options_show = -1.0


# --- 证物回调 ---
func _on_evidence_selected(evidence_id: String):
	if !is_active: return

	is_in_mandatory_evidence_flow = false

	if evidence_id == pending_evidence_id:
		_handle_success()
	else:
		call_deferred("_handle_failure")

	pending_evidence_id = ""
	if is_instance_valid(debate_ui):
		debate_ui.set_process_input(true)


func _on_evidence_cancelled():
	if !is_active: return

	if is_in_mandatory_evidence_flow:
		_open_evidence_selection()
	else:
		is_waiting_for_option_response = false
		if is_instance_valid(debate_ui):
			debate_ui.set_process_input(true)
		_display_current_line()


func _on_segment_timer_timeout():
	if !is_active: return
	_end_debate()


func _end_debate():
	if !is_active: return
	is_active = false
	is_waiting_for_option_response = false
	is_playing_failure_lines = false
	is_playing_success_lines = false
	is_playing_prompt_lines = false
	is_in_mandatory_evidence_flow = false
	segment_timer.stop()
	get_tree().paused = false

	if is_instance_valid(game_manager):
		game_manager.spawn_boss_after_debates()

	var total = DEBATE_DATA_RES.DEBATE_SEGMENTS.size()
	debate_ended.emit(debate_success_count < total)
	queue_free()

func on_debate_success():
	var gm = get_node_or_null("/root/GameManager")
	if gm:
		gm.show_result_ui(GameManager.GameResult.TRUE_VICTORY)
