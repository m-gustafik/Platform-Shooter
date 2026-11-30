extends Area2D
## Flies straight, damages the first enemy it touches and stops at walls.
## Pickups, coins and other harmless areas are ignored, so bullets fly through them.
## With Piercing Rounds (shop item) it keeps going through extra enemies.

const RunState = preload("res://scripts/run_state.gd")

@export var speed: float = 300.0
@export var damage: int = 10
@export var lifetime: float = 2.0  # safety net: bullet is removed after this many seconds

var direction: Vector2 = Vector2.RIGHT
var _has_hit: bool = false
var _pierce_left: int = 0           # extra enemies this bullet can still go through
var _already_hit: Array[Node] = []  # so one enemy isn't damaged twice (body + hurtbox)


func _ready() -> void:
	rotation = direction.angle()
	_pierce_left = int(RunState.get_bonus("pierce"))
	# Backup cleanup in case the bullet never enters/leaves the screen
	get_tree().create_timer(lifetime, false).timeout.connect(queue_free)


func _physics_process(delta: float) -> void:
	position += direction * speed * delta


func _on_body_entered(body: Node2D) -> void:
	_hit(body)


func _on_area_entered(area: Area2D) -> void:
	_hit(area)


func _hit(target: Node) -> void:
	# Without this, one bullet could damage two things in the same frame
	if _has_hit:
		return
	# If we hit a child area (like an enemy's Hurtbox), damage its owner instead
	if not target.has_method("take_damage") and target.get_parent().has_method("take_damage"):
		target = target.get_parent()

	if not target.has_method("take_damage"):
		if target is Area2D:
			return  # pickups, coins, the finish line...: fly straight through
		_stop()      # a wall or the floor
		return

	if target in _already_hit:
		return
	_already_hit.append(target)
	target.take_damage(damage)
	if _pierce_left > 0:
		_pierce_left -= 1  # Piercing Rounds: keep flying
	else:
		_stop()


func _stop() -> void:
	_has_hit = true
	set_deferred("monitoring", false)
	queue_free()


func _on_visible_on_screen_notifier_2d_screen_exited() -> void:
	queue_free()  # cleanup if it flies off screen without hitting anything
