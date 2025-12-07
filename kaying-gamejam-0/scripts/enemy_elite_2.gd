extends Enemy 
class_name EliteArcher

# --- 状态常量 ---
const STATE_PATROL = 0     
const STATE_CHASE = 1      
const STATE_SHOOT = 2       # 中远距离射箭
const STATE_RETREAT = 3     # 近距离后撤+射箭+召唤
const STATE_COOLDOWN = 4   
const STATE_DEAD = 5       

const MAX_HEALTH = 100

var current_state = STATE_PATROL
var interaction_active = false

# --- 节点引用 ---
@onready var state_timer = $StateTimer 
@onready var interaction_area = $InteractionArea  
@onready var INTERACT_PROMPT = $InteractionPrompt
@onready var sprite_visual = $Sprite2D
@onready var attacksfx = $Attack

# --- 场景引用 ---
@export var ARROW_SCENE: PackedScene = preload("res://scenes/Arrow.tscn")
@export var basic_enemy_scene: PackedScene = preload("res://scenes/enemy.tscn")
@export var evidence_id: String = "diary_remnant"


# --- 攻击参数 ---
const CHASE_RANGE = 64 * 15  
const SHOOT_RANGE_MIN = 64 * 5    # 至少 5 格才射箭
const SHOOT_RANGE_MAX = 64 * 12   # 最远 12 格
const RETREAT_RANGE = 64 * 4      # 小于 4 格触发后撤

const ARROWS_PER_VOLLEY = 5
const RETREAT_DISTANCE = 64 * 5
const RETREAT_SPEED = 640         # 新增：后撤速度
const COOLDOWN_DURATION = 5.0
const MAX_SKILL_USES = 5    
var skill_use_count = 0         

# --- 射箭专用 ---
const ARROW_LAUNCH_OFFSET_X = 60
const ARROW_LAUNCH_OFFSET_Y = -40

# --- 后撤控制 ---
var retreat_timer = 0.0  # 控制后撤持续时间


func _ready():
	if not ARROW_SCENE:
		printerr("❌ preload 失败！检查路径：res://scenes/Arrow.tscn")
	else:
		print("✅ Arrow scene loaded successfully")
	
	health = MAX_HEALTH
	var bar = preload("res://scenes/FloatingHealthBar.tscn").instantiate()
	bar.target = self
	bar.max_health = MAX_HEALTH
	add_child(bar)
	bar.z_index = 100
	var hp_fill = StyleBoxFlat.new()
	hp_fill.bg_color = Color(1, 0, 0) 
	bar.get_child(0).add_theme_stylebox_override("fill", hp_fill)
	state_timer.timeout.connect(_on_state_timer_timeout)
	if is_instance_valid(sprite) and sprite is AnimatedSprite2D:
		sprite.play("idle")
	if is_instance_valid(interaction_area):
		interaction_area.monitoring = false
		interaction_area.add_to_group("Interactable")
	else:
		push_warning("EliteArcher 缺少 InteractionArea 子节点！")


func _physics_process(delta):
	if current_state == STATE_DEAD:
		return

	if not is_on_floor():
		velocity.y += GRAVITY * delta

	if is_knocked_back:
		knockback_timer -= delta
		if knockback_timer <= 0:
			is_knocked_back = false
		move_and_slide()
		return

	if not is_instance_valid(player_node):
		var gm = get_node_or_null("/root/GameManager")
		if is_instance_valid(gm) and gm.has_method("get_player_node"):
			player_node = gm.get_player_node()

	if is_instance_valid(player_node):
		if _can_update_ai_state():
			_update_state()
		_execute_state(delta)
	else:
		_change_state(STATE_PATROL)
		_patrol_ai(delta)

	move_and_slide()


func _can_update_ai_state() -> bool:
	return current_state in [STATE_PATROL, STATE_CHASE, STATE_COOLDOWN]


func _update_state():
	if not is_instance_valid(player_node):
		_change_state(STATE_PATROL)
		return
		
	var dist = global_position.distance_to(player_node.global_position)

	if skill_use_count >= MAX_SKILL_USES:
		_change_state(STATE_COOLDOWN)
		return

	if dist <= RETREAT_RANGE:
		_change_state(STATE_RETREAT)
	elif dist >= SHOOT_RANGE_MIN and dist <= SHOOT_RANGE_MAX:
		_change_state(STATE_SHOOT)
	elif dist <= CHASE_RANGE:
		_change_state(STATE_CHASE)
	else:
		_change_state(STATE_PATROL)


func _change_state(new_state):
	if current_state == new_state:
		return

	current_state = new_state
	print("精英弓箭手：切换状态 -> ", current_state)
	
	match new_state:
		STATE_PATROL:
			pass
		STATE_CHASE:
			pass
		STATE_SHOOT:
			is_charging = true
			state_timer.start(2.0)
		STATE_RETREAT:
			is_charging = true
			state_timer.start(1.5)
		STATE_COOLDOWN:
			is_charging = false
			state_timer.start(COOLDOWN_DURATION)
		STATE_DEAD:
			velocity = Vector2.ZERO
			is_charging = false
			sprite_visual.modulate = Color(0.3, 0.3, 0.3, 1.0)
			if is_instance_valid(interaction_area):
				interaction_area.monitoring = true


