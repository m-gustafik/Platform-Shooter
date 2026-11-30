extends CharacterBody2D

signal health_changed(current_health, max_health)
signal died
signal air_boosts_changed(boosts_left, max_boosts)
signal items_changed(extra_lives, shields)  # shop items, shown on the HUD

const Sfx = preload("res://scripts/sfx.gd")
const RunState = preload("res://scripts/run_state.gd")

const SPEED = 130.0
const JUMP_VELOCITY = -300.0
const PIT_Y := 30.0  # below this you fell into a pit (a Second Chance puts you back on solid ground)
const UiStyle = preload("res://scripts/ui_style.gd")
const Display = preload("res://scripts/display.gd")

@export var max_health: int = 100

@export_group("Recoil jump")
## Upward kick when you shoot downward (about one normal jump at 260)
@export var boost_strength: float = 260.0
## Sideways push from a shot
@export var horizontal_recoil: float = 170.0
## Full-strength boosts you get per air time (refilled when you land)
@export var max_air_boosts: int = 2
## How strong recoil is once your air boosts are used up
@export var empty_boost_multiplier: float = 0.25
## Extra strength for shooting right at the top of a jump (the "sweet spot")
@export var apex_bonus: float = 0.35
## How close to the top of the jump counts as the sweet spot (vertical speed)
@export var apex_velocity_threshold: float = 120.0
## Strongest upward speed boosts can stack to
@export var max_boost_speed: float = 420.0
@export var ground_recoil_multiplier: float = 0.35
@export var recoil_friction_ground: float = 1400.0
@export var recoil_friction_air: float = 450.0
@export var max_fall_speed: float = 420.0
@export var shot_shake: float = 1.5  # camera shake per shot, in pixels

@export_group("Jump feel")
@export var coyote_time: float = 0.1         # you can still jump this long after walking off a ledge
@export var jump_buffer_time: float = 0.12   # a jump pressed this long before landing still counts
@export var jump_cut_multiplier: float = 0.5 # releasing jump early makes a shorter jump

@export_group("Damage")
@export var invincibility_time: float = 0.8  # seconds of i-frames after getting hit

@export_group("Dev")
@export var fly_speed: float = 400.0

var health: int
var is_dead: bool = false
var jump_velocity: float = JUMP_VELOCITY  # stronger with the "jump" upgrade
var health_regen: float = 0.0             # HP per second from the "health_regen" upgrade
var _regen_progress: float = 0.0
var shield_charges: int = 0               # Bubble Shield from the shop: hits blocked this level
var _last_safe_position: Vector2          # last spot you stood on solid, still ground
var _bubble: Node2D
var _bubble_time: float = 0.0
var air_boosts_left: int
var recoil_velocity: Vector2 = Vector2.ZERO  # only x is used: sideways push that fades out

var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
var _invincible_timer: float = 0.0
var _was_flying: bool = false
var _shake: float = 0.0
var _can_cut_jump: bool = false  # only a normal jump can be cut short, never a recoil boost

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var timer: Timer = $Timer
@onready var death_sound: AudioStreamPlayer2D = $DeathSound
@onready var camera: Camera2D = get_node_or_null("Camera2D")


func _ready() -> void:
	# Upgrades bought in the shop between levels
	max_health += int(RunState.get_bonus("max_health"))
	# Powers picked after levels
	if RunState.has_power("glass_cannon"):
		max_health = maxi(10, roundi(max_health * 0.65))
	if RunState.has_power("sky_walker"):
		max_air_boosts += 2
	jump_velocity = JUMP_VELOCITY * (1.0 + RunState.get_bonus("jump") / 100.0)
	health_regen = RunState.get_bonus("health_regen")

	# Set here (not on the var line) so a max_health changed in the Inspector is respected
	health = max_health
	health_changed.emit(health, max_health)  # so the HUD shows the upgraded max health
	air_boosts_left = max_air_boosts

	# Shop items
	shield_charges = int(RunState.get_bonus("shield"))
	_last_safe_position = global_position
	_bubble = Node2D.new()
	_bubble.position = animated_sprite.position
	_bubble.draw.connect(_draw_bubble)
	add_child(_bubble)
	_emit_items.call_deferred()  # deferred so the HUD is ready to listen
	if camera:
		_fit_camera()
		get_tree().root.size_changed.connect(_fit_camera)


func _physics_process(delta: float) -> void:
	if is_dead:
		# Keep falling, but no more control
		velocity.x = move_toward(velocity.x, 0, SPEED * delta * 5)
		velocity += get_gravity() * delta
		move_and_slide()
		return

	_update_invincibility(delta)
	_update_health_regen(delta)

	if DevMode.flying_mode:
		handle_flying_movement()
	else:
		handle_normal_movement(delta)


func handle_flying_movement() -> void:
	# Only toggle the collision when the mode changes, not every frame
	if not _was_flying:
		_was_flying = true
		collision_shape.set_deferred("disabled", true)
		recoil_velocity = Vector2.ZERO

	var input_direction := Input.get_vector("move_left", "move_right", "jump", "move_down")
	velocity = input_direction * fly_speed
	move_and_slide()


