extends Area2D
class_name FireZone

const DOT_DAMAGE = 1 # 🔥 持续伤害量 (微弱/次要伤害)
const DAMAGE_INTERVAL = 0.5
const BASE_DURATION = 3.0

var damage_timer = 0.0
# [关键修改]: life_timer 由 Boss 传入，默认 3.0
var life_timer = BASE_DURATION 
var player_in_zone = false

func _ready():
	add_to_group("FireHazard")
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _process(delta):
	# 生命周期
	life_timer -= delta
	if life_timer <= 0:
		extinguish()
		return

	# 持续伤害 (DOT)
	if player_in_zone:
		damage_timer -= delta
		if damage_timer <= 0:
			_deal_dot_damage()
			damage_timer = DAMAGE_INTERVAL

func extinguish():
	queue_free()

func _deal_dot_damage():
	# 检查是否在区域内
	for body in get_overlapping_bodies():
		if body.name == "Player" and body.has_method("take_damage"):
			# 造成次要的 DOT 伤害 (无击退)
			body.take_damage(DOT_DAMAGE, Vector2.ZERO) 

func _on_body_entered(body):
	if body.name == "Player":
		player_in_zone = true
		# 首次踩上，立刻造成一次微弱伤害
		if body.has_method("take_damage"):
			body.take_damage(DOT_DAMAGE, Vector2.ZERO) 

func _on_body_exited(body):
	if body.name == "Player":
		player_in_zone = false
