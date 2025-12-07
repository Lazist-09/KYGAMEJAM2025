extends CharacterBody2D

# --- 角色属性 ---
const SPEED = 600.0
const JUMP_VELOCITY = -610.0
const HITBOX_DEFAULT_OFFSET_X = 80.0
const INTBOX_DEFAULT_OFFSET_X = 70.0
const PLAYER_Z_BOOST = 1
const INTERACT_ACTION = "interact"
const NODE_SCENE = preload("res://scenes/TransmitterNode.tscn")
const NODE_LAUNCH_SPEED = 1200.0
const BULLET_SCENE = preload("res://scenes/NodeBullet.tscn")
const ATTACKNUM = 10
var knockback_immunity_timer = 1.0  # 击飞免疫时间（防连续击飞）

# 【核心战斗属性】
var health = 100 :
	set(value):
		health = clamp(value, 0, max_health)
		health_changed.emit(health, max_health)
var max_health = 100:
	set(value):
		max_health = value
		health_changed.emit(health, max_health)
var is_invulnerable = false
const PLAYER_INVULNERABILITY_TIME = 1.0  # 受伤后无敌时间
var mp = 50:
	set(value):
		mp = clamp(value, 0, max_mp)
		mp_changed.emit(mp, max_mp)
var max_mp = 50:
	set(value):
		max_mp = value
		mp_changed.emit(mp, max_mp)

signal mp_changed(current, max)

# 【普通冲刺参数】
const DASH_SPEED = 64 * 15
const DASH_DURATION = 0.2
const DASH_COOLDOWN = 2.0
const DASH_INVULNERABILITY_TIME = 0.2
const DASH_MP_COST = 5

# 【冲刺斩击参数】
const SLASH_DASH_SPEED = 64 * 20
const SLASH_DASH_DISTANCE = 64 * 6
const SLASH_DURATION = 0.4
const SLASH_COOLDOWN = 6.0
const SLASH_PATH_DAMAGE = 15
const SLASH_END_DAMAGE = 40
const SKILL_MP_COST = 10

# 【土狼时间和跳跃缓冲】
const COYOTE_TIME = 0.15
const JUMP_BUFFER_TIME = 0.15

# 物理与状态
var gravity = ProjectSettings.get_setting("physics/2d/default_gravity")
var interactable_list: Array[Node] = []
var current_prompt_target: Node = null
var is_attacking = false
var is_dashing = false
var is_slash_dashing = false
var dash_direction = Vector2.ZERO
const KNOCKBACK_IMMUNITY_DURATION = 1.0

# 【冷却相关】
var dash_timer = 0.0
var skill_timer = 0.0

# 【土狼/跳跃状态】
var coyote_time_active = false
var jump_buffer_active = false
var has_jumped_in_air = false
var was_on_floor_last_frame = false

# --- 节点引用 ---
@onready var hitbox = $Hitbox
@onready var attack_cooldown_timer = $AttackCooldownTimer
@onready var interaction_area = $InteractionArea
@onready var invulnerability_timer = $InvulnerabilityTimer
@onready var coyote_timer = $CoyoteTimer
@onready var jump_buffer_timer = $JumpBufferTimer
@onready var dash_cooldown_timer = $DashCooldownTimer
@onready var slash_cooldown_timer = $SlashCooldownTimer
@onready var animated_sprite = $AnimatedSprite2D  # 唯一视觉节点
@onready var attack_sfx = $AudioPlayers/Attack
@onready var dash_sfx = $AudioPlayers/Dash
@onready var skill_sfx = $AudioPlayers/Skill
@onready var jump_sfx = $AudioPlayers/Jump


signal health_changed(current, max)

func reset():
	health = max_health
	mp = max_mp
	visible = true


func _ready():
	add_to_group("player")
	print("【Player】初始化前: health=", health, " max_health=", max_health)
	coyote_timer.timeout.connect(_on_coyote_timer_timeout)
	jump_buffer_timer.timeout.connect(_on_jump_buffer_timer_timeout)
	dash_cooldown_timer.timeout.connect(_on_dash_cooldown_timer_timeout)
	invulnerability_timer.timeout.connect(_on_invulnerability_timer_timeout)

	# 初始化动画
	animated_sprite.play("idle")
	
	# 启动每秒回蓝协程
	_start_mp_regen()

