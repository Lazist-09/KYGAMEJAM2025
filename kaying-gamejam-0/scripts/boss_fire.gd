extends Enemy
class_name Boss

# --- 状态定义/攻击类型枚举 (保持不变) ---
enum State {
	IDLE, CHASE, PRE_ATTACK, EXECUTING, RECOVERY, TRANSITION, DEAD
}
enum AttackType {
	NONE, P1_SMASH, P1_DASH, P1_ARROW, P2_EXPLODE, P2_ZONE, P2_PILLAR
}

# --- 属性配置 (新增伤害常量) ---
const BOSS_MAX_HP_BASE = 300
const PHASE_2_THRESHOLD = 0.6
const RECOVERY_TIME = 1.2
const RECOVERY_TIME_P2 = 1.5
const DASH_SPEED = 800.0
const SMASH_IMPACT_DAMAGE = 15    # 震地冲击高伤
const DASH_IMPACT_DAMAGE = 10    # 冲锋直接命中伤害 (低一些，因为是持续判定)
const P2_EXPLODE_DAMAGE = 20      # P2 自爆领域爆炸高伤
const P2_PILLAR_DAMAGE = 15       # P2 火柱高伤
# 焚烬领域 (P2_ZONE) 不造成即时伤害，只生成DOT区域

# --- CD 配置 (保持不变) ---
var cd_modifiers = 1.0
const CD_SMASH_BASE = 6.0
const CD_DASH_BASE = 8.0
const CD_ARROW_BASE = 5.0
const CD_SPECIAL_P2 = 10.0

# --- 引用预加载/运行时变量/节点引用 (保持不变) ---
const FIRE_ZONE_SCENE = preload("res://scenes/fire_zone.tscn") 
const FIRE_ARROW_SCENE = preload("res://scenes/fire_projectile.tscn")
var gm = get_node_or_null("/root/GameManager")
# ... (其他运行时变量和 _ready, _physics_process 保持不变)
var current_state = State.IDLE
var current_attack = AttackType.NONE
var is_phase_2 = false
var dash_target_pos = Vector2.ZERO
var cooldowns = {
	AttackType.P1_SMASH: 0.0,
	AttackType.P1_DASH: 0.0,
	AttackType.P1_ARROW: 0.0,
	"P2_SPECIAL": 0.0
}
var state_timer = 0.0
var has_dealt_dash_damage = false
var p2_pillar_target_x = 0.0
@onready var sprite_visual = $Sprite2D # 假设有这个节点

signal health_changed(current, max)

func _ready():
	#super._ready()
	var max_health = BOSS_MAX_HP_BASE
	# ✅ 修改：根据 GameManager 的 debuff 比例计算初始血量
	gm = get_node_or_null("/root/GameManager")
	var debuff_percent = 0.0
	if is_instance_valid(sprite) and sprite is AnimatedSprite2D:
		sprite.play("idle")
	if is_instance_valid(gm):
		# 读取辩论削弱比例
		debuff_percent = gm.boss_debuff_percentage
		
	# 计算初始血量: 基础血量 * (1 - 削弱比例)
	health = int(BOSS_MAX_HP_BASE * (1.0 - debuff_percent))
	
	# 确保血量至少为 1，除非 debuff >= 1.0 (完全胜利)
	if health <= 0 and debuff_percent < 1.0:
		health = 1 
	
	print("【Boss】初始血量：", health, " (削弱 ", debuff_percent * 100, "%)")
	
	is_knocked_back = false
	
	
	if gm and gm.has_method("register_boss"):
		gm.register_boss(self)
		
	gm.show_notification("小心！吸收了宿主力量的怪物十分强大，它留下来的区域会造成持续伤害，请务必小心！")

