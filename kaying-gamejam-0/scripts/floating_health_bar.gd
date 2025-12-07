extends Node2D
class_name HealthBar

@export var target: Node  # 指向拥有 health 属性的对象
@export var max_health = 100

@onready var health_bar = $ProgressBar
var show_timer: Timer


func _ready():
	visible = false
	if target and target.has_method("get_max_health"):
		max_health = target.get_max_health()
	health_bar.max_value = max_health
	
	show_timer = Timer.new()
	show_timer.one_shot = true
	show_timer.timeout.connect(_on_hide_timer_timeout)
	add_child(show_timer)

func _process(delta):
	if not is_instance_valid(target):
		queue_free()
		return
	$ProgressBar.value = target.health
	position = Vector2(0, 64)  # 在目标方

# 新增：显示血条 n 秒后自动隐藏
func show_for_duration(duration: float):
	visible = true
	
	if show_timer.is_stopped():
		show_timer.start(duration)

func _on_hide_timer_timeout():
	visible = false
