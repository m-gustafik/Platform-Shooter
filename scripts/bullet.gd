extends Area2D
## Flies straight, damages the first enemy it touches and stops at walls.
## Walls are found with a ray along the path each frame (not the hitbox), so bullets
## never skip through thin walls and Ricochet bounces cleanly instead of dying on contact.
## One-way platforms, pickups and coins are ignored, so bullets fly through them.
## Powers change it: Piercing Rounds, Ricochet, Explosive Rounds and Smart Bullets (homing).

const Sfx = preload("res://scripts/sfx.gd")
const RunState = preload("res://scripts/run_state.gd")
const Fx = preload("res://scripts/fx.gd")
const EXPLOSION_RADIUS := 26.0
const HOMING_RANGE := 120.0
const HOMING_TURN_SPEED := 7.0  # radians per second
const WORLD_MASK := 1   # physics layer 1 "Map"
const ENEMY_MASK := 8   # physics layer 4 "Enemy"
const SHOT_TEXTURE_PATH := "res://assets/sprites/bullet_shot.png"
const SPARK_TEXTURE_PATH := "res://assets/sprites/muzzle_flash.png"

@export var speed: float = 300.0
@export var damage: int = 10
@export var lifetime: float = 2.0  # safety net: bullet is removed after this many seconds

var direction: Vector2 = Vector2.RIGHT
var spawn_origin: Variant = null  # set by the gun: where the shot really starts (inside the player)
var _has_hit: bool = false
var _pierce_left: int = 0
var _bounces_left: int = 0
var _explosive: bool = false
var _homing: bool = false
var _already_hit: Array[Node] = []  # so one enemy isn't damaged twice (body + hurtbox)


func _ready() -> void:
	rotation = direction.angle()
	collision_mask = ENEMY_MASK  # the hitbox only looks for enemies; walls use the ray
	_setup_look()
	_pierce_left = 2 if RunState.has_power("pierce") else 0
	_bounces_left = 2 if RunState.has_power("ricochet") else 0
	_explosive = RunState.has_power("explosive")
	_homing = RunState.has_power("homing")
	if _bounces_left > 0 or _homing:
		lifetime *= 1.5  # these bullets travel further, give them more time
	# Backup cleanup in case the bullet never enters/leaves the screen
	get_tree().create_timer(lifetime, false).timeout.connect(queue_free)


func _setup_look() -> void:
	# Small pixel tracer drawn at 1:1 instead of the scaled-down cartridge
	var old := get_node_or_null("AnimatedSprite2D")
	if old:
		old.visible = false
	var shot := Sprite2D.new()
	shot.texture = load(SHOT_TEXTURE_PATH)
	shot.offset = Vector2(-2, 0)  # bright tip at the bullet's position, trail behind
	add_child(shot)
	var notifier := get_node_or_null("VisibleOnScreenNotifier2D") as VisibleOnScreenNotifier2D
	if notifier:
		notifier.rect = Rect2(-6, -3, 10, 6)  # was far away from the bullet


func _physics_process(delta: float) -> void:
	if _has_hit:
		return
	if spawn_origin != null:
		# First frame: the muzzle can be poking into a wall, check the gap from the player
		var origin: Vector2 = spawn_origin
		spawn_origin = null
		var start := _cast(origin, global_position)
		if not start.is_empty():
			global_position = origin
	if _homing:
		_steer_to_enemy(delta)
	_travel(speed * delta)


## Moves the bullet, bouncing (Ricochet) or stopping at walls along the way
func _travel(distance: float) -> void:
	var steps := 0
	while distance > 0.0 and steps < 4 and not _has_hit:
		steps += 1
		var target := global_position + direction * distance
		var hit := _cast(global_position, target)
		if hit.is_empty():
			global_position = target
			return
		var hit_position: Vector2 = hit.position
		var normal: Vector2 = hit.normal
		distance -= global_position.distance_to(hit_position)
		if _bounces_left > 0 and normal != Vector2.ZERO:
			_bounces_left -= 1
			direction = direction.bounce(normal).normalized()
			rotation = direction.angle()
			global_position = hit_position + normal * 0.5
			_spark(hit_position)
			Fx.impact(self, hit_position, normal)
			Sfx.play(self, "ricochet", -3.0)
		else:
			global_position = hit_position
			_spark(hit_position)
			Fx.impact(self, hit_position, normal)
			Sfx.play(self, "wall_hit", -6.0)
			_stop(null)


## Ray against the map. Skips one-way platforms so you can shoot up through them.
func _cast(from: Vector2, to: Vector2) -> Dictionary:
	var space := get_world_2d().direct_space_state
	var query := PhysicsRayQueryParameters2D.create(from, to, WORLD_MASK)
	query.hit_from_inside = true  # started inside a wall: normal is zero, bullet stops
	for i in 4:
		var hit := space.intersect_ray(query)
		if hit.is_empty() or not _is_one_way(hit):
			return hit
		var excluded := query.exclude
		excluded.append(hit.rid)
		query.exclude = excluded
	return {}


func _is_one_way(hit: Dictionary) -> bool:
	var body := hit.collider as CollisionObject2D
	if body == null:
		return false  # the tile map (not a body with shapes), so it's a real wall
	var owner_id := body.shape_find_owner(int(hit.shape))
	var shape := body.shape_owner_get_owner(owner_id) as CollisionShape2D
	return shape != null and shape.one_way_collision


## Tiny pixel flash where the bullet hits or bounces off a wall
func _spark(at: Vector2) -> void:
	var spark := Sprite2D.new()
	spark.texture = load(SPARK_TEXTURE_PATH)
	spark.global_position = at.round()
	spark.z_index = 10
	get_tree().current_scene.add_child(spark)
	var tween := get_tree().create_tween().bind_node(spark)
	tween.tween_interval(0.04)
	tween.tween_property(spark, "modulate:a", 0.0, 0.06)
	tween.tween_callback(spark.queue_free)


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
		return  # walls are handled by the ray in _travel; pickups etc. are flown through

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

	Fx.explosion(self, global_position)
	Sfx.play(self, "explosion")
	var flash := Node2D.new()
	flash.position = global_position
	flash.z_index = 10
	flash.scale = Vector2(0.3, 0.3)
	flash.draw.connect(func() -> void:
		# Pixel-art blast: solid orange disc with a 2-pixel yellow rim, drawn in whole pixels
		var r := int(EXPLOSION_RADIUS)
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				var d := Vector2(x, y).length()
				if d <= r - 2:
					flash.draw_rect(Rect2(x, y, 1, 1), Color(1.0, 0.55, 0.15, 0.45))
				elif d <= r:
					flash.draw_rect(Rect2(x, y, 1, 1), Color("ffd233")))
	get_tree().current_scene.add_child.call_deferred(flash)
	var tween := get_tree().create_tween().bind_node(flash).set_parallel()
	tween.tween_property(flash, "scale", Vector2.ONE, 0.12).set_ease(Tween.EASE_OUT)
	tween.tween_property(flash, "modulate:a", 0.0, 0.2)  # quick flash, the particles do the rest
	tween.chain().tween_callback(flash.queue_free)


func _on_visible_on_screen_notifier_2d_screen_exited() -> void:
	queue_free()  # cleanup if it flies off screen without hitting anything