func _physics_process(delta):
	# 1. 重力 (始终生效)
	if not is_on_floor():
		velocity.y += GRAVITY * delta

	# 2. 冷却时间流逝
	_update_cooldowns(delta)
	
	# 3. 状态机逻辑
	match current_state:
		State.IDLE:
			_process_idle(delta)
		State.CHASE:
			_process_chase(delta)
		State.PRE_ATTACK:
			# 冻结移动，等待前摇结束
			velocity.x = 0
			_check_timer_transition(delta, State.EXECUTING, "_start_execution")
		State.EXECUTING:
			_process_execution(delta)
		State.RECOVERY:
			velocity.x = 0
			_check_timer_transition(delta, State.IDLE, "")
		State.TRANSITION:
			velocity.x = 0
			_check_timer_transition(delta, State.IDLE, "_finish_transition")
		State.DEAD:
			velocity = Vector2.ZERO
	
	move_and_slide()

# --- 核心决策逻辑 ---

func _process_idle(delta):
	if not is_instance_valid(player_node):
		player_node = GameManager.get_player_node()
		return
	if is_instance_valid(sprite) and sprite is AnimatedSprite2D:
		sprite.play("idle")
	# 检查转阶段
	if not is_phase_2 and (float(health) / BOSS_MAX_HP_BASE) <= PHASE_2_THRESHOLD:
		_start_phase_transition()
		return

	# AI 决策
	var dist = global_position.distance_to(player_node.global_position)
	var chosen_attack = _decide_attack(dist)
	
	if chosen_attack != AttackType.NONE:
		_prepare_attack(chosen_attack)
	else:
		# 无技能可用，根据距离决定是否移动
		if dist > 400:
			current_state = State.CHASE
		else:
			velocity.x = 0 # 距离合适，等待CD

func _process_chase(delta):
	if not is_instance_valid(player_node): return
	if is_instance_valid(sprite) and sprite is AnimatedSprite2D:
		sprite.play("idle")
	
	# 简单的追逐
	var dir = sign(player_node.global_position.x - global_position.x)
	velocity.x = dir * SPEED
	
	# 翻转 Sprite
	if dir != 0: sprite_visual.flip_h = (dir < 0)
	
	# 如果有技能好了，切回 IDLE 进行决策
	if _has_available_skill():
		current_state = State.IDLE

# --- 攻击决策系统 ---

func _decide_attack(dist: float) -> AttackType:
	# 优先级 1: P2 独立特殊技能系统
	if is_phase_2 and cooldowns["P2_SPECIAL"] <= 0:
		if dist < 100: return AttackType.P2_EXPLODE
		if dist < 300: return AttackType.P2_ZONE
		return AttackType.P2_PILLAR

	# 优先级 2: 常规技能 (P1 & P2 共有)
	# 检查顺序：箭矢(远) -> 冲锋(中) -> 震地(近)
	if dist > 350 and cooldowns[AttackType.P1_ARROW] <= 0:
		return AttackType.P1_ARROW
		
	if dist > 150 and dist <= 350 and cooldowns[AttackType.P1_DASH] <= 0:
		return AttackType.P1_DASH
		
	if dist <= 150 and cooldowns[AttackType.P1_SMASH] <= 0:
		return AttackType.P1_SMASH
		
	return AttackType.NONE

func _has_available_skill() -> bool:
	if cooldowns[AttackType.P1_SMASH] <= 0: return true
	if cooldowns[AttackType.P1_DASH] <= 0: return true
	if cooldowns[AttackType.P1_ARROW] <= 0: return true
	if is_phase_2 and cooldowns["P2_SPECIAL"] <= 0: return true
	return false

# --- 攻击执行流程 ---

func _prepare_attack(type: AttackType):
	current_attack = type
	current_state = State.PRE_ATTACK
	velocity.x = 0
	
	# 设置前摇时间和视觉提示 (根据技能不同调整)
	var pre_time = 0.5
	match type:
		AttackType.P1_SMASH: 
			pre_time = 1.6
			print("Boss: 震地前摇...")
		AttackType.P1_DASH: 
			pre_time = 1.2
			print("Boss: 冲锋蓄力...")
		AttackType.P1_ARROW: 
			pre_time = 2.0
			print("Boss: 瞄准射击...")
		AttackType.P2_PILLAR:
			if is_instance_valid(player_node):
				p2_pillar_target_x = player_node.global_position.x
			else:
				p2_pillar_target_x = global_position.x + 200
			pre_time = 1.0 # 给予玩家反应时间
			_spawn_pillar_warning() # 提前显示警告线

	state_timer = pre_time
	sprite_visual.modulate = Color(2, 0.5, 0.5) # 变亮红预警

