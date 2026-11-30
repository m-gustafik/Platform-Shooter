extends CharacterBody2D

signal died

const Sfx = preload("res://scripts/sfx.gd")
const RunState = preload("res://scripts/run_state.gd")
const Coin = preload("res://scripts/coin.gd")

const SPEED = 60.0

@export var max_health: int = 30
@export var damage_to_player: int = 10
@export var turn_at_ledges: bool = true  # turn around instead of walking off platforms
@export var coin_drop_min: int = 1
@export var coin_drop_max: int = 3

var health: int
var direction: int = 1  # 1 = right, -1 = left

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var wall_check: RayCast2D = $WallCheck
@onready var health_bar: ProgressBar = $HealthBar
@onready var hurtbox: Area2D = $Hurtbox

var _ledge_check: RayCast2D


func _ready() -> void:
	add_to_group("enemies")  # bullets with Smart/Explosive powers look for this group
	health = max_health
	health_bar.max_value = max_health
	health_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE  # clicking on it must still shoot
	health_bar.value = health
	animated_sprite.play("default")

	# Ray that looks down just in front of the slime to detect ledges
	_ledge_check = RayCast2D.new()
	_ledge_check.position = Vector2(6, 6)
	_ledge_check.target_position = Vector2(0, 10)
	add_child(_ledge_check)


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta

	var at_ledge := turn_at_ledges and is_on_floor() and not _ledge_check.is_colliding()
	if wall_check.is_colliding() or at_ledge:
		_turn_around()

	velocity.x = direction * SPEED
	animated_sprite.flip_h = direction < 0
	move_and_slide()

	# Keep hurting the player while touching them (player i-frames limit how often)
	for body in hurtbox.get_overlapping_bodies():
		if body.has_method("take_damage"):
			body.take_damage(damage_to_player)


func _turn_around() -> void:
	direction *= -1
	wall_check.target_position.x = abs(wall_check.target_position.x) * direction
	_ledge_check.position.x = abs(_ledge_check.position.x) * direction
	_ledge_check.force_raycast_update()


func take_damage(amount: int) -> void:
	if health <= 0:
		return  # already dying (two bullets in one frame)
	health = max(health - amount, 0)
	health_bar.value = health

	# Quick red flash so hits are visible
	animated_sprite.modulate = Color(1, 0.35, 0.35)
	create_tween().tween_property(animated_sprite, "modulate", Color.WHITE, 0.12)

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


func _on_hurtbox_body_entered(body: Node2D) -> void:
	if body.has_method("take_damage"):
		body.take_damage(damage_to_player)
