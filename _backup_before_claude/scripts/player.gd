extends CharacterBody2D

const SPEED = 130.0
const JUMP_VELOCITY = -300.0
const RECOIL_FRICTION = 800.0

@export var max_health: int = 100
var health: int = max_health

@export var ground_recoil_multiplier: float = 0.4
@export var air_recoil_multiplier: float = 1.0
@export var max_recoil_velocity: float = 400.0
@export var apex_velocity_threshold: float = 250.0  # how wide the "sweet spot" window is
@export var min_apex_factor: float = 0.15            # recoil strength right after jumping/falling fast
@export var fly_speed: float = 400.0          # FLY

var recoil_velocity: Vector2 = Vector2.ZERO

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var collision_shape: CollisionShape2D = $CollisionShape2D


signal health_changed(current_health, max_health)
signal died


func _physics_process(delta: float) -> void:

	if DevMode.flying_mode:
		handle_flying_movement(delta)
	else:
		handle_normal_movement(delta)


func handle_flying_movement(_delta: float) -> void:
	# Disable collisions so player clips through walls/floors
	if is_instance_valid(collision_shape):
		collision_shape.set_deferred("disabled", true)
	
	# Read 8-directional input
	var input_direction = Input.get_vector("right _move", "left_move", "jump_move", "down_move")
	
	# Move freely ignoring gravity
	velocity = input_direction * fly_speed
	move_and_slide()


func handle_normal_movement(delta: float) -> void:
	# Re-enable collisions when not flying
	if is_instance_valid(collision_shape):
		collision_shape.set_deferred("disabled", false)
	
	if not is_on_floor():
		velocity += get_gravity() * delta

	if Input.is_action_just_pressed("jump_move") and is_on_floor():
		velocity.y = JUMP_VELOCITY

	var direction := Input.get_axis("right _move", "left_move")

	if is_on_floor():
		if direction == 0:
			animated_sprite.play("idle")
		else:
			animated_sprite.play("run")
	else:
		animated_sprite.play("jump")

	if direction:
		velocity.x = direction * SPEED
	else:
		velocity.x = move_toward(velocity.x, 0, SPEED)

	velocity += recoil_velocity
	recoil_velocity = recoil_velocity.move_toward(Vector2.ZERO, RECOIL_FRICTION * delta)

	move_and_slide()


func _process(_delta):
	if get_global_mouse_position().x < global_position.x:
		animated_sprite.flip_h = true
	else:
		animated_sprite.flip_h = false


func apply_recoil(force: Vector2) -> void:
	var multiplier: float

	if is_on_floor():
		multiplier = ground_recoil_multiplier
	else:
		# strongest near the apex (velocity.y close to 0), weaker the faster you're moving up or down
		var apex_factor = 1.0 - clamp(abs(velocity.y) / apex_velocity_threshold, 0.0, 1.0)
		multiplier = lerp(min_apex_factor, air_recoil_multiplier, apex_factor)

# Only apply physics recoil if the player is NOT flying
	if not DevMode.flying_mode:
		recoil_velocity += force * multiplier
		recoil_velocity = recoil_velocity.limit_length(max_recoil_velocity)


func take_damage(amount: int) -> void:
	if DevMode.god_mode:
		print(amount," demage bocked by god mode")
		return
	health -= amount
	health = max(health, 0)
	health_changed.emit(health, max_health)
	if health <= 0:
		die()


func heal(amount: int) -> void:
	health = min(health + amount, max_health)
	health_changed.emit(health, max_health)

@onready var timer: Timer = $Timer
@onready var death_sound: AudioStreamPlayer2D = $DeathSound

func die() -> void:
	print("You Died!")
	death_sound.play()
	Engine.time_scale = 0.5
	$CollisionShape2D.queue_free()
	timer.start()
	

func _on_timer_timeout() -> void:
	Engine.time_scale = 1.0
	get_tree().reload_current_scene()
	died.emit()
