extends CharacterBody2D
## Purple slime that hunts the player.
## PATROL: walks back and forth, turning at walls and ledges.
## CHASE:  follows the player, jumps up onto platforms, over walls and across gaps.
## WINDUP: stops and shakes for a moment (the player's warning to dodge).
## LUNGE:  leaps at the player and does extra damage on contact.

signal died

const Sfx = preload("res://scripts/sfx.gd")
const RunState = preload("res://scripts/run_state.gd")
const Coin = preload("res://scripts/coin.gd")

enum State { PATROL, CHASE, WINDUP, LUNGE }

const FEET_OFFSET := 12.0  # distance from this node's origin down to the bottom of its collision box

@export var max_health: int = 40
@export var contact_damage: int = 10
@export var lunge_damage: int = 20
@export var coin_drop_min: int = 3
@export var coin_drop_max: int = 5

@export_group("Movement")
@export var patrol_speed: float = 40.0
@export var chase_speed: float = 85.0
@export var max_jump_height: float = 72.0  # in pixels (one tile = 16)
@export var jump_cooldown: float = 0.5

@export_group("Senses")
@export var detect_range: float = 160.0
@export var lose_interest_time: float = 3.0  # keeps chasing this long after losing sight of you

@export_group("Attack")
@export var attack_range: float = 40.0
@export var windup_time: float = 0.35
@export var lunge_velocity: Vector2 = Vector2(220.0, -140.0)
@export var attack_cooldown: float = 1.2

var health: int
var state: State = State.PATROL
var direction: int = 1  # 1 = right, -1 = left

var _player: Node2D
var _state_time: float = 0.0
var _attack_timer: float = 0.0
var _jump_timer: float = 0.0
var _lose_timer: float = 0.0

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var wall_check: RayCast2D = $WallCheck
@onready var ledge_check: RayCast2D = $LedgeCheck
@onready var hurtbox: Area2D = $Hurtbox
@onready var health_bar: ProgressBar = $HealthBar


func _ready() -> void:
	add_to_group("enemies")  # bullets with Smart/Explosive powers look for this group
	health = max_health
	health_bar.max_value = max_health
	health_bar.value = health
	health_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sprite.play("default")
	_player = get_tree().get_first_node_in_group("player") as Node2D
	_set_direction(direction)


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta

	_state_time += delta
	_attack_timer = maxf(_attack_timer - delta, 0.0)
	_jump_timer = maxf(_jump_timer - delta, 0.0)

	_update_awareness(delta)

	match state:
		State.PATROL:
			_patrol()
		State.CHASE:
			_chase()
		State.WINDUP:
			_windup()
		State.LUNGE:
			_lunge()

	move_and_slide()
	_deal_contact_damage()


# ---------------- States ----------------

func _patrol() -> void:
	if is_on_floor() and (wall_check.is_colliding() or not ledge_check.is_colliding()):
		_set_direction(-direction)
	velocity.x = direction * patrol_speed


func _chase() -> void:
	var to_player := _player.global_position - global_position
	var dy := _player.global_position.y - (global_position.y + FEET_OFFSET)  # negative = player is higher

	if absf(to_player.x) > 4.0:
		_set_direction(1 if to_player.x > 0.0 else -1)

	# Close enough on the same level -> attack
	if is_on_floor() and _attack_timer <= 0.0 and absf(to_player.x) < attack_range and absf(dy) < 16.0:
		_change_state(State.WINDUP)
		return

	velocity.x = direction * chase_speed if absf(to_player.x) > 4.0 else 0.0

	if not is_on_floor() or _jump_timer > 0.0:
		return

	if dy < -20.0 and absf(to_player.x) < 64.0:
		_jump(-dy + 10.0)            # player is above: jump up (platforms are one-way)
	elif wall_check.is_colliding():
		_jump(max_jump_height)       # wall in the way: jump over it
	elif not ledge_check.is_colliding() and dy < 8.0:
		_jump(28.0)                  # gap ahead and player isn't below: hop across


func _windup() -> void:
	velocity.x = 0.0
	sprite.speed_scale = 3.0
	sprite.offset.x = randf_range(-1.0, 1.0)  # little shake as a warning
	if _state_time >= windup_time:
		sprite.speed_scale = 1.0
		sprite.offset.x = 0.0
		velocity = Vector2(lunge_velocity.x * direction, lunge_velocity.y)
		_attack_timer = attack_cooldown
		_change_state(State.LUNGE)


func _lunge() -> void:
	# Keep the lunge's speed until we land again
	if is_on_floor() and _state_time > 0.1:
		_change_state(State.CHASE)


# ---------------- Helpers ----------------

func _update_awareness(delta: float) -> void:
	var player_alive : bool = is_instance_valid(_player) and not ("is_dead" in _player and _player.is_dead)
	if not player_alive:
		if state != State.PATROL:
			_change_state(State.PATROL)
		return

	if _can_see_player():
		_lose_timer = lose_interest_time
		if state == State.PATROL:
			_change_state(State.CHASE)
	elif state == State.CHASE:
		_lose_timer -= delta
		if _lose_timer <= 0.0:
			_change_state(State.PATROL)


func _can_see_player() -> bool:
	if global_position.distance_to(_player.global_position) > detect_range:
		return false
	# Ray against the map (layer 1) only: walls block vision
	var query := PhysicsRayQueryParameters2D.create(
		global_position + Vector2(0, 4), _player.global_position + Vector2(0, -6), 1)
	query.exclude = [get_rid()]
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()


func _jump(height: float) -> void:
	height = clampf(height, 8.0, max_jump_height)
	velocity.y = -sqrt(2.0 * get_gravity().y * height)
	_jump_timer = jump_cooldown


func _set_direction(dir: int) -> void:
	direction = dir
	sprite.flip_h = dir < 0
	wall_check.target_position.x = absf(wall_check.target_position.x) * dir
	ledge_check.position.x = absf(ledge_check.position.x) * dir
	ledge_check.force_raycast_update()


func _change_state(new_state: State) -> void:
	state = new_state
	_state_time = 0.0
	if new_state != State.WINDUP:
		sprite.speed_scale = 1.0
		sprite.offset.x = 0.0


func _deal_contact_damage() -> void:
	var damage := lunge_damage if state == State.LUNGE else contact_damage
	for body in hurtbox.get_overlapping_bodies():
		if body.has_method("take_damage"):
			body.take_damage(damage)  # the player's i-frames stop this from hitting every frame


func take_damage(amount: int) -> void:
	if health <= 0:
		return
	health = max(health - amount, 0)
	health_bar.value = health

	sprite.modulate = Color(1, 0.35, 0.35)
	create_tween().tween_property(sprite, "modulate", Color.WHITE, 0.12)

	# Getting shot makes it come for you even if it didn't see you
	_lose_timer = lose_interest_time
	if state == State.PATROL:
		_change_state(State.CHASE)

	if health <= 0:
		die()
	else:
		Sfx.play(self, "enemy_hit")


func die() -> void:
	if is_queued_for_deletion():
		return
	died.emit()
	Sfx.play(self, "enemy_die")
	get_tree().call_group("player", "on_enemy_killed")  # powers like Vampire Fangs
	# Greedy Pouch (shop item) adds coins to every drop
	var greed := int(RunState.get_bonus("greed"))
	Coin.drop_burst(get_parent(), global_position, randi_range(coin_drop_min, coin_drop_max) + greed)
	queue_free()
