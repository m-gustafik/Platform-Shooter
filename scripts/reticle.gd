extends Node2D
## Crosshair that smoothly follows the mouse and flashes when the gun fires.

@export var follow_speed: float = 20.0
@export var flash_duration: float = 0.08

var _screen_pos: Vector2

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	_screen_pos = get_viewport().get_mouse_position()
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	animated_sprite.play("default")


func _process(delta: float) -> void:
	# Smooth in screen space, then convert to world space (so camera movement doesn't lag it)
	_screen_pos = _screen_pos.lerp(get_viewport().get_mouse_position(), follow_speed * delta)
	global_position = get_viewport().canvas_transform.affine_inverse() * _screen_pos


func flash_shoot() -> void:
	animated_sprite.play("shoot")
	await get_tree().create_timer(flash_duration).timeout
	if is_instance_valid(animated_sprite):
		animated_sprite.play("default")