func _execute_state(delta):
	if is_charging:
		velocity.x = 0
		return
		
	match current_state:
		STATE_PATROL:
			_patrol_ai(delta)
		STATE_CHASE:
			_execute_chase()
		STATE_SHOOT:
			pass
		STATE_RETREAT:
			if retreat_timer > 0:
				retreat_timer -= delta
				# velocity.x 已在 _start_retreat 中设置，此处保持
				# y 方向仍受重力影响（已在 _physics_process 中处理）
			else:
				# 后撤结束：停住 x 速度，召唤小怪，切换状态
				velocity.x = 0
				_perform_retreat_finish()
				
				if skill_use_count >= MAX_SKILL_USES:
					_change_state(STATE_COOLDOWN)
				else:
					_change_state(STATE_CHASE)
		STATE_COOLDOWN:
			velocity.x = 0
		STATE_DEAD:
			sprite.play("death")
			return


# ========================
# 射箭逻辑
# ========================

func _fire_arrows():
	var dir_sign = sign(player_node.global_position.x - global_position.x)
	if dir_sign == 0: dir_sign = 1
	sprite_visual.flip_h = (dir_sign < 0)
	
	var spawn_offset = Vector2(dir_sign * ARROW_LAUNCH_OFFSET_X, ARROW_LAUNCH_OFFSET_Y)
	var arrow_start = global_position + spawn_offset
	
	var to_player = player_node.global_position - arrow_start
	var base_dir = to_player.normalized()
	const SPEED = 700
	if is_instance_valid(sprite) and sprite is AnimatedSprite2D:
		sprite.play("launch_arrow")
	for i in range(ARROWS_PER_VOLLEY):
		var arrow = ARROW_SCENE.instantiate()
		get_parent().add_child(arrow)
		arrow.global_position = arrow_start
		
		var spread_deg = (i - 2) * 25
		var aim_dir = base_dir.rotated(deg_to_rad(spread_deg))
		var velocity = aim_dir * SPEED
		velocity.y = min(velocity.y, -500)
		
		arrow.launch(velocity)
		attacksfx.play()


func _fire_retreat_arrows():
	var dir_sign = sign(player_node.global_position.x - global_position.x)
	if dir_sign == 0: dir_sign = 1
	sprite_visual.flip_h = (dir_sign < 0)
	
	var spawn_offset = Vector2(dir_sign * ARROW_LAUNCH_OFFSET_X, -20)
	var arrow_start = global_position + spawn_offset
	const BASE_SPEED = 600
	
	for i in range(ARROWS_PER_VOLLEY):
		var arrow = ARROW_SCENE.instantiate()
		get_parent().add_child(arrow)
		arrow.global_position = arrow_start
		
		var spread_x = (i - 2) * 90
		var velocity_x = dir_sign * BASE_SPEED + spread_x
		velocity_x = clamp(velocity_x, -750, 750)
		var velocity_y = 60
		
		arrow.launch(Vector2(velocity_x, velocity_y))


# ========================
# 后撤行为（物理安全版）
# ========================

func _start_retreat():
	_fire_retreat_arrows()
	
	var face_dir = sign(player_node.global_position.x - global_position.x)
	sprite_visual.flip_h = face_dir < 0
	
	var retreat_dir = (global_position - player_node.global_position).normalized()
	velocity.x = retreat_dir.x * RETREAT_SPEED
	retreat_timer = 0.6  # 持续 0.6 秒


func _perform_retreat_finish():
	# 召唤小怪
	if is_instance_valid(basic_enemy_scene):
		var enemy = basic_enemy_scene.instantiate()
		enemy.global_position = global_position
		get_parent().add_child(enemy)
	
	skill_use_count += 1


# ========================
# 计时器回调
# ========================

func _on_state_timer_timeout():
	match current_state:
		STATE_SHOOT:
			if is_charging:
				is_charging = false
				_fire_arrows()
				skill_use_count += 1
				if skill_use_count >= MAX_SKILL_USES:
					_change_state(STATE_COOLDOWN)
				else:
					_change_state(STATE_CHASE)
					
		STATE_RETREAT:
			if is_charging:
				is_charging = false
				_start_retreat()
				
		STATE_COOLDOWN:
			skill_use_count = 0
			_change_state(STATE_CHASE)


# ========================
# 其他逻辑
# ========================

func _execute_chase():
	var dir_to_player = sign(player_node.global_position.x - global_position.x)
	if dir_to_player != 0:
		direction = dir_to_player
		sprite_visual.flip_h = direction < 0
	velocity.x = direction * SPEED * 1.5


func take_damage(amount: int, knockback_velocity: Vector2 = Vector2.ZERO):
	if current_state == STATE_DEAD:
		return

	var can_be_knocked_back = (current_state == STATE_COOLDOWN)
	
	if can_be_knocked_back:
		super.take_damage(amount, knockback_velocity)
	else:
		if is_invulnerable:
			return
		health -= amount
		is_invulnerable = true
		invulnerability_timer.start(INVULNERABILITY_TIME)
		sprite_visual.modulate = Color.RED
		
		for child in get_children():
			if child is HealthBar:
				child.show_for_duration(2.0)
		
		if health <= 0:
			_die()


func _die():
	sprite.play("death")
	_change_state(STATE_DEAD)


func is_ready_for_interaction() -> bool:
	return current_state == STATE_DEAD


func interact(player: CharacterBody2D):
	if current_state != STATE_DEAD:
		return

	var gm = get_node_or_null("/root/GameManager")
	if is_instance_valid(gm):
		if evidence_id != "":
			gm.add_evidence_item(evidence_id)
		gm.go_to_next_room()
	queue_free()


func get_max_health() -> int:
	return MAX_HEALTH


func show_interaction_prompt(show: bool):
	if is_instance_valid(INTERACT_PROMPT):
		INTERACT_PROMPT.visible = show
