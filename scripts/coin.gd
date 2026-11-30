extends Area2D
## A coin is money. Picking it up adds it to the coins you carry this level
## (RunState.pending_coins). They're only banked in the Wallet when you finish the level.
## Enemies drop coins with Coin.drop_burst(), and dropped coins fly out, fall and land.
## With the Coin Magnet (shop item) nearby coins fly to the player.

const Sfx = preload("res://scripts/sfx.gd")
const RunState = preload("res://scripts/run_state.gd")
const COIN_SCENE := "res://scenes/coin.tscn"
const GRAVITY := 600.0

@export var value: int = 1
@export var spin_speed: float = 1.2   # 1.0 = the original 10 frames per second
@export var bob_height: float = 2.0   # how far the coin floats up and down (pixels)
@export var bob_speed: float = 3.0
@export var dropped_lifetime: float = 15.0  # dropped coins vanish after this long (they blink first)

@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D

var _collected: bool = false
var _time: float = 0.0
var _base_y: float = 0.0

# Only used by coins dropped from enemies
var _velocity: Vector2 = Vector2.ZERO
var _flying: bool = false
var _pickup_delay: float = 0.0
var _life: float = -1.0  # below 0 = never disappears
static var _combo: int = 0
static var _last_pickup_ms: int = -1000
var _magnet_speed: float = 0.0  # above 0 = being pulled to the player


## Spawns `count` coins that burst out from `at`. Safe to call from anywhere (even mid-physics).
static func drop_burst(parent: Node, at: Vector2, count: int) -> void:
	var scene: PackedScene = load(COIN_SCENE)
	for i in count:
		var coin = scene.instantiate()
		coin.position = at
		coin.launch(Vector2(randf_range(-90.0, 90.0), randf_range(-230.0, -150.0)))
		parent.add_child.call_deferred(coin)


func launch(velocity: Vector2) -> void:
	_velocity = velocity
	_flying = true
	_pickup_delay = 0.3  # a moment to see them pop out before they can be grabbed
	_life = dropped_lifetime


func _ready() -> void:
	# Start every coin at a random point in its spin and float,
	# so they don't all turn and bob in perfect sync
	var frame_count := sprite.sprite_frames.get_frame_count("default")
	sprite.set_frame_and_progress(randi() % frame_count, 0.0)
	sprite.speed_scale = spin_speed * randf_range(0.9, 1.1)
	_base_y = sprite.position.y
	_time = randf() * TAU


func _process(delta: float) -> void:
	# Gentle floating (only the picture moves, the pickup area stays put)
	if not _flying:
		_time += delta * bob_speed
		sprite.position.y = _base_y + sin(_time) * bob_height


func _physics_process(delta: float) -> void:
	if _collected:
		return

	if _pickup_delay > 0.0:
		_pickup_delay -= delta
	else:
		# Also catches the player already standing on the coin when it lands
		for body in get_overlapping_bodies():
			_try_collect(body)

	if _life >= 0.0:
		_life -= delta
		if _life < 3.0:
			sprite.visible = int(_life * 10.0) % 2 == 0  # blink before vanishing
		if _life <= 0.0:
			queue_free()
			return

	if _pull_to_player(delta):
		return
	if _flying:
		_fly(delta)


## Coin Magnet: returns true while the coin is flying to the player
func _pull_to_player(delta: float) -> bool:
	var magnet := RunState.get_bonus("magnet")
	if magnet <= 0.0 or _pickup_delay > 0.0:
		return false
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return false
	var target := player.global_position + Vector2(0, -10)
	var radius := 36.0 + 24.0 * magnet
	if _magnet_speed <= 0.0 and global_position.distance_to(target) > radius:
		return false
	_flying = false
	_magnet_speed = minf(_magnet_speed + 500.0 * delta, 320.0)
	global_position = global_position.move_toward(target, (40.0 + _magnet_speed) * delta)
	return true


func _fly(delta: float) -> void:
	_velocity.y += GRAVITY * delta
	var motion := _velocity * delta
	# Check the map (layer 1) along the path so the coin lands instead of falling through
	var query := PhysicsRayQueryParameters2D.create(
		global_position, global_position + motion + Vector2(0, 6), 1)
	var hit := get_world_2d().direct_space_state.intersect_ray(query)

	if hit.is_empty():
		global_position += motion
	elif hit.normal.y < -0.5 and _velocity.y > 0.0:
		global_position = hit.position - Vector2(0, 6)  # landed on the floor
		_flying = false
		_base_y = sprite.position.y
	elif absf(hit.normal.x) > 0.5:
		_velocity.x = -_velocity.x * 0.5  # bounce off walls
	else:
		_velocity.y = 0.0  # bumped a ceiling

	if global_position.y > 200.0:
		queue_free()  # fell into a pit


func _on_body_entered(body: Node2D) -> void:
	if _pickup_delay <= 0.0:
		_try_collect(body)


func _try_collect(body: Node2D) -> void:
	if _collected or not body.is_in_group("player"):
		return
	_collected = true
	_flying = false
	sprite.visible = true
	# Golden Touch power: every coin counts double
	RunState.add_pending_coins(value * (2 if RunState.has_power("golden_touch") else 1))
	# Coins picked up quickly one after another go up in pitch
	var now := Time.get_ticks_msec()
	_combo = _combo + 1 if now - _last_pickup_ms < 400 else 0
	_last_pickup_ms = now
	var pickup_sound := get_node_or_null("PickUpSound") as AudioStreamPlayer2D
	if pickup_sound:
		pickup_sound.stream = load(Sfx.FOLDER + "coin.wav")
		pickup_sound.pitch_scale = 1.0 + 0.06 * mini(_combo, 10)
	animation_player.play("pickup")
	# Tell the HUD (and anything else in the "coin_listeners" group)
	get_tree().call_group("coin_listeners", "on_coin_collected", value)
