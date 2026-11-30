extends CharacterBody2D

const SPEED = 60.0

@export var max_health: int = 30
@export var damage_to_player: int = 10

var health: int = max_health
var direction: int = 1  # 1 = right, -1 = left

signal died

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var wall_check: RayCast2D = $WallCheck
@onready var health_bar: ProgressBar = $HealthBar


func _ready() -> void:
	health_bar.max_value = max_health
	health_bar.value = health


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta

	if wall_check.is_colliding():
		direction *= -1
		wall_check.target_position.x = abs(wall_check.target_position.x) * direction

	velocity.x = direction * SPEED
	animated_sprite.flip_h = direction < 0

	animated_sprite.play("default")

	move_and_slide()


func take_damage(amount: int) -> void:
	health -= amount
	health = max(health, 0)
	health_bar.value = health

	if health <= 0:
		die()


func die() -> void:
	died.emit()
	queue_free()


func _on_hurtbox_body_entered(body: Node2D) -> void:
	if body.has_method("take_damage"):
		body.take_damage(damage_to_player)
