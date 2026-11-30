extends Node2D


@export var bullet_scene: PackedScene
@onready var audio_stream_player_2d: AudioStreamPlayer2D = $AudioStreamPlayer2D
@export var max_ammo: int = 5
@export var reticle: Node2D
@export var regen_time: float = 2.0  # seconds per bullet regenerated

var current_ammo: int = max_ammo
var regen_timer: float = 0

signal ammo_changed(current_ammo, max_ammo)


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.

func refill_ammo(amount: int) -> void:
	current_ammo = min(current_ammo + amount, max_ammo)
	ammo_changed.emit(current_ammo, max_ammo)


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	var target_pos = reticle.global_position
	look_at(target_pos)
	scale.y = -1 if target_pos.x < global_position.x else 1
	
	if Input.is_action_just_pressed("shoot"):
		shoot()

	# Regenerate ammo over time
	if current_ammo < max_ammo:
		regen_timer += delta
		if regen_timer >= regen_time:
			regen_timer = 0.0
			current_ammo += 1
			ammo_changed.emit(current_ammo, max_ammo)


func shoot():
	
	if current_ammo <= 0:
		print("Out of ammo")
		return  # no ammo, can't shoot
	
	if not DevMode.infinite_ammo:
		current_ammo -= 1
		ammo_changed.emit(current_ammo, max_ammo)
	
	var bullet = bullet_scene.instantiate()
	var muzzle_pos = $Muzzle.global_position
	var target_pos = reticle.global_position
	var dir = (target_pos - muzzle_pos).normalized()
	
	$AudioStreamPlayer2D.play()

	bullet.global_position = muzzle_pos
	bullet.direction = dir

	get_tree().current_scene.add_child(bullet)
	bullet.reset_physics_interpolation()
	
	reticle.flash_shoot()

	# Recoil pushes the player opposite the shot direction
	var recoil_strength = 120.0
	get_parent().apply_recoil(-dir * recoil_strength)