# 公开方法：获取剩余冷却时间（秒）
func get_dash_remaining() -> float:
	return max(0.0, dash_timer)

func get_skill_remaining() -> float:
	return max(0.0, skill_timer)

func get_dash_cooldown() -> float:
	return DASH_COOLDOWN

func get_skill_cooldown() -> float:
	return SLASH_COOLDOWN

# ==============================
# 每秒回蓝系统（无额外节点）
# ==============================

func _get_dash_time():
	return  DASH_COOLDOWN
	
func _get_skill_time():
	return SLASH_COOLDOWN

func _start_mp_regen():
	await _mp_regen_loop()


func _mp_regen_loop():
	const REGEN_AMOUNT = 1  # 每秒回复 1 点 MP
	while true:
		if health > 0 and mp < max_mp:
			restore_mana(REGEN_AMOUNT)
		await get_tree().create_timer(1.0).timeout


# ==============================
# 物理处理
# ==============================

func _physics_process(delta):
	if dash_timer > 0:
		dash_timer -= delta
	if skill_timer > 0:
		skill_timer -= delta
	if knockback_immunity_timer > 0:
		knockback_immunity_timer -= delta
	
	
	# 【动作优先级 1：冲刺斩击/普通冲刺】
	if is_slash_dashing or is_dashing:
		move_and_slide()
		return

	# 1. 应用重力
	velocity.y += gravity * delta

	# =======================================================
	# 【土狼时间逻辑/跳跃逻辑】
	# =======================================================
	var is_currently_on_floor = is_on_floor()

	if is_currently_on_floor:
		coyote_time_active = false
		has_jumped_in_air = false
		coyote_timer.stop()
		was_on_floor_last_frame = true
	elif was_on_floor_last_frame and not is_currently_on_floor and velocity.y > 0 and not has_jumped_in_air:
		coyote_timer.start(COYOTE_TIME)
		coyote_time_active = true
		was_on_floor_last_frame = false
	elif not is_currently_on_floor:
		was_on_floor_last_frame = false

	var can_jump = is_currently_on_floor or coyote_time_active

	# 2. 跳跃输入
	if Input.is_action_just_pressed("jump"):
		if can_jump:
			if not is_currently_on_floor and has_jumped_in_air:
				jump_buffer_timer.start(JUMP_BUFFER_TIME)
				jump_buffer_active = true
			else:
				_execute_jump()
				jump_buffer_timer.stop()
				jump_buffer_active = false
		else:
			jump_buffer_timer.start(JUMP_BUFFER_TIME)
			jump_buffer_active = true

	# 3. 缓冲跳跃触发
	if jump_buffer_active and can_jump:
		if not is_currently_on_floor and has_jumped_in_air:
			pass
		else:
			_execute_jump()
			jump_buffer_timer.stop()
			jump_buffer_active = false

	# =======================================================
	# 【移动与翻转】
	# =======================================================
	var direction = Input.get_axis("move_left", "move_right")

	if direction:
		velocity.x = direction * SPEED
		if direction > 0:
			animated_sprite.flip_h = false
			hitbox.position.x = HITBOX_DEFAULT_OFFSET_X
			interaction_area.position.x = INTBOX_DEFAULT_OFFSET_X
		elif direction < 0:
			animated_sprite.flip_h = true
			hitbox.position.x = -HITBOX_DEFAULT_OFFSET_X
			interaction_area.position.x = -INTBOX_DEFAULT_OFFSET_X
	else:
		velocity.x = move_toward(velocity.x, 0, SPEED)

	# =======================================================
	# 【状态机动画更新】
	# =======================================================
	
	var current_state = ""
	
	if is_attacking:
		current_state = "attack"
	elif has_jumped_in_air:
		if velocity.y < -1:
			current_state = "jump"
		else:
			current_state = "fall"
	elif abs(velocity.x) > 1:
			current_state = "run"
	else:
		current_state = "idle"
		
	match current_state:
		"attack":
			pass 
		"jump":
			animated_sprite.play("jump")
		"run":
			animated_sprite.play("run")
		"idle":
			animated_sprite.play("idle")
		"fall":
			animated_sprite.play("air")
	
	_update_closest_interactable()
	move_and_slide()


# ==============================
# 输入与动作
# ==============================