func _start_execution():
	current_state = State.EXECUTING
	sprite_visual.modulate = Color.WHITE
	
	# 进入 CD
	_set_cooldown(current_attack)
	
	match current_attack:
		AttackType.P1_SMASH:
			_exec_smash()
			_enter_recovery()
		AttackType.P1_DASH:
			# 冲锋是持续动作，特殊处理
			_exec_dash_start() 
		AttackType.P1_ARROW:
			_exec_arrow()
			_enter_recovery()
		AttackType.P2_EXPLODE:
			_exec_p2_explode()
			_enter_recovery(RECOVERY_TIME_P2)
		AttackType.P2_ZONE:
			_exec_p2_zone()
			_enter_recovery(RECOVERY_TIME_P2)
		AttackType.P2_PILLAR:
			_exec_p2_pillar()
			_enter_recovery(RECOVERY_TIME_P2)


# --- 具体的技能实现 (重点修改) ---

# 辅助函数：检测玩家是否在给定半径内
func _is_player_in_range(center: Vector2, radius: float) -> bool:
	if is_instance_valid(player_node):
		return center.distance_to(player_node.global_position) <= radius
	return false

func _exec_smash():
	# [主伤害]：原地猛击，对半径 100px 内的玩家造成高额伤害
	if _is_player_in_range(global_position, 64.0*3):
		# 击飞方向：向外，向上
		
		var knockback_dir = (player_node.global_position - global_position).normalized()
		var knockback_velocity = Vector2(knockback_dir.x * 300, -200)
		sprite_visual.play("smash")
		player_node.take_damage(SMASH_IMPACT_DAMAGE, knockback_velocity)
		
	# [次要伤害]：生成圆形燃烧地面（半径 100 像素）
	_spawn_fire_zone(global_position, Vector2(6, 1))

func _exec_dash_start():
	sprite_visual.play("smash")
	# 冲锋是一个持续动作，主伤害判定在 _process_execution 中
	var dir = sign(player_node.global_position.x - global_position.x)
	if dir == 0: dir = 1
	dash_target_pos = global_position + Vector2(dir * 400, 0)

func _process_execution(delta):
	# 只有持续性动作需要在这里处理 (如 Dash)
	if current_attack == AttackType.P1_DASH:
		var distance = abs(dash_target_pos.x - global_position.x)

		var dir = sign(dash_target_pos.x - global_position.x)
		
		velocity.x = dir * DASH_SPEED
		
		# --- 修改 _process_execution 中的 Dash 部分 ---
	if current_attack == AttackType.P1_DASH:
		var distance = abs(dash_target_pos.x - global_position.x)
		var dir = sign(dash_target_pos.x - global_position.x)
		velocity.x = dir * DASH_SPEED
	
	# [主伤害]：仅当未造成过伤害 且 玩家在范围内 → 才尝试造成伤害
		if not has_dealt_dash_damage and _is_player_in_range(global_position, 50.0):
		# 即使玩家处于无敌状态，我们也记录“已尝试伤害”
		# 这样不会因为无敌而反复触发
			has_dealt_dash_damage = true
		
		# 调用 take_damage，由 Player 自行判断是否实际扣血
			player_node.take_damage(DASH_IMPACT_DAMAGE, Vector2(dir * 400, -150))

		# [次要伤害]：冲锋过程中生成线性燃烧地面
		if Engine.get_physics_frames() % 5 == 0: # 每几帧生成一个
			_spawn_fire_zone(global_position, Vector2(0.5, 0.5)) # 宽 40 像素，生成小火区
			
		# 到达或撞墙停止
		if distance < 20 or is_on_wall():
			velocity.x = 0
			_enter_recovery()

