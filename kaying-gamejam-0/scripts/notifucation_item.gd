# res://scenes/NotificationItem.gd
extends Panel

signal finished(notif)  # 可选：用于外部监听
@onready var sound = $sound

func _ready():
	var anim_player = $AnimationPlayer
	

func set_message(text: String):
	$MessageLabel.text = text




func _on_animation_player_animation_finished(anim_name: StringName) -> void:
	print("【DEBUG】Animation finished, name = '", anim_name, "'")
	if anim_name == "SlideInAndOut":
		emit_signal("finished",self)
		
		# 👇 临时测试：直接调用 GameManager
		#var gm = get_node("/root/GameManager")
		#if gm and gm.has_method("_on_notification_finished"):
			#print("【TEST】直接调用 GM 回调")
			#gm.call_deferred("_on_notification_finished", self)
		
		queue_free()
