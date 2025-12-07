# BaseStation.gd (用于生存挑战房间的基站)
extends Area2D
class_name BaseStation

# --- 节点引用/常量 ---
const REWARD_SCENE = preload("res://scenes/enemy.tscn") 

@export var survival_time: float = 10.0 # 生存挑战持续时间 (秒)
@export var reward_drop_offset: Vector2 = Vector2(50, 0) # 奖励掉落相对于基站的位置

var is_challenge_active = false
var is_challenge_complete = false
var spawner: EnemySpawner = null # 由房间脚本注入
var interaction_active = true 
@onready var challenge_timer = Timer.new()
@onready var INTERACT_PROMPT = $InteractionPrompt 
@onready var A = $A
@onready var B = $B
var game_manager = null 
var evidence_id = "friendship_flower"

#  【新增】记录挑战完成后的交互次数
var post_challenge_interact_count = 0


func _ready():
	add_child(challenge_timer)
	challenge_timer.timeout.connect(_on_challenge_timer_timeout)
	add_to_group("Interactable") 
	game_manager = get_node_or_null("/root/GameManager")
	show_interaction_prompt(false) 


# --- 互动接口 (供 Player 调用) ---

func is_ready_for_interaction() -> bool:
	# 挑战中不可交互；其他情况均可（包括挑战完成后）
	return not is_challenge_active


func show_interaction_prompt(show: bool):
	if not is_instance_valid(INTERACT_PROMPT):
		return

	if is_challenge_active:
		INTERACT_PROMPT.visible = false
		interaction_active = false
	elif is_challenge_complete:
		# 挑战完成后始终显示提示（无论交互过几次）
		INTERACT_PROMPT.visible = show
		interaction_active = true
	else:
		# 挑战未开始
		interaction_active = true
		INTERACT_PROMPT.visible = show


func interact(player: CharacterBody2D):
	if is_challenge_active:
		return
		
	if not is_challenge_complete:
		# 第一次交互：开始挑战
		start_challenge()
		return

	# 挑战已完成，处理后续交互
	post_challenge_interact_count += 1

	if post_challenge_interact_count == 1:
		# 第一次：回满血蓝 + 掉落证物
		game_manager.show_notification("这是最后的补给了")
		game_manager.show_notification("打开心房后，如果一定时间内没有带走宿主的话，宿主会被怪物同化，要小心！")
		
		# 回满血和蓝（使用 player 的公开方法）
		if player.has_method("heal"):
			player.heal(player.max_health)
		if player.has_method("restore_mana"):
			player.restore_mana(player.max_mp)
		
		# 掉落证物
		_drop_reward()
		
		# 提示保持可见（玩家需再次交互离开）
		show_interaction_prompt(true)

	elif post_challenge_interact_count >= 2:
		# 第二次及以后：离开房间
		print("挑战成功，离开房间！")
		show_interaction_prompt(false)
		if is_instance_valid(game_manager):
			game_manager.go_to_next_room()
		# 可选：彻底禁用交互
		interaction_active = false


# --- 挑战逻辑 ---

func start_challenge():
	A.play()
	B.play()
	if is_challenge_active: return
	
	is_challenge_active = true
	game_manager.show_notification("基站启动！基站的光吸引来了他们，坚持一段时间！")
	
	
	# 1. 启动计时器
	challenge_timer.start(survival_time)
	
	# 2. 启动刷怪
	if is_instance_valid(spawner):
		spawner.spawn_interval = 2.0
		spawner.enemies_per_spawn = 5
		spawner.enemies_to_spawn_total = -1 
		spawner.start_spawning()
		
	# 3. 隐藏互动提示
	show_interaction_prompt(false)


func end_challenge():
	is_challenge_active = false
	is_challenge_complete = true
	
	# 1. 停止刷怪
	if is_instance_valid(spawner):
		spawner.stop_spawning()
		
	# 2. 初始奖励已在挑战结束时掉落？不，我们改为在第一次交互时掉落
	# 所以这里不再调用 _drop_reward()
	
	game_manager.show_notification("基站已经充能完成，有意想不到的收获")
	
	# 3. 显示“领取奖励”提示
	show_interaction_prompt(true)


func _on_challenge_timer_timeout():
	end_challenge()


func _drop_reward():
	game_manager.add_evidence_item(evidence_id)


func on_enemy_died():
	pass