func _exec_arrow():
	# 火矢本身的主伤害判定在 fire_projectile.gd 的 _explode() 中处理
	# ... (保持发射逻辑不变)
	var dir_sign = sign(player_node.global_position.x - global_position.x)
	if dir_sign == 0: dir_sign = 1
	sprite_visual.flip_h = (dir_sign < 0)
	
	for i in range(3):
		var arrow = FIRE_ARROW_SCENE.instantiate()
		get_parent().add_child(arrow)
		var spawn_offset = Vector2(dir_sign * 60, -40)
		arrow.global_position = global_position + spawn_offset
		
		var target_pos = player_node.global_position
		var velocity_x = (target_pos.x - arrow.global_position.x) * (1.2 + i * 0.1) 
		velocity_x = clamp(velocity_x, -800, 800)
		sprite_visual.play("arrow")
		arrow.launch(Vector2(velocity_x, -600))
		
func _exec_p2_explode():
	# [主伤害]：自爆领域，立即对玩家造成高额伤害
	# 爆炸范围大，使用更大的半径 (例如 200px)
	print("Boss: 自爆")
	if _is_player_in_range(global_position, 200.0):
		# 造成高额伤害，强力击飞
		var knockback_dir = (player_node.global_position - global_position).normalized()
		var knockback_velocity = Vector2(knockback_dir.x * 500, -350)
		player_node.take_damage(P2_EXPLODE_DAMAGE, knockback_velocity)
	
	# [次要伤害]：生成持续 1.5s 的膨胀火焰球，时间结束或玩家离开时立即引爆...
	# 由于爆炸在 EXECUTING 阶段瞬间完成了，这里的火区只作为爆炸后的残
	_spawn_fire_zone(global_position, Vector2(4.0, 4.0)) # 大范围残留

func _exec_p2_zone():
	# [主伤害]：焚烬领域不造成即时伤害，只提供 DOT 和 Debuff
	print("Boss: 焚烬领域！")
	# [次要伤害]：在玩家当前位置生成持续扣血并叠加Debuff的区域
	_spawn_fire_zone(player_node.global_position, Vector2(2.5, 2.5))

func _exec_p2_pillar():
	# [主伤害]：火柱，对垂直区域内的玩家造成高额伤害
	var pillar_x = p2_pillar_target_x
	
	# 使用临时 Area2D 进行瞬间伤害判定 (宽度 40px)
	# (如果玩家在 40px 宽度的火柱 X 范围内，且 Y 在屏幕内)
	if abs(player_node.global_position.x - pillar_x) <= 20: 
		# 火柱穿透平台，高额伤害，极强击飞（向上）
		player_node.take_damage(P2_PILLAR_DAMAGE, Vector2(0, -500)) 
	
	# [次要伤害]：生成持续 0.4 秒的火柱视觉/残留
	var pillar_pos = Vector2(pillar_x, global_position.y - 300) 
	_spawn_fire_zone(pillar_pos, Vector2(1.0, 15.0), 0.4) # 持续 0.4 秒



func _spawn_pillar_warning():
	# 使用已缓存的 p2_pillar_target_x，而不是实时玩家位置
	var warning_line = Line2D.new()
	warning_line.width = 8
	warning_line.default_color = Color(1, 0.3, 0.1, 0.6)
	warning_line.antialiased = true
	
	var top_y = -400
	var bottom_y = 1000
	warning_line.points = [
		Vector2(p2_pillar_target_x, top_y),
		Vector2(p2_pillar_target_x, bottom_y)
	]
	
	get_parent().add_child(warning_line)
	
	await get_tree().create_timer(1.0).timeout
	if is_instance_valid(warning_line):
		warning_line.queue_free()

# --- 辅助功能 ---
# 辅助函数：_spawn_fire_zone 新增可选的持续时间参数
func _spawn_fire_zone(pos: Vector2, scale_factor: Vector2, duration: float = 3.0):
	var zone = FIRE_ZONE_SCENE.instantiate()
	get_parent().add_child(zone)
	zone.global_position = pos
	zone.global_position.y += 64
	zone.scale = scale_factor
	zone.life_timer = duration # 将持续时间传递给 FireZone 脚本

