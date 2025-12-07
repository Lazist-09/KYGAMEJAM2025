extends Control

@onready var player_hp_bar = $MarginContainer/PlayerHealthPanel/PlayerHPBar
@onready var player_mp_bar = $MarginContainer/PlayerMPPanel/PlayerMPBar
@onready var boss_hp_bar = $MarginContainer2/BossHealthPanel/BossHPBar
@onready var boss_panel = $MarginContainer2/BossHealthPanel

# Labels for numeric display (assumed to exist as children)
@onready var hp_num_label = $MarginContainer/PlayerHealthPanel/PlayerHPBar/HPnum
@onready var mp_num_label = $MarginContainer/PlayerMPPanel/PlayerMPBar/MPnum
@onready var boss_hp_num_label = $MarginContainer2/BossHealthPanel/BossHPBar/HPnum

@onready var dash_icon = $ActionPanel/DashIcon # TextureRect for dash icon
@onready var skill_icon = $ActionPanel/SkillIcon # TextureRect for skill icon

var player_ref: CharacterBody2D = null

# --- 颜色定义 ---
const PLAYER_HP_COLOR = Color(1, 0, 0)        # 红色（血条）
const PLAYER_HP_BG_COLOR = Color(0.3, 0, 0)   # 深红（背景）

const PLAYER_MP_COLOR = Color(0, 0.5, 1)      # 蓝色（MP条）
const PLAYER_MP_BG_COLOR = Color(0, 0.2, 0.4) # 深蓝（背景）

const BOSS_HP_COLOR = Color(0.1, 0.1, 0.1)          # 黑色（血条填充）
const BOSS_HP_BG_COLOR = Color(0, 1, 1)     # 蓝色（背景）

# 新增：预加载灰色和正常状态的图标
const SKILL_ICON_NORMAL = preload("res://resourses/SlashDashIcon1.png")   # 亮色
const SKILL_ICON_GRAYED = preload("res://resourses/S2.png")   # 灰色


func _ready():
	_set_hp_mp_colors()
	
	# 隐藏 Boss 血条初始状态
	boss_panel.visible = false
	
	# 获取 GameManager 并连接信号
	var gm = get_node_or_null("/root/GameManager")
	if gm:
		gm.boss_spawned.connect(_on_boss_spawned)
		gm.boss_died.connect(_on_boss_died)
		
		if gm.has_method("get_player_node"):
			player_ref = gm.get_player_node()
		
		_update_player_health()
		_update_player_mp()


func _set_hp_mp_colors():
	# --- 玩家 HP ---
	var hp_fill = StyleBoxFlat.new()
	hp_fill.bg_color = PLAYER_HP_COLOR
	player_hp_bar.add_theme_stylebox_override("fill", hp_fill)

	var hp_bg = StyleBoxFlat.new()
	hp_bg.bg_color = PLAYER_HP_BG_COLOR
	player_hp_bar.add_theme_stylebox_override("background", hp_bg)

	# --- 玩家 MP ---
	var mp_fill = StyleBoxFlat.new()
	mp_fill.bg_color = PLAYER_MP_COLOR
	player_mp_bar.add_theme_stylebox_override("fill", mp_fill)

	var mp_bg = StyleBoxFlat.new()
	mp_bg.bg_color = PLAYER_MP_BG_COLOR
	player_mp_bar.add_theme_stylebox_override("background", mp_bg)

	# --- Boss HP ---
	var boss_fill = StyleBoxFlat.new()
	boss_fill.bg_color = BOSS_HP_COLOR
	boss_hp_bar.add_theme_stylebox_override("fill", boss_fill)

	var boss_bg = StyleBoxFlat.new()
	boss_bg.bg_color = BOSS_HP_BG_COLOR
	boss_hp_bar.add_theme_stylebox_override("background", boss_bg)


func _process(delta):
	if player_ref == null:
		var gm = get_node_or_null("/root/GameManager")
		if gm and gm.has_method("get_player_node"):
			player_ref = gm.get_player_node()

	if player_ref and is_instance_valid(player_ref):
		_update_player_health()
		_update_player_mp()
		_update_dash_cooldown()
		_update_skill_cooldown()
	if boss_panel.visible:
		var gm = get_node_or_null("/root/GameManager")
		if gm and is_instance_valid(gm.current_boss):
			var b = gm.current_boss
			var current = b.health 
			var max = b.get_max_health()
			
			boss_hp_bar.max_value = max
			boss_hp_bar.value = current
			boss_hp_num_label.text = "%d / %d" % [int(current), int(max)]


# ——— 玩家血条 ———
func _update_player_health():
	if not player_ref or not is_instance_valid(player_ref):
		return
	var current = player_ref.health 
	var max = player_ref.get_max_health()
	
	player_hp_bar.max_value = max
	player_hp_bar.value = current
	hp_num_label.text = "%d / %d" % [int(current), int(max)]


# ——— 玩家蓝条 ———
func _update_player_mp():
	if not player_ref or not is_instance_valid(player_ref):
		return
	var current = player_ref.mp
	var max = player_ref.get_max_mp()
	
	player_mp_bar.max_value = max
	player_mp_bar.value = current
	mp_num_label.text = "%d / %d" % [int(current), int(max)]


# ——— Boss 血条 ———
func _on_boss_spawned(boss: Node):
	boss_panel.visible = true
	set_process(true)


func _on_boss_died():
	boss_panel.visible = false


func _update_dash_cooldown():
	var available = _is_action_available(
		player_ref.get_dash_mp_cost(),
		player_ref.get_dash_remaining()
	)
	dash_icon.modulate = Color(1, 1, 1) if available else Color(0.5, 0.5, 0.5)

func _update_skill_cooldown():
	var available = _is_action_available(
		player_ref.get_skill_mp_cost(),
		player_ref.get_skill_remaining()
	)
	skill_icon.texture = SKILL_ICON_NORMAL if available else SKILL_ICON_GRAYED
		
func _is_action_available(mp_cost: int, cooldown_remaining: float) -> bool:
	if not player_ref or not is_instance_valid(player_ref):
		return false
	return (cooldown_remaining <= 0) and (player_ref.mp >= mp_cost)
