# Arrow.gd
extends Area2D

@export var damage: int = 5
@export var life_time: float = 4.0
const GRAVITY: float = 800.0  # 与 EliteArcher/Boss 一致

@onready var sprite = $Sprite2D

var velocity: Vector2 = Vector2.ZERO
var has_hit: bool = false


func _ready():
	set_physics_process(true)
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float):
	if has_hit:
		# 可选：命中后是否继续旋转？这里保持旋转
		pass

	# 应用重力
	velocity.y += GRAVITY * delta

	# 更新位置（Area2D 无 move_and_slide）
	position += velocity * delta

	# 更新朝向（仅当速度足够大，避免抖动）
	#if velocity.length() > 10.0:
	sprite.rotation = velocity.angle() + 90

	# 超时销毁
	life_time -= delta
	if life_time <= 0:
		queue_free()


func _on_body_entered(body):
	
	# 仅对玩家造成一次伤害（穿透）
	if body.is_in_group("player") and not has_hit:
		
		has_hit = true
		if body.has_method("take_damage"):
			# 击退方向：沿箭的速度方向
			var knockback = velocity.normalized() * 400
			body.take_damage(damage, knockback)
		# 注意：不 queue_free()！让箭继续飞


# --- 兼容 EliteArcher 的 launch 接口 ---
func launch(v: Vector2, dmg: int = 2):
	velocity = v
	damage = dmg
	has_hit = false
	life_time = 4.0
