extends Node2D

signal ammo_changed(current_ammo, max_ammo)

const Sfx = preload("res://scripts/sfx.gd")
const RunState = preload("res://scripts/run_state.gd")
const Fx = preload("res://scripts/fx.gd")
const PISTOL_TEXTURE_PATH := "res://assets/sprites/pistol.png"
const FLASH_TEXTURE_PATH := "res://assets/sprites/muzzle_flash.png"

@export var bullet_scene: PackedScene
@export var reticle: Node2D
@export var max_ammo: int = 5
@export var regen_time: float = 2.0      # seconds per bullet regenerated
@export var fire_cooldown: float = 0.12  # stops super-fast click spam

var current_ammo: int
var damage_bonus: int = 0         # from the "damage" shop upgrade
var damage_multiplier: float = 1.0  # from powers (Glass Cannon)
var regen_timer: float = 0.0
var _cooldown_timer: float = 0.0

@onready var shoot_sound: AudioStreamPlayer2D = $AudioStreamPlayer2D
@onready var muzzle: Marker2D = $Muzzle
@onready var player: Node = get_parent()
@onready var gun_sprite: AnimatedSprite2D = $GunSprite

var _flash: Sprite2D
var _kick_tween: Tween


func _ready() -> void:
	_setup_look()

	# Upgrades bought in the shop between levels
	max_ammo += int(RunState.get_bonus("max_ammo"))
	regen_time /= 1.0 + RunState.get_bonus("ammo_regen") / 100.0
	damage_bonus = int(RunState.get_bonus("damage"))

	# Powers picked after levels
	if RunState.has_power("trigger_happy"):
		fire_cooldown /= 1.4
		regen_time /= 1.25
	if RunState.has_power("glass_cannon"):
		damage_multiplier *= 1.8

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


## Pixel pistol at 1:1 (the old revolver was a 32px picture shrunk down, which blurred it).
## Done in code so all 5 level scenes get it without editing each one.
func _setup_look() -> void:
	var frames := SpriteFrames.new()
	frames.add_frame("default", load(PISTOL_TEXTURE_PATH))
	gun_sprite.sprite_frames = frames
	gun_sprite.play("default")
	gun_sprite.scale = Vector2.ONE
	gun_sprite.centered = false
	gun_sprite.offset = Vector2(-2, -4)  # hold it by the grip
	gun_sprite.position = Vector2.ZERO
	muzzle.scale = Vector2.ONE
	muzzle.position = Vector2(10, -1)  # end of the barrel
	_flash = Sprite2D.new()
	_flash.texture = load(FLASH_TEXTURE_PATH)
	_flash.position = muzzle.position + Vector2(2, 0)
	_flash.visible = false
	add_child(_flash)


## Muzzle flash + sparks, a flying shell casing, and the gun kicks back 2 pixels
func _shoot_effects(dir: Vector2) -> void:
	Fx.muzzle(self, muzzle.global_position, dir)
	Fx.shell(self, global_position, dir)
	if _kick_tween:
		_kick_tween.kill()
	_flash.visible = true
	gun_sprite.position.x = -2
	_kick_tween = create_tween().set_parallel()
	_kick_tween.tween_property(gun_sprite, "position:x", 0.0, 0.1)
	_kick_tween.tween_callback(_flash.hide).set_delay(0.05)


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
		Sfx.play(self, "empty")
		return

	_cooldown_timer = fire_cooldown

	if not DevMode.infinite_ammo:
		current_ammo -= 1
		ammo_changed.emit(current_ammo, max_ammo)

	var muzzle_pos := muzzle.global_position
	var dir := (reticle.global_position - muzzle_pos).normalized()
	if dir == Vector2.ZERO:
		dir = Vector2.RIGHT.rotated(global_rotation)

	if RunState.has_power("twin_shot"):
		# Two bullets in a small V, each a bit weaker
		_spawn_bullet(muzzle_pos, dir.rotated(deg_to_rad(-5.0)), 0.75)
		_spawn_bullet(muzzle_pos, dir.rotated(deg_to_rad(5.0)), 0.75)
	else:
		_spawn_bullet(muzzle_pos, dir, 1.0)

	Sfx.play(self, "shoot", -2.0)
	_shoot_effects(dir)

	if reticle.has_method("flash_shoot"):
		reticle.flash_shoot()

	# Recoil pushes the player opposite the shot direction (strength is set on the player)
	if player.has_method("apply_recoil"):
		player.apply_recoil(-dir)


func _spawn_bullet(at: Vector2, dir: Vector2, power: float) -> void:
	var bullet = bullet_scene.instantiate()
	bullet.global_position = at
	bullet.direction = dir
	bullet.spawn_origin = global_position  # the gun's grip, inside the player
	bullet.damage = maxi(1, roundi((bullet.damage + damage_bonus) * damage_multiplier * power))
	get_tree().current_scene.add_child(bullet)
	bullet.reset_physics_interpolation()