func _input(event):
	if event.is_action_pressed("attack") and not is_attacking and attack_cooldown_timer.is_stopped():
		_perform_attack()
		
	if event.is_action_pressed(INTERACT_ACTION):
		_trigger_interaction()
		
	if event.is_action_pressed("deploy_node"):
		_try_deploy_node()
	
	if event.is_action_pressed("dash"):
		_try_dash()
	
	if event.is_action_pressed("skill"):
		_try_slash_dash()


# ==============================
# 普通冲刺
# ==============================

func _try_dash():
	if is_attacking or is_dashing or is_slash_dashing or not dash_cooldown_timer.is_stopped() or health <= 0:
		return

	if mp < DASH_MP_COST:
		return

	var input_dir = Input.get_axis("move_left", "move_right")
	if input_dir != 0:
		dash_direction = Vector2(input_dir, 0)
	else:
		dash_direction = Vector2(-1 if animated_sprite.flip_h else 1, 0)

	_perform_dash()

func _perform_dash():
	if mp <DASH_MP_COST: return
	mp -= DASH_MP_COST
	is_dashing = true
	velocity = dash_direction * DASH_SPEED

	if dash_sfx.stream and not dash_sfx.playing:
		dash_sfx.play()

	# ...其余代码...
	is_dashing = true
	velocity = dash_direction * DASH_SPEED

	is_invulnerable = true
	$InvulnerabilityTimer.stop()
	$InvulnerabilityTimer.start(DASH_INVULNERABILITY_TIME)
	animated_sprite.modulate = Color(0.5, 0.5, 1.0, 0.7)

	animated_sprite.play("run")

	var dash_timer = Timer.new()
	dash_timer.one_shot = true
	add_child(dash_timer)
	dash_timer.start(DASH_DURATION)
	await dash_timer.timeout

	is_dashing = false
	dash_timer.queue_free()

	if not is_invulnerable:
		animated_sprite.modulate = Color.WHITE
		
	self.dash_timer = DASH_COOLDOWN # 开始冷却计时
	dash_cooldown_timer.start(DASH_COOLDOWN)
	
	


# ==============================
# 冲刺斩击（新技能）
# ==============================

func _try_slash_dash():
	if is_attacking or is_dashing or is_slash_dashing or health <= 0:
		return
	if not slash_cooldown_timer.is_stopped():
		return
		
	if mp < SKILL_MP_COST:
		return
	var input_dir = Input.get_axis("move_left", "move_right")
	var dir = Vector2.ZERO
	if input_dir != 0:
		dir = Vector2(input_dir, 0)
	else:
		dir = Vector2(-1 if animated_sprite.flip_h else 1, 0)
	
	_perform_slash_dash(dir)

func _perform_slash_dash(direction: Vector2):
	mp -= SKILL_MP_COST
	if skill_sfx.stream and not skill_sfx.playing:
		skill_sfx.play()

	print(">>> _perform_slash_dash 被调用！方向：", direction)
	is_slash_dashing = true
	velocity = direction * SLASH_DASH_SPEED
	
	is_invulnerable = true
	$InvulnerabilityTimer.stop()
	animated_sprite.modulate = Color(1.0, 1.0, 1.0, 0.9)
	
	_spawn_afterimages()
	_start_path_damage_check(direction)
	
	var end_timer = Timer.new()
	end_timer.one_shot = true
	add_child(end_timer)
	end_timer.timeout.connect(_on_slash_dash_end.bind(direction))
	
	end_timer.start(SLASH_DURATION)

	animated_sprite.play("skill_dash")
	

func _spawn_afterimages():
	if not is_slash_dashing:
		return

	var current_anim = animated_sprite.animation
	var current_frame = animated_sprite.frame
	var texture = null
	if animated_sprite.sprite_frames and animated_sprite.sprite_frames.has_animation(current_anim):
		texture = animated_sprite.sprite_frames.get_frame_texture(current_anim, current_frame)

	var afterimage = Sprite2D.new()
	afterimage.texture = texture
	afterimage.flip_h = animated_sprite.flip_h
	afterimage.scale = animated_sprite.scale
	afterimage.modulate = Color(1, 1, 1, 0.3)
	afterimage.position = Vector2.ZERO
	afterimage.z_index = animated_sprite.z_index - 1
	add_child(afterimage)
	
	var fade_timer = Timer.new()
	fade_timer.one_shot = true
	afterimage.add_child(fade_timer)
	fade_timer.timeout.connect(func(): afterimage.queue_free())
	fade_timer.start(0.3)
	
	if is_slash_dashing:
		await get_tree().create_timer(0.05).timeout
		_spawn_afterimages()

