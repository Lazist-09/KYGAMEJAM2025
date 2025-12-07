extends CharacterBody2D


const GRAVITY = 980.0
const EXPLOSION_SCENE = preload("res://scenes/fire_zone.tscn")
const IMPACT_DAMAGE = 20 # 💥 冲击主伤害 (可调)
const EXPLOSION_RADIUS = 50.0 # 爆炸检测半径

func launch(init_velocity: Vector2):
	velocity = init_velocity

func _physics_process(delta):
	# 重力/旋转逻辑
	velocity.y += GRAVITY * delta
	rotation = velocity.angle()
	
	# 移动并检测碰撞
	var collision = move_and_collide(velocity * delta)
	if collision:
		var collider = collision.get_collider()
		
		# [新增逻辑] 忽略与Boss/敌人的碰撞
		# 最好在 Godot 的 Layer/Mask 中设置，但代码中可用于临时解决
		if collider is Enemy or collider.is_in_group("Enemy"):
			# 临时排除碰撞体，继续飞行
			add_collision_exception_with(collider)
			return 
			
		_explode()

func _explode():
	# 1. [关键修改]：进行瞬间高伤害判定
	_deal_impact_damage()
	
	# 2. 生成小范围燃烧地面（DOT次要伤害）
	var fire = EXPLOSION_SCENE.instantiate()
	get_tree().root.add_child(fire)
	fire.global_position = global_position
	fire.scale = Vector2(1.5, 1.5) # 火箭矢生成小范围火区（半径50px）
	
	# 销毁箭矢
	queue_free()

func _deal_impact_damage():
	# 使用 PhysicsServer2D 进行范围查询 (最高效)
	var space = get_world_2d().direct_space_state
	var query = PhysicsPointQueryParameters2D.new()
	query.position = global_position
	query.collide_with_bodies = true
	
	var result = space.get_rest_info(query)
	
	# 这里的查询方法可能不够用，更稳定的方法是创建一个瞬时的 Area2D
	
	# **[更简单稳定的方法]：创建一个临时的 Area2D 节点**
	var damage_area = Area2D.new()
	var damage_shape = CollisionShape2D.new()
	damage_shape.shape = CircleShape2D.new()
	damage_shape.shape.radius = EXPLOSION_RADIUS
	damage_area.add_child(damage_shape)
	get_tree().root.add_child(damage_area)
	damage_area.global_position = global_position
	
	# 瞬间检查所有重叠的物体
	await get_tree().process_frame
	
	for body in damage_area.get_overlapping_bodies():
		if body.name == "Player" and body.has_method("take_damage"):
			# 对玩家造成主要伤害（无击退，因为火区会处理DOT）
			body.take_damage(IMPACT_DAMAGE, Vector2.ZERO) 
			
	damage_area.queue_free() # 立即移除临时的伤害区域
