extends CharacterBody2D
class_name Enemy

# --- 属性设置 ---
const SPEED = 64.0*3
const GRAVITY = 980.0
const DAMAGE_AMOUNT = 5
const INVULNERABILITY_TIME = 0.1
const ENEMY_HALF_HEIGHT = 64.0
const KNOCKBACK_FORCE = 300.0
const KNOCKBACK_UPWARD = 150.0

# 【新增】蓄力攻击参数
const MELEE_RANGE = 64*4
const CHARGE_TIME = 0.8
const ATTACK_COOLDOWN = 1.0

# 【新增】AI 视野参数
const VIEW_DISTANCE = 250.0   # 最大可见水平距离
const VIEW_HEIGHT = 100.0     # 垂直容忍范围

# 【新增】蓄力被打断概率（0.0 ~ 1.0）
const CHARGE_INTERRUPT_CHANCE = 0.5

var health = 50
var max_health = 50
var direction = 1
var is_invulnerable = false
var is_charging = false
var player_node: CharacterBody2D = null
var is_knocked_back = false
var knockback_duration = 0.5
var knockback_timer = 0.0
var last_turn_time = 0.0  # 上次转向的时间
const MIN_TURN_INTERVAL = 0.3  # 至少间隔 0.3 秒才能再次转向

# --- 节点引用 ---
@onready var hurtbox = $Hurtbox 
@onready var attack_hitbox = $AttackHitbox  # ← 新增 Hitbox
@onready var collision_shape_hurtbox = $Hurtbox/CollisionShape2D
@onready var invulnerability_timer = $InvulnerabilityTimer
@onready var charge_timer = $ChargeTimer
@onready var attack_cooldown_timer = $AttackCooldownTimer
@onready var sprite = $Sprite2D
@onready var vision_check = $VisionCheck
@onready var obstacle_check = $ObstacleCheck


signal enemy_died

# --- Godot 循环函数 ---

func _ready() -> void:
	if not self is Boss:  # 排除 Boss
		var bar = preload("res://scenes/FloatingHealthBar.tscn").instantiate()
		bar.target = self
		bar.max_health = health
		add_child(bar)
		bar.z_index = 100
	if is_instance_valid(sprite) and sprite is AnimatedSprite2D:
		sprite.play("idle")
	# 连接信号
	charge_timer.timeout.connect(_on_charge_timer_timeout)
	attack_cooldown_timer.timeout.connect(_on_attack_cooldown_timer_timeout)
	invulnerability_timer.timeout.connect(_on_invulnerability_timer_timeout)
	attack_hitbox.body_entered.connect(_on_attack_hitbox_body_entered)


func get_max_health() -> int:
	return max_health


func _physics_process(delta):
	# 1. 应用重力
	if not is_on_floor():
		velocity.y += GRAVITY * delta

	# 2. 获取玩家引用
	if not is_instance_valid(player_node):
		var gm = get_node_or_null("/root/GameManager")
		if is_instance_valid(gm) and gm.has_method("get_player_node"):
			player_node = gm.get_player_node()

	# 3. 更新击退状态
	if is_knocked_back:
		knockback_timer -= delta
		if knockback_timer <= 0:
			is_knocked_back = false

	# ===== AI 逻辑 =====
	if is_knocked_back:
		# 被击飞时：跳过 AI，仅受物理影响
		pass
	elif is_charging:
		# 蓄力时：保持静止，但可以面向玩家（可选）
		if is_instance_valid(player_node):
			direction = sign(player_node.global_position.x - global_position.x)
			sprite.flip_h = direction < 0
		# 清空水平速度，确保完全不动
		velocity.x = 0
	elif is_instance_valid(player_node):
		var can_see_player = _can_see_player()
		
		if can_see_player:
			# 冷却结束 + 未蓄力 → 才能发起新攻击
			if not is_charging and attack_cooldown_timer.is_stopped():
				var dist = global_position.distance_to(player_node.global_position)
				if dist < MELEE_RANGE:
					_start_charge_attack()
				else:
					_chase_ai(delta)
			else:
				# 蓄力中 或 冷却中 → 仍可追击（但不决策新攻击）
				_chase_ai(delta)
		else:
			_patrol_ai(delta)
	else:
		_patrol_ai(delta)

	move_and_slide()


# --- 视线检测 ---
func _can_see_player() -> bool:
	if not is_instance_valid(player_node):
		return false

	var player_pos = player_node.global_position
	var enemy_pos = global_position

	var dx = abs(player_pos.x - enemy_pos.x)
	var dy = abs(player_pos.y - enemy_pos.y)
	if dx > VIEW_DISTANCE or dy > VIEW_HEIGHT:
		return false

	var to_player = player_pos - enemy_pos
	var distance = to_player.length()
	if distance == 0:
		return false

	vision_check.target_position = to_player
	vision_check.force_raycast_update()

	if vision_check.is_colliding():
		var collider = vision_check.get_collider()
		return collider == player_node
	else:
		return false