func handle_normal_movement(delta: float) -> void:
	if _was_flying:
		_was_flying = false
		collision_shape.set_deferred("disabled", false)
		velocity = Vector2.ZERO

	# Gravity (with a max fall speed so long falls stay controllable)
	if not is_on_floor():
		velocity += get_gravity() * delta
		velocity.y = minf(velocity.y, max_fall_speed)
	elif air_boosts_left != max_air_boosts:
		_set_air_boosts(max_air_boosts)  # landing refills your boosts

	# Coyote time + jump buffer make jumping feel much more forgiving
	if is_on_floor():
		_coyote_timer = coyote_time
	else:
		_coyote_timer -= delta

	if Input.is_action_just_pressed("jump"):
		_jump_buffer_timer = jump_buffer_time
	else:
		_jump_buffer_timer -= delta

	if _jump_buffer_timer > 0.0 and _coyote_timer > 0.0:
		velocity.y = jump_velocity
		Sfx.play(self, "jump")
		_jump_buffer_timer = 0.0
		_coyote_timer = 0.0
		_can_cut_jump = true

	# Variable jump height: let go of jump early = smaller hop
	if Input.is_action_just_released("jump") and _can_cut_jump and velocity.y < 0.0:
		velocity.y *= jump_cut_multiplier
		_can_cut_jump = false

	var direction := Input.get_axis("move_left", "move_right")

	if is_on_floor():
		animated_sprite.play("idle" if direction == 0 else "run")
	else:
		animated_sprite.play("jump")

	# Your own movement + the sideways recoil push on top of it
	var friction := recoil_friction_ground if is_on_floor() else recoil_friction_air
	recoil_velocity.x = move_toward(recoil_velocity.x, 0.0, friction * delta)
	velocity.x = direction * SPEED + recoil_velocity.x

	move_and_slide()

	# Remember where we last stood safely (not on a moving platform)
	if is_on_floor() and get_platform_velocity().is_zero_approx():
		_last_safe_position = global_position

	# Hitting a wall cancels the sideways push
	if is_on_wall():
		recoil_velocity.x = 0.0

	# Slight blue tint when you're out of air boosts
	var out_of_boosts := not is_on_floor() and air_boosts_left == 0
	animated_sprite.modulate = Color(0.65, 0.75, 1.0) if out_of_boosts else Color.WHITE


func _process(delta: float) -> void:
	_update_shake(delta)
	if shield_charges > 0:
		_bubble_time += delta
		_bubble.modulate.a = 0.75 + 0.25 * signf(sin(_bubble_time * 6.0))  # hard blink, no smooth scaling
	if is_dead:
		return
	animated_sprite.flip_h = get_global_mouse_position().x < global_position.x


## Called by the gun on every shot. push_dir points AWAY from where you aimed.
func apply_recoil(push_dir: Vector2) -> void:
	_shake = shot_shake
	if DevMode.flying_mode or is_dead:
		return
	push_dir = push_dir.normalized()
	_can_cut_jump = false  # letting go of jump must not weaken a boost

	if is_on_floor():
		if push_dir.y < -0.5:
			# Shooting at the floor launches you: a recoil jump (doesn't use an air boost)
			velocity.y = push_dir.y * boost_strength
			recoil_velocity.x += push_dir.x * horizontal_recoil
			Sfx.play(self, "boost", -4.0)
		else:
			recoil_velocity.x += push_dir.x * horizontal_recoil * ground_recoil_multiplier
		return

	# In the air: full power while you have boosts, weak after that
	var strength := 1.0
	if air_boosts_left > 0:
		_set_air_boosts(air_boosts_left - 1)
		Sfx.play(self, "boost", -4.0)
	else:
		strength = empty_boost_multiplier

	# Sweet spot: shooting near the top of a jump is extra strong
	var apex := 1.0 - clampf(absf(velocity.y) / apex_velocity_threshold, 0.0, 1.0)
	strength *= 1.0 + apex_bonus * apex

	if push_dir.y < 0.0:
		# Upward kick. Falling speed is cancelled first, so a boost always feels responsive.
		velocity.y = minf(velocity.y, 0.0) + push_dir.y * boost_strength * strength
		velocity.y = maxf(velocity.y, -max_boost_speed)
	else:
		# Shooting upward slams you down
		velocity.y += push_dir.y * boost_strength * strength

	recoil_velocity.x += push_dir.x * horizontal_recoil * strength
	recoil_velocity.x = clampf(recoil_velocity.x, -max_boost_speed, max_boost_speed)


func _set_air_boosts(value: int) -> void:
	air_boosts_left = value
	air_boosts_changed.emit(air_boosts_left, max_air_boosts)


func _update_shake(delta: float) -> void:
	if camera == null:
		return
	_shake = move_toward(_shake, 0.0, 12.0 * delta)
	camera.offset = Vector2(randf_range(-_shake, _shake), randf_range(-_shake, _shake))


