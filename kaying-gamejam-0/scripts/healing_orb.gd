# HealingOrb.gd
extends Area2D

@export var heal_amount: int = 2      # 回血量
@export var mana_amount: int = 1      # 回蓝量
@export var speed: float = 120.0
@export var lifetime: float = 5.0     # 自动销毁时间

var target: Node2D = null

func _ready():
	# 启用碰撞监控
	monitoring = true
	body_entered.connect(_on_body_entered)
	
	# 自动销毁计时器
	if lifetime > 0:
		var timer = Timer.new()
		timer.wait_time = lifetime
		timer.one_shot = true
		timer.timeout.connect(queue_free)
		add_child(timer)
		timer.start()

func set_target(player: Node2D):
	target = player

func _process(delta):
	if is_instance_valid(target):
		var dir = (target.global_position - global_position).normalized()
		global_position += dir * speed * delta
	else:
		queue_free()

func _on_body_entered(body):
	if body.is_in_group("player"):
		# 回血 + 回蓝
		if body.has_method("heal"):
			body.heal(heal_amount)
		if body.has_method("restore_mana"):
			body.restore_mana(mana_amount)
		queue_free()