func _start_path_damage_check(direction: Vector2):
	if not is_slash_dashing:
		return
	
	var hit_enemies = []
	for area in get_tree().get_nodes_in_group("Hurtbox"):
		if area.is_inside_tree():
			var enemy = area.get_parent()
			if enemy and enemy.is_in_group("Enemy"):
				if global_position.distance_to(enemy.global_position) < 40:
					if not hit_enemies.has(enemy):
						hit_enemies.append(enemy)
	
	for enemy in hit_enemies:
		var to_enemy = (enemy.global_position - global_position).normalized()
		enemy.take_damage(SLASH_PATH_DAMAGE, Vector2(to_enemy.x * 200, -100))
	
	if is_slash_dashing:
		await get_tree().process_frame
		_start_path_damage_check(direction)

func _on_slash_dash_end(direction: Vector2):
	var end_area = Area2D.new()
	var shape = CircleShape2D.new()
	shape.radius = 60
	var col_shape = CollisionShape2D.new()
	col_shape.shape = shape
	end_area.add_child(col_shape)
	add_child(end_area)
	end_area.global_position = global_position
	
	await get_tree().process_frame
	
	for area in end_area.get_overlapping_areas():
		if area.is_in_group("Hurtbox"):
			var enemy = area.get_parent()
			if enemy and enemy.is_in_group("Enemy"):
				var to_enemy = (enemy.global_position - global_position).normalized()
				enemy.take_damage(SLASH_END_DAMAGE, Vector2(to_enemy.x * 300, -250))
	
	end_area.queue_free()
	
	is_slash_dashing = false
	velocity.x = 0
	skill_timer = SLASH_COOLDOWN
	slash_cooldown_timer.start(SLASH_COOLDOWN)
	
	if not ($InvulnerabilityTimer.time_left > 0):
		is_invulnerable = false
		animated_sprite.modulate = Color.WHITE


# ==============================
# 跳跃系统
# ==============================

func _execute_jump():
	
	velocity.y = JUMP_VELOCITY
	has_jumped_in_air = true
	coyote_timer.stop()
	jump_buffer_timer.stop()
	coyote_time_active = false
	jump_buffer_active = false
	if jump_sfx.stream:
		jump_sfx.play()
func _on_coyote_timer_timeout():
	coyote_time_active = false

func _on_jump_buffer_timer_timeout():
	jump_buffer_active = false

func _on_dash_cooldown_timer_timeout():
	dash_timer = 0.0
	pass
func _on_slash_cooldown_timer_timeout():
	skill_timer = 0.0 # 冷却结束


# ==============================
# 攻击系统
# ==============================

func _perform_attack():
	if attack_sfx.stream and not attack_sfx.playing:
		attack_sfx.play()
	is_attacking = true
	hitbox.monitoring = true
	var hit_areas = hitbox.get_overlapping_areas()
	
	var attack_anim = ["attack_up", "attack_down", "attack_slash"].pick_random()
	animated_sprite.play(attack_anim)

	for area in hit_areas:
		if area.is_in_group("Hurtbox") and area.get_parent().is_in_group("Enemy"):
			var enemy = area.get_parent()
			
			var to_enemy = enemy.global_position - global_position
			if to_enemy == Vector2.ZERO:
				to_enemy = Vector2(1, 0)
			
			var push_dir = to_enemy.normalized()
			var base_force = 300.0
			var actual_force = base_force
			
			if velocity.length() > 100.0:
				actual_force = velocity.length() * 0.8
			
			var knockback = Vector2(
				push_dir.x * actual_force,
				min(push_dir.y * actual_force * 0.3, -200)
			)
			
			enemy.take_damage(ATTACKNUM, knockback)

	var attack_duration_timer = Timer.new()
	add_child(attack_duration_timer)
	attack_duration_timer.one_shot = true
	attack_duration_timer.start(0.5)
	await attack_duration_timer.timeout

	is_attacking = false
	attack_duration_timer.queue_free()
	attack_cooldown_timer.start(0.2)