func take_damage(amount: int) -> void:
	if is_dead or _invincible_timer > 0.0:
		return
	if DevMode.god_mode:
		print(amount, " damage blocked by god mode")
		return
	if shield_charges > 0:
		shield_charges -= 1
		_invincible_timer = invincibility_time
		_shake = 3.0
		_bubble.queue_redraw()
		_emit_items()
		_popup("BLOCKED!", Color(0.5, 0.9, 1.0))
		Sfx.play(self, "shield")
		return

	RunState.took_damage = true
	health = max(health - amount, 0)
	health_changed.emit(health, max_health)

	if health <= 0:
		die()
	else:
		_invincible_timer = invincibility_time
		Sfx.play(self, "hurt")


func heal(amount: int) -> bool:
	# Returns true if the heal did something (so pickups aren't wasted at full health)
	if is_dead or health >= max_health:
		return false
	health = min(health + amount, max_health)
	health_changed.emit(health, max_health)
	return true


func die() -> void:
	if is_dead:
		return  # kill zone + damage in the same frame used to call this twice
	if RunState.get_bonus("extra_life") >= 1.0:
		RunState.add_bonus("extra_life", -1.0)
		_revive()
		return
	is_dead = true
	print("You Died!")
	health = 0
	health_changed.emit(health, max_health)
	died.emit()
	Sfx.play(self, "death")
	animated_sprite.modulate = Color(1, 0.4, 0.4)
	Engine.time_scale = 0.5
	collision_shape.set_deferred("disabled", true)
	timer.start()


## Every enemy calls this when it dies (for the Vampire Fangs and Adrenaline powers)
func on_enemy_killed() -> void:
	if is_dead:
		return
	if RunState.has_power("vampire") and heal(12):
		_popup("+12", Color(0.5, 1.0, 0.5))
	if RunState.has_power("adrenaline"):
		_set_air_boosts(max_air_boosts)
		var gun := get_node_or_null("GunPivot")
		if gun and gun.has_method("refill_ammo"):
			gun.refill_ammo(2)


## Second Chance: get back up instead of restarting the level
func _revive() -> void:
	Sfx.play(self, "revive")
	RunState.took_damage = true
	if global_position.y > PIT_Y:
		global_position = _last_safe_position + Vector2(0, -2)  # fell in a pit: back to solid ground
	velocity = Vector2.ZERO
	recoil_velocity = Vector2.ZERO
	health = maxi(1, max_health / 2)
	health_changed.emit(health, max_health)
	_invincible_timer = 2.0
	_shake = 4.0
	_set_air_boosts(max_air_boosts)
	_emit_items()
	_popup("SECOND CHANCE!", Color(1.0, 0.5, 0.55))


func _emit_items() -> void:
	items_changed.emit(int(RunState.get_bonus("extra_life")), shield_charges)


func _draw_bubble() -> void:
	if shield_charges <= 0:
		return
	# Pixel-art bubble: a 1-pixel ring in the tileset's light blue, with a white shine
	var radius := 11.0
	for x in range(-12, 13):
		for y in range(-12, 13):
			var d := Vector2(x, y).length()
			if absf(d - radius) < 0.5:
				_bubble.draw_rect(Rect2(x, y, 1, 1), Color("a0fcd8"))
			elif d < radius - 0.5:
				_bubble.draw_rect(Rect2(x, y, 1, 1), Color(0.63, 0.99, 0.85, 0.12))
	for p in [Vector2(-6, -8), Vector2(-7, -7), Vector2(-8, -6)]:
		_bubble.draw_rect(Rect2(p, Vector2.ONE), Color.WHITE)


## Whole-pixel zoom for this monitor size (see display.gd)
func _fit_camera() -> void:
	camera.zoom = Display.camera_zoom(Vector2(get_tree().root.size))


## Small text that floats up above the player
func _popup(text: String, color: Color) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", UiStyle.font_bold())  # crisp pixel font
	label.add_theme_font_size_override("font_size", 8)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 2)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size = Vector2(100, 10)
	label.position = Vector2(-50, -36)
	label.z_index = 20
	add_child(label)
	var tween := label.create_tween()
	tween.tween_property(label, "position:y", -52.0, 1.0)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 1.0).set_delay(0.4)
	tween.tween_callback(label.queue_free)


func _on_timer_timeout() -> void:
	Engine.time_scale = 1.0
	get_tree().reload_current_scene()


func _update_health_regen(delta: float) -> void:
	if health_regen <= 0.0:
		return
	if health >= max_health:
		_regen_progress = 0.0
		return
	_regen_progress += health_regen * delta
	if _regen_progress >= 1.0:
		var amount := int(_regen_progress)
		_regen_progress -= amount
		heal(amount)


func _update_invincibility(delta: float) -> void:
	if _invincible_timer > 0.0:
		_invincible_timer -= delta
		# Blink while invincible so the player can see it
		animated_sprite.visible = int(_invincible_timer * 20.0) % 2 == 0
		if _invincible_timer <= 0.0:
			animated_sprite.visible = true
