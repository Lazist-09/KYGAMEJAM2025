# NodeBullet.gd
extends CharacterBody2D

# 预加载真正的节点场景
const NODE_SCENE = preload("res://scenes/TransmitterNode.tscn")

var gravity = 0 #ProjectSettings.get_setting("physics/2d/default_gravity")


func _ready():
	# 子弹不需要与玩家碰撞，请设置 Collision Layer/Mask
	# Layer: Projectile
	# Mask: World
	pass

func _physics_process(delta):
	# 1. 应用重力
	velocity.y += gravity * delta
	if velocity.length() > 0:
		rotation = velocity.angle()
	
	# 2. 移动并检测碰撞
	# move_and_collide 返回碰撞信息，如果没有碰撞则返回 null
	var collision = move_and_collide(velocity * delta)
	
	if collision:
		_on_impact(collision)

func _on_impact(collision: KinematicCollision2D):
	var collider = collision.get_collider()
	
	# 检查是否撞到了世界/墙壁 (根据您的层级设置调整)
	if collider.is_in_group("World") or collider is TileMap or collider is StaticBody2D:
		_spawn_node(collision.get_position(), collision.get_normal())
		
	# 无论是否生成节点，子弹撞击后都销毁 (或者您可以做反弹逻辑)
	queue_free()

func _spawn_node(pos: Vector2, normal: Vector2):
	var node = NODE_SCENE.instantiate()
	node.global_position = pos + normal * 2.0 
	node.rotation = normal.angle() + deg_to_rad(90)

	var gm = get_node_or_null("/root/GameManager")
	print(is_instance_valid(gm.current_node_container))
	if gm and is_instance_valid(gm.current_node_container):
		gm.current_node_container.add_child(node)
	else:
		push_error("No valid node container! Fallback to root.")
		
	
	
	# 此时 Node 的 _ready() 会运行，开始它的解谜逻辑
