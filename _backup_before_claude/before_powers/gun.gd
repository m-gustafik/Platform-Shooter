extends Node2D

signal ammo_changed(current_ammo, max_ammo)

const RunState = preload("res://scripts/run_state.gd")

@export var bullet_scene: PackedScene
@export var reticle: Node2D
@export var max_ammo: int = 5
@export var regen_time: float = 2.0      # seconds per bullet regenerated
@export var fire_cooldown: float = 0.12  # stops super-fast click spam

var current_ammo: int
var damage_bonus: int = 0  # from the "damage" upgrade
var regen_timer: float = 0.0
var _cooldown_timer: float = 0.0

@onready var shoot_sound: AudioStreamPlayer2D = $AudioStreamPlayer2D
@onready var muzzle: Marker2D = $Muzzle
@onready var player: Node = get_parent()


func _ready() -> void:
	# Upgrades bought in the shop between levels
	max_ammo += int(RunState.get_bonus("max_ammo"))
	regen_time /= 1.0 + RunState.get_bonus("ammo_regen") / 100.0
	damage_bonus = int(RunState.get_bonus("damage"))

	# Set here so a max_ammo changed in the Inspector is respected
	current_ammo = max_ammo
	ammo_changed.emit(current_ammo, max_ammo)


func _process(delta: float) -> void:
	if not is_instance_valid(reticle):
		return

	var target_pos := reticle.global_position
	look_at(target_pos)
	scale.y = -1 if target_pos.x < global_position.x else 1

	_cooldown_timer = max(_cooldown_timer - delta, 0.0)

	# Regenerate ammo over time
	if current_ammo < max_ammo:
		regen_timer += delta
		if regen_timer >= regen_time:
			regen_timer = 0.0
			current_ammo += 1
			ammo_changed.emit(current_ammo, max_ammo)
	else:
		regen_timer = 0.0


# _unhandled_input instead of checking in _process: clicks on UI (dev menu,
# pause menu buttons) are eaten by the UI and no longer fire the gun.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("shoot"):
		shoot()


func refill_ammo(amount: int) -> bool:
	# Returns true if any ammo was added (so pickups aren't wasted when full)
	if current_ammo >= max_ammo:
		return false
	current_ammo = min(current_ammo + amount, max_ammo)
	ammo_changed.emit(current_ammo, max_ammo)
	return true


func shoot() -> void:
	if _cooldown_timer > 0.0 or bullet_scene == null or not is_instance_valid(reticle):
		return
	if "is_dead" in player and player.is_dead:
		return
	if current_ammo <= 0 and not DevMode.infinite_ammo:
		print("Out of ammo")
		return

	_cooldown_timer = fire_cooldown

	if not DevMode.infinite_ammo:
		current_ammo -= 1
		ammo_changed.emit(current_ammo, max_ammo)

	var muzzle_pos := muzzle.global_position
	var dir := (reticle.global_position - muzzle_pos).normalized()
	if dir == Vector2.ZERO:
		dir = Vector2.RIGHT.rotated(global_rotation)

	var bullet = bullet_scene.instantiate()
	bullet.global_position = muzzle_pos
	bullet.direction = dir
	bullet.damage += damage_bonus
	get_tree().current_scene.add_child(bullet)
	bullet.reset_physics_interpolation()

	shoot_sound.play()

	if reticle.has_method("flash_shoot"):
		reticle.flash_shoot()

	# Recoil pushes the player opposite the shot direction (strength is set on the player)
	if player.has_method("apply_recoil"):
		player.apply_recoil(-dir)