func _enter_recovery(duration = RECOVERY_TIME):
	current_state = State.RECOVERY
	state_timer = duration
	# 视觉提示：Boss 变暗或喘息
	sprite_visual.modulate = Color(0.7, 0.7, 0.7) 
	if current_attack == AttackType.P1_DASH:
		has_dealt_dash_damage = false

func _start_phase_transition():
	if is_instance_valid(gm):
		gm.show_notification("小心，boss开始狂暴了")
	is_phase_2 = true
	current_state = State.TRANSITION
	state_timer = 2.0
	cd_modifiers = 0.6 # CD 缩短
	
	# 清除场上所有火 (需要 FireZone 处于 "FireHazard" 组)
	get_tree().call_group("FireHazard", "extinguish")
	
	# 震开玩家
	var dir = sign(player_node.global_position.x - global_position.x)
	player_node.take_damage(0, Vector2(dir * 500, -300))

func _finish_transition():
	current_state = State.IDLE
	sprite_visual.modulate = Color(1.0, 0.6, 0.2) # 永久变橙色

# --- CD 管理 ---

func _update_cooldowns(delta):
	for k in cooldowns.keys():
		if cooldowns[k] > 0:
			cooldowns[k] -= delta
	
	if current_state == State.PRE_ATTACK or current_state == State.RECOVERY or current_state == State.TRANSITION:
		state_timer -= delta

func _check_timer_transition(delta, next_state, callback_func_name):
	if state_timer <= 0:
		current_state = next_state
		if callback_func_name != "":
			call(callback_func_name)

func _set_cooldown(type: AttackType):
	var base = 0.0
	match type:
		AttackType.P1_SMASH: base = CD_SMASH_BASE
		AttackType.P1_DASH: base = CD_DASH_BASE
		AttackType.P1_ARROW: base = CD_ARROW_BASE
		AttackType.P2_EXPLODE, AttackType.P2_ZONE, AttackType.P2_PILLAR:
			cooldowns["P2_SPECIAL"] = CD_SPECIAL_P2 * cd_modifiers
			return # 特殊技能共享独立CD，不影响普通技能
			
	cooldowns[type] = base * cd_modifiers

# --- 覆盖受伤逻辑 ---
func take_damage(amount: int, knockback_velocity: Vector2 = Vector2.ZERO):
	# 如果处于死亡、转阶段或无敌状态，直接返回
	if current_state == State.DEAD or current_state == State.TRANSITION:
		return
		
	# 【新增】检查无敌帧 —— 与 EliteEnemy 行为一致
	if is_invulnerable:
		return

	# 扣血
	health -= amount
	
	# 进入无敌状态
	is_invulnerable = true
	invulnerability_timer.start(INVULNERABILITY_TIME)  # ← 来自 Enemy 基类
	
	# 视觉反馈：闪红
	sprite_visual.modulate = Color.RED
	
	# 发出信号
	emit_signal("health_changed", health, BOSS_MAX_HP_BASE)
	
	# 恢复颜色（异步）
	await get_tree().create_timer(0.1).timeout
	if current_state != State.PRE_ATTACK:  # 不覆盖预警红
		if is_phase_2:
			sprite_visual.modulate = Color(1.0, 0.6, 0.2)
		else:
			sprite_visual.modulate = Color.WHITE
	
	# 死亡检测
	if health <= 0:
		_die()

func _die():
	current_state = State.DEAD
	print("Boss 已击败")
	var gm = get_node_or_null("/root/GameManager")
	if gm and gm.has_method("unregister_boss"):
		gm.unregister_boss()
		gm.show_result_ui(GameManager.GameResult.Fake_VICTORY)
	# 播放动画，掉落物品等
	queue_free()
	
func get_max_health() -> int:
	return BOSS_MAX_HP_BASE
	
func set_visible_in_debate(visible: bool):
	# 如果是 2D
		self.visible = visible
