# Enemy_Spawner.gd
extends Node2D
class_name EnemySpawner

const ENEMY_SCENE = preload("res://scenes/enemy.tscn")
const ENEMY_HALF_HEIGHT = 16.0  # 根据实际敌人调整

# --- 生成配置 ---
@export_group("Spawn Configuration")
@export var spawn_interval: float = 10.0
@export var enemies_per_spawn: int = 5
@export var enemies_to_spawn_total: int = -1

@export_group("Safe Spawning")
@export var spawn_bounds: Area2D = null
@export var spawn_bounds_shape: CollisionShape2D = null
@export var collision_layer_for_ground: int = 1
@export var minimum_player_distance: float = 192.0  # 64*3

const MAX_SPAWN_ATTEMPTS = 40
const GROUND_CHECK_LENGTH = 64.0  # 修正：足够检测地面

var enemies_spawned_count = 0
var enemies_remaining = 0
var is_active = false
@onready var timer = Timer.new()
var game_manager = null

# 🔥 移除烘焙数组，改为运行时检测
# var baked_safe_spawn_points: Array[Vector2] = []

func _ready():
	add_child(timer)
	timer.timeout.connect(_on_timer_timeout)
	game_manager = get_node_or_null("/root/GameManager")
	# 不再进行烘焙，直接准备运行

func start_spawning(total_enemies: int = enemies_to_spawn_total):
	if is_active: return
	is_active = true
	
	enemies_to_spawn_total = total_enemies
	enemies_spawned_count = 0
	enemies_remaining = 0

	timer.start(spawn_interval)
	if enemies_to_spawn_total == -1:
		print("敌人生成器已启动。模式: 持续生成。")
	else:
		print("敌人生成器已启动。模式: 波次生成。目标: ", enemies_to_spawn_total)

func stop_spawning():
	if not is_active: return
	is_active = false
	timer.stop()

func _on_timer_timeout():
	if not is_active: return

	if enemies_to_spawn_total != -1 and enemies_spawned_count >= enemies_to_spawn_total:
		stop_spawning()
		return

	var num_to_spawn = enemies_per_spawn
	if enemies_to_spawn_total > 0:
		var remaining = enemies_to_spawn_total - enemies_spawned_count
		num_to_spawn = min(enemies_per_spawn, remaining)

	if num_to_spawn > 0:
		for i in range(num_to_spawn):
			spawn_random_enemy(true)
	
	timer.start(spawn_interval)

# 🔥 优化版运行时生成函数
func spawn_random_enemy(count_to_total: bool):
	if not is_instance_valid(spawn_bounds_shape) or not is_instance_valid(spawn_bounds_shape.shape):
		printerr("错误: SpawnBounds 未设置！")
		return

	var attempts = 0
	var space = get_world_2d().direct_space_state
	
	while attempts < MAX_SPAWN_ATTEMPTS:
		attempts += 1
		
		# 生成随机点（在烘焙区域内）
		var rect_shape = spawn_bounds_shape.shape as RectangleShape2D
		var extents = rect_shape.extents
		var origin_global_pos = spawn_bounds_shape.global_position

		var random_x = randf_range(-extents.x, extents.x)
		var random_y = randf_range(-extents.y, extents.y)
		var random_pos = origin_global_pos + Vector2(random_x, random_y)

		# 🔥 关键：运行时检测地面
		var spawn_pos = _find_valid_spawn_position(random_pos, space)
		
		if spawn_pos != Vector2.INF:
			# 检查与玩家距离
			if _is_too_close_to_player(spawn_pos):
				continue  # 距离太近，尝试下一个
			
			# 生成敌人
			spawn_enemy_at_global(spawn_pos)
			enemies_remaining += 1
			if count_to_total and enemies_to_spawn_total != 0:
				enemies_spawned_count += 1
			return  # 成功生成，退出
	
	print("警告: 无法找到安全生成点，尝试次数: ", MAX_SPAWN_ATTEMPTS)

# 🔥 运行时检测地面位置
func _find_valid_spawn_position(start_pos: Vector2, space) -> Vector2:
	# 向下射线检测地面
	var ray_start = start_pos
	var ray_end = start_pos + Vector2(0, GROUND_CHECK_LENGTH)
	
	var query = PhysicsRayQueryParameters2D.create(
		ray_start,
		ray_end,
		1 << (collision_layer_for_ground - 1)  # 正确的掩码
	)
	var result = space.intersect_ray(query)
	
	if result.is_empty():
		return Vector2.INF  # 没有地面
	
	var ground_y = result.position.y
	return Vector2(start_pos.x, ground_y - ENEMY_HALF_HEIGHT)

# 🔥 检查是否离玩家太近
func _is_too_close_to_player(pos: Vector2) -> bool:
	if not is_instance_valid(game_manager):
		return false  # 如果没有GameManager，不检查距离
	
	var player = game_manager.get_player_node()
	if not is_instance_valid(player):
		return false  # 如果没有玩家，不检查距离
	
	return player.global_position.distance_to(pos) < minimum_player_distance

func spawn_enemy_at_global(global_position: Vector2):
	var enemy = ENEMY_SCENE.instantiate()
	get_parent().add_child(enemy)
	enemy.global_position = global_position
	
	if enemy.has_signal("enemy_died"):
		enemy.enemy_died.connect(_on_enemy_died)
	
	#print("生成敌人于: ", global_position)

func _on_enemy_died():
	enemies_remaining -= 1
	if enemies_to_spawn_total != -1 and enemies_remaining <= 0 and not is_active:
		#print("所有敌人已消灭")
		pass
