# Attach to ParallaxBackground or Mainmenu
extends Node2D  # or Control if attached to Mainmenu

@export var follow_strength: float = 300.0  # 跟随强度（越大越灵敏）
@export var smooth_speed: float = 8.0       # 平滑速度（越高越跟手）
@onready var BackGroundLayer = $BackGround

var target_offset: Vector2 = Vector2.ZERO
var current_offset: Vector2 = Vector2.ZERO

func _ready():
	# 确保背景图足够大，或启用 repeat
	for layer in get_children():
		if layer is ParallaxLayer:
			for sprite in layer.get_children():
				if sprite is Sprite2D:
					sprite.texture.repeat = true  # 如果图小，开启平铺

func _process(delta):
	# 获取鼠标在屏幕中的归一化位置 (-1 到 1)
	var mouse_pos = get_viewport().get_mouse_position()
	var screen_size = get_viewport_rect().size
	var center = screen_size / 2.0
	var offset_ratio = (mouse_pos - center) / center  # (-1, -1) ~ (1, 1)

	# 计算目标偏移（反向 + 强度）
	target_offset = -offset_ratio * follow_strength

	# 平滑插值（避免突兀跳动）
	current_offset = current_offset.lerp(target_offset, smooth_speed * delta)

	# 应用到 ParallaxBackground
	self.offset = current_offset