# --- 追击行为 ---
# --- 追击行为 ---
func _chase_ai(delta):
	if not is_instance_valid(player_node):
		return

	# 面向玩家
	var target_dir = sign(player_node.global_position.x - global_position.x)
	if target_dir != 0:
		direction = target_dir
		sprite.flip_h = direction < 0

	# === 悬崖检测：确保前方有地面 ===
	$FloorCheck.target_position = Vector2(64 * direction, 15)
	if not $FloorCheck.is_colliding():
		velocity.x = 0
		return  # 停在边缘，不继续前进

	# === 障碍检测：尝试跳跃 ===
	var should_jump = false
	if is_on_floor():
		# 设置前方上方的射线，用于检测是否需要跳跃
		obstacle_check.target_position = Vector2(64 * direction, -32)
		obstacle_check.force_raycast_update()
		
		# 如果射线撞到东西，说明前方有障碍物
		if obstacle_check.is_colliding():
			should_jump = true

	# 正常水平移动
	velocity.x = direction * SPEED * 1.2

	# 执行跳跃（仅当地面且检测到障碍时）
	if should_jump and is_on_floor():
		velocity.y = -512  # 跳跃初速度，可根据 GRAVITY 调整
		# 可选：添加小延迟防止连续跳，此处暂不加


# --- 巡逻行为 ---
func _patrol_ai(delta):
	# 更新转向冷却
	last_turn_time += delta

	$WallCheck.target_position = Vector2(64 * direction, 0)
	$FloorCheck.target_position = Vector2(64 * direction, 15)
	
	var should_turn = $WallCheck.is_colliding() or not $FloorCheck.is_colliding()
	
	if should_turn and last_turn_time >= MIN_TURN_INTERVAL:
		direction *= -1
		sprite.flip_h = direction < 0 
		last_turn_time = 0.0  # 重置冷却
	
	velocity.x = direction * SPEED


# --- 攻击相关函数 ---

func _start_charge_attack():
	if not attack_cooldown_timer.is_stopped() or is_charging:
		return
	
	is_charging = true
	sprite.modulate = Color.YELLOW 
	charge_timer.start(CHARGE_TIME)
	
	# 立即面向玩家（即使蓄力也要朝正确方向）
	direction = sign(player_node.global_position.x - global_position.x)
	sprite.flip_h = direction < 0
	
	print("普通敌人开始蓄力...")


func _perform_melee_attack():
	# 启用 AttackHitbox 并自动定位到朝向一侧
	
	attack_hitbox.monitoring = true
	attack_hitbox.monitorable = true
	if is_instance_valid(sprite) and sprite is AnimatedSprite2D:
		sprite.play("attack")
	# 根据朝向设置 Hitbox 位置（假设偏移 32 像素）
	var offset = Vector2(32 * direction, 0)
	attack_hitbox.position = offset
	
	# 0.2 秒后关闭
	await get_tree().create_timer(0.2).timeout
	if is_instance_valid(attack_hitbox):
		attack_hitbox.monitoring = false
		attack_hitbox.monitorable = false


func _start_attack_cooldown():
	attack_cooldown_timer.start(ATTACK_COOLDOWN)
	print("普通敌人攻击进入冷却 (", ATTACK_COOLDOWN, "秒)")


func _die():
	print("敌人死亡")
	
	# === 生成治疗/回蓝粒子 ===
	var HealingOrbScene = preload("res://scenes/HealingOrb.tscn")
	for i in range(5):
		var orb = HealingOrbScene.instantiate()
		get_parent().add_child(orb)
		orb.global_position = global_position
		
		var player = get_tree().get_first_node_in_group("player")
		if player:
			orb.set_target(player)
	
	queue_free()


# --- 信号处理 ---

func _on_charge_timer_timeout():
	is_charging = false
	sprite.modulate = Color.WHITE
	_perform_melee_attack()
	_start_attack_cooldown()


func _on_attack_cooldown_timer_timeout():
	pass 


func _on_invulnerability_timer_timeout():
	is_invulnerable = false
	sprite.modulate = Color.WHITE


func _on_attack_hitbox_body_entered(body):
	if body.name == "Player" and body.has_method("take_damage"):
		body.take_damage(DAMAGE_AMOUNT)
		print("敌人通过 Hitbox 攻击命中玩家！")
		# 可选：立即关闭避免多次触发（但我们已在 _perform_melee_attack 中定时关闭）
		# attack_hitbox.monitoring = false


# --- 受伤逻辑 ---
func take_damage(amount: int, knockback_velocity: Vector2 = Vector2.ZERO):
	if is_invulnerable: 
		return
	
	health -= amount
	is_invulnerable = true
	invulnerability_timer.start(INVULNERABILITY_TIME)
	sprite.modulate = Color.RED
	
	# 显示血条
	if not self is Boss:
		for child in get_children():
			if child is HealthBar:
				child.show_for_duration(2.0)
	
	# === 按概率打断蓄力 ===
	if is_charging:
		if randf() < CHARGE_INTERRUPT_CHANCE:
			is_charging = false
			if not charge_timer.is_stopped():
				charge_timer.stop()
				sprite.modulate = Color.WHITE
			print("敌人蓄力被成功打断！")
		else:
			print("敌人扛住了攻击，继续蓄力！")
	
	# 击飞逻辑
	var apply_knockback = false
	var final_velocity = Vector2.ZERO
	
	if knockback_velocity != Vector2.ZERO:
		final_velocity = knockback_velocity
		apply_knockback = true
	else:
		var kb_dir = Vector2.ZERO
		if is_instance_valid(player_node):
			kb_dir = (global_position - player_node.global_position).normalized()
		else:
			kb_dir = Vector2(1, -0.5).normalized()
		final_velocity = Vector2(kb_dir.x * KNOCKBACK_FORCE, -KNOCKBACK_UPWARD)
		apply_knockback = true

	if apply_knockback:
		velocity = final_velocity
		is_knocked_back = true
		knockback_timer = knockback_duration
	
	if health <= 0:
		_die()
		

# Enemy.gd (基类)
func update_health_display():
	pass  # 子类实现
