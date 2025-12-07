extends Enemy 
class_name EliteEnemy

# --- 状态常量 ---
const STATE_PATROL = 0     
const STATE_CHASE = 1      
const STATE_DASH = 2       
const STATE_SMASH = 3      
const STATE_COOLDOWN = 4   
const STATE_DEAD = 5       

const MAX_HEALTH = 200

var current_state = STATE_PATROL
var dash_fixed_dir = 0

# --- 冲刺控制 ---
var is_dashing = false
var dash_start_position = Vector2.ZERO

# --- 攻击参数 ---
const CHASE_RANGE = 64 * 15  
const DASH_RANGE_MIN = 64.0 * 6
const DASH_RANGE_MAX = 64 * 10
const SMASH_RANGE = 64.0 * 6
const DASH_SPEED = 64*10
const SMASH_DAMAGE = 8      
const COOLDOWN_DURATION = 15.0
const MAX_DASH_DURATION = 2   

# --- 体力系统 ---
const MAX_SKILL_USES = 4     
var skill_use_count = 0         

# --- 节点引用 ---
@onready var state_timer = $StateTimer 
@onready var smash_area = $SmashArea   
@onready var dash_hurtbox = $DashHurtbox
@onready var interaction_area = $InteractionArea  
@onready var INTERACT_PROMPT = $InteractionPrompt
@onready var sprite_visual = $Sprite2D  # ← 关键：添加 Sprite2D 引用！
@onready var attacksfx = $Attack

@export var evidence_id: String = "charred_talisman"


func _ready():
	health = MAX_HEALTH
	var bar = preload("res://scenes/FloatingHealthBar.tscn").instantiate()
	bar.target = self
	bar.max_health = MAX_HEALTH
	add_child(bar)
	bar.z_index = 100
	
	state_timer.timeout.connect(_on_state_timer_timeout)
	dash_hurtbox.body_entered.connect(_on_dash_hurtbox_body_entered)
	if is_instance_valid(sprite) and sprite is AnimatedSprite2D:
		sprite.play("idle")
	if is_instance_valid(interaction_area):
		interaction_area.monitoring = false
		interaction_area.add_to_group("Interactable")
	else:
		push_warning("EliteEnemy 缺少 InteractionArea 子节点！")
	var hp_fill = StyleBoxFlat.new()
	hp_fill.bg_color = Color(1, 0, 0) 
	bar.get_child(0).add_theme_stylebox_override("fill", hp_fill)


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

	if current_state != STATE_DASH or not is_dashing:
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

	if dist <= SMASH_RANGE:
		_change_state(STATE_SMASH)
	elif dist >= DASH_RANGE_MIN and dist <= DASH_RANGE_MAX:
		_change_state(STATE_DASH)
	elif dist <= CHASE_RANGE:
		_change_state(STATE_CHASE)
	else:
		_change_state(STATE_PATROL)


func _change_state(new_state):
	if current_state == new_state:
		return

	current_state = new_state
	#print("精英怪：切换状态 -> ", current_state)
	
	match new_state:
		STATE_PATROL:
			sprite.play("idle")
			pass
		STATE_CHASE:
			sprite.play("idle")
			pass
		STATE_DASH:
			_face_player()
			dash_fixed_dir = sign(player_node.global_position.x - global_position.x)
			is_charging = true
			sprite.play("charging")
			state_timer.start(3)
		STATE_SMASH:
			_face_player()
			is_charging = true
			sprite.play("charging")
			state_timer.start(4)
		STATE_COOLDOWN:
			is_charging = false
			is_dashing = false
			state_timer.start(COOLDOWN_DURATION)
		STATE_DEAD:
			velocity = Vector2.ZERO
			is_charging = false
			is_dashing = false
			dash_hurtbox.monitoring = false
			smash_area.monitoring = false
			sprite_visual.modulate = Color(0.3, 0.3, 0.3, 1.0)  # ← 使用 sprite_visual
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
		STATE_DASH:
			
			if is_dashing:
				_execute_dash_with_collision(delta)
			else:
				velocity.x = 0
		STATE_SMASH:
			pass
		STATE_COOLDOWN:
			velocity.x = 0
		STATE_DEAD:
			sprite.play("death")
			return


func _on_state_timer_timeout():
	match current_state:
		STATE_DASH:
			if is_charging:
				is_charging = false
				is_dashing = true
				dash_hurtbox.monitoring = true
				dash_start_position = global_position
				state_timer.start(MAX_DASH_DURATION)
			else:
				_end_dash()
					
		STATE_SMASH:
			is_charging = false
			_execute_smash()
			skill_use_count += 1
			if skill_use_count >= MAX_SKILL_USES:
				_change_state(STATE_COOLDOWN)
			else:
				_change_state(STATE_CHASE)
				
		STATE_COOLDOWN:
			sprite.play("charging")
			skill_use_count = 0
			_change_state(STATE_CHASE)

func _face_player():
	if not is_instance_valid(player_node) or not is_instance_valid(sprite_visual):
		return
	var dir_to_player = player_node.global_position.x - global_position.x
	sprite_visual.flip_h = not dir_to_player < 0

func _end_dash():
	if not is_dashing:
		return
	is_dashing = false
	dash_hurtbox.monitoring = false
	skill_use_count += 1
	if skill_use_count >= MAX_SKILL_USES:
		_change_state(STATE_COOLDOWN)
	else:
		_change_state(STATE_CHASE)


func _execute_dash_with_collision(delta):
	sprite.play("dash")
	velocity.x = dash_fixed_dir * DASH_SPEED
	velocity.y += GRAVITY * delta
	move_and_slide()

	var should_end = false
	var collision_count = get_slide_collision_count()
	if collision_count > 0:
		for i in collision_count:
			var col = get_slide_collision(i)
			if col and abs(col.get_normal().y) < 0.7:
				should_end = true
				break

	if not is_on_floor() and velocity.y > 0:
		should_end = true

	if should_end:
		_end_dash()


func _on_dash_hurtbox_body_entered(body):
	if body.has_method("take_damage") and body.name == "Player":
		var knockback = Vector2(dash_fixed_dir * 400, -250)
		attacksfx.play()
		body.take_damage(10, knockback)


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


func _execute_chase():
	
	if not is_instance_valid(player_node):
		return
	_face_player()
	velocity.x = (1 if sprite_visual.flip_h else -1) * -SPEED * 1.5
	# 或更清晰的方式：
	# var dir = sign(player_node.global_position.x - global_position.x)
	# velocity.x = dir * SPEED * 1.5


func _execute_smash():
	for body in smash_area.get_overlapping_bodies():
		if body is CharacterBody2D and body.name == "Player": 
			var to_player = (body.global_position - global_position).normalized()
			var knockback = Vector2(to_player.x * 200, -400)
			attacksfx.play()
			sprite.play("squake")
			body.take_damage(SMASH_DAMAGE, knockback)


func _die():
	sprite.play("death")
	_change_state(STATE_DEAD)


# --- 交互接口（与 EliteArcher 完全一致）---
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
