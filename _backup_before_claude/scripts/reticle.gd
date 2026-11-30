extends Node2D

@export var follow_speed: float = 20.0
@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D

var screen_pos: Vector2


func _ready() -> void:
	screen_pos = get_viewport().get_mouse_position()
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	animated_sprite.play("default")


func _process(delta: float) -> void:
	var target_screen_pos = get_viewport().get_mouse_position()
	screen_pos = screen_pos.lerp(target_screen_pos, follow_speed * delta)

	var canvas_transform = get_viewport().canvas_transform
	global_position = canvas_transform.affine_inverse() * screen_pos


@export var flash_duration: float = 0.08

func flash_shoot() -> void:
	animated_sprite.play("shoot")
	await get_tree().create_timer(flash_duration).timeout
	animated_sprite.play("default")


func _on_shoot_animation_finished() -> void:
	animated_sprite.play("default")