# ==============================
# 交互系统（关键修复点）
# ==============================

func _on_interaction_area_area_entered(area):
	var parent = area.get_parent()
	if parent and parent.has_method("interact") and not interactable_list.has(parent):
		interactable_list.append(parent)
		_update_closest_interactable()

func _on_interaction_area_area_exited(area):
	var parent = area.get_parent()
	if parent and interactable_list.has(parent):
		interactable_list.erase(parent)
		_update_closest_interactable()

func _trigger_interaction():
	print("玩家尝试交互，current_prompt_target =", current_prompt_target)
	if is_instance_valid(current_prompt_target):
		current_prompt_target.show_interaction_prompt(false)
		current_prompt_target.interact(self)
		print("交互ok")
		# ✅ 修复：不再自动从列表中移除对象！
		# 让区域系统管理列表，是否可交互由 is_ready_for_interaction() 控制
		current_prompt_target = null
		_update_closest_interactable()

func _update_closest_interactable():
	var closest_obj: Node = null
	var min_distance_sq = INF

	for obj in interactable_list:
		if is_instance_valid(obj):
			if obj.has_method("is_ready_for_interaction") and not obj.is_ready_for_interaction():
				continue
			var distance_sq = global_position.distance_squared_to(obj.global_position)
			if distance_sq < min_distance_sq:
				min_distance_sq = distance_sq
				closest_obj = obj
		else:
			interactable_list.erase(obj)
			if obj == current_prompt_target:
				current_prompt_target = null
				continue

	if closest_obj != current_prompt_target:
		if is_instance_valid(current_prompt_target):
			current_prompt_target.show_interaction_prompt(false)
		current_prompt_target = closest_obj
		if is_instance_valid(current_prompt_target):
			current_prompt_target.show_interaction_prompt(true)

func get_max_health() -> int:
	return max_health

func get_max_mp() -> int:
	return max_mp


# ==============================
# 部署节点
# ==============================

func _try_deploy_node():
	if GameManager.light_nodes <= 0:
		print("没有可部署的光节点!")
		return
	GameManager.add_nodes(-1)
	var bullet = BULLET_SCENE.instantiate()
	get_parent().add_child(bullet)
	bullet.global_position = global_position
	var target_pos = get_global_mouse_position()
	var dir = (target_pos - global_position).normalized()
	bullet.velocity = dir * NODE_LAUNCH_SPEED


# ==============================
# 受伤系统
# ==============================

func take_damage(amount: int, knockback_velocity: Vector2 = Vector2.ZERO):
	if is_slash_dashing:
		return
	
	if is_invulnerable or knockback_immunity_timer > 0:
		return
	
	health -= amount
	health = maxi(0, health)
	
	var should_apply_knockback = false
	if knockback_velocity != Vector2.ZERO:
		if is_on_floor():
			should_apply_knockback = true
		elif knockback_immunity_timer <= 0:
			should_apply_knockback = true
	
	if knockback_velocity.y >= 0:
		knockback_velocity.y = -300
	
	if should_apply_knockback:
		velocity = knockback_velocity
		knockback_immunity_timer = KNOCKBACK_IMMUNITY_DURATION
	
	if amount > 1:
		is_invulnerable = true
		invulnerability_timer.stop()
		invulnerability_timer.start(PLAYER_INVULNERABILITY_TIME)
		animated_sprite.modulate = Color(1, 1, 1, 0.5)
	
	emit_signal("health_changed", health, max_health)
	
	if health <= 0:
		_die()
		

# 回血（外部调用）
func heal(amount: int):
	health = min(health + amount, max_health)
	

# 回蓝（外部调用）
func restore_mana(amount: int):
	mp = min(mp + amount, max_mp)

func get_dash_mp_cost() -> int:
	return DASH_MP_COST

func get_skill_mp_cost() -> int:
	return SKILL_MP_COST

# ==============================
# 死亡
# ==============================

func _die():
	
	var gm = get_node_or_null("/root/GameManager")
	if gm:
		gm.show_result_ui(GameManager.GameResult.FAILURE)
	hide()
	set_process(false)
	set_physics_process(false)


# ==============================
# 无敌结束回调
# ==============================

func _on_invulnerability_timer_timeout():
	is_invulnerable = false
	animated_sprite.modulate = Color.WHITE
