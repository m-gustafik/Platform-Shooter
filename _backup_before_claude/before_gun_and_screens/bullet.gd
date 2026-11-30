extends Area2D
## Flies straight, damages the first enemy it touches and stops at walls.
## Pickups, coins and other harmless areas are ignored, so bullets fly through them.
## Powers change it: Piercing Rounds, Ricochet, Explosive Rounds and Smart Bullets (homing).

const RunState = preload("res://scripts/run_state.gd")
const EXPLOSION_RADIUS := 26.0
const HOMING_RANGE := 120.0
const HOMING_TURN_SPEED := 7.0  # radians per second

@export var speed: float = 300.0
@export var damage: int = 10
@export var lifetime: float = 2.0  # safety net: bullet is removed after this many seconds

var direction: Vector2 = Vector2.RIGHT
var _has_hit: bool = false
var _pierce_left: int = 0
var _bounces_left: int = 0
var _explosive: bool = false
var _homing: bool = false
var _already_hit: Array[Node] = []  # so one enemy isn't damaged twice (body + hurtbox)


func _ready() -> void:
	rotation = direction.angle()
	_pierce_left = 2 if RunState.has_power("pierce") else 0
	_bounces_left = 2 if RunState.has_power("ricochet") else 0
	_explosive = RunState.has_power("explosive")
	_homing = RunState.has_power("homing")
	if _bounces_left > 0 or _homing:
		lifetime *= 1.5  # these bullets travel further, give them more time
	# Backup cleanup in case the bullet never enters/leaves the screen
	get_tree().create_timer(lifetime, false).timeout.connect(queue_free)


func _physics_process(delta: float) -> void:
	if _has_hit:
		return
	if _homing:
		_steer_to_enemy(delta)

	var motion := direction * speed * delta
	if _bounces_left > 0:
		# Ricochet: look ahead, and bounce off the map instead of hitting it
		var query := PhysicsRayQueryParameters2D.create(global_position, global_position + motion * 1.5, 1)
		var hit := get_world_2d().direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			var normal: Vector2 = hit.normal
			direction = direction.bounce(normal).normalized()
			rotation = direction.angle()
			global_position = hit.position + normal * 2.0
			_bounces_left -= 1
			return
	global_position += motion


func _steer_to_enemy(delta: float) -> void:
	var best: Node2D = null
	var best_distance := HOMING_RANGE
	for enemy in get_tree().get_nodes_in_group("enemies"):
		var e := enemy as Node2D
		if e == null or e in _already_hit:
			continue
		var to_enemy := e.global_position - global_position
		var distance := to_enemy.length()
		# Only enemies roughly in front of the bullet
		if distance < best_distance and direction.dot(to_enemy / maxf(distance, 0.001)) > 0.2:
			best = e
			best_distance = distance
	if best:
		var target_angle := (best.global_position - global_position).angle()
		var new_angle := rotate_toward(direction.angle(), target_angle, HOMING_TURN_SPEED * delta)
		direction = Vector2.from_angle(new_angle)
		rotation = new_angle


func _on_body_entered(body: Node2D) -> void:
	_hit(body)


func _on_area_entered(area: Area2D) -> void:
	_hit(area)


func _hit(target: Node) -> void:
	if _has_hit:
		return
	# If we hit a child area (like an enemy's Hurtbox), damage its owner instead
	if not target.has_method("take_damage") and target.get_parent().has_method("take_damage"):
		target = target.get_parent()

	if not target.has_method("take_damage"):
		if target is Area2D:
			return  # pickups, coins, the finish line...: fly straight through
		_stop(null)  # a wall or the floor
		return

	if target in _already_hit:
		return
	_already_hit.append(target)
	target.take_damage(damage)
	if _pierce_left > 0:
		_pierce_left -= 1  # Piercing Rounds: keep flying
		if _explosive:
			_explode(target)
	else:
		_stop(target)


func _stop(direct_target: Node) -> void:
	_has_hit = true
	if _explosive:
		_explode(direct_target)
	set_deferred("monitoring", false)
	queue_free()


## Explosive Rounds: half damage to every other enemy close by, plus a flash
func _explode(skip: Node) -> void:
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy == skip or not is_instance_valid(enemy) or not enemy.has_method("take_damage"):
			continue
		if (enemy as Node2D).global_position.distance_to(global_position) <= EXPLOSION_RADIUS:
			enemy.take_damage(maxi(1, damage / 2))

	var flash := Node2D.new()
	flash.position = global_position
	flash.z_index = 10
	flash.scale = Vector2(0.3, 0.3)
	flash.draw.connect(func() -> void:
		flash.draw_circle(Vector2.ZERO, EXPLOSION_RADIUS, Color(1.0, 0.55, 0.15, 0.45))
		flash.draw_arc(Vector2.ZERO, EXPLOSION_RADIUS, 0.0, TAU, 24, Color(1.0, 0.9, 0.4), 1.5))
	get_tree().current_scene.add_child.call_deferred(flash)
	var tween := get_tree().create_tween().bind_node(flash).set_parallel()
	tween.tween_property(flash, "scale", Vector2.ONE, 0.18).set_ease(Tween.EASE_OUT)
	tween.tween_property(flash, "modulate:a", 0.0, 0.3)
	tween.chain().tween_callback(flash.queue_free)


func _on_visible_on_screen_notifier_2d_screen_exited() -> void:
	queue_free()  # cleanup if it flies off screen without hitting anything
