extends RefCounted
## Pixel particle effects (one-shot bursts that delete themselves when done).
## Use it from any script with:  const Fx = preload("res://scripts/fx.gd")
##   Fx.explosion(self, global_position)            -> fire, smoke and debris
##   Fx.muzzle(self, muzzle_position, shot_dir)     -> sparks + a smoke puff when shooting
##   Fx.shell(self, gun_position, shot_dir)          -> brass casing flies out and falls
##   Fx.impact(self, hit_position, wall_normal)      -> sparks where a bullet hits a wall
## Particles are untextured 1x1 squares scaled up, so they look like the game's pixels.

static var _shell_texture: Texture2D


## Fire ball, smoke and bits of debris (Explosive Rounds)
static func explosion(from: Node, at: Vector2) -> void:
	# Hot core: white -> yellow -> orange -> dark red, flying out in every direction
	var fire := _burst(from, at, 34, 0.45)
	fire.spread = 180.0
	fire.initial_velocity_min = 40.0
	fire.initial_velocity_max = 120.0
	fire.damping_min = 120.0
	fire.damping_max = 200.0
	fire.scale_amount_min = 1.0
	fire.scale_amount_max = 3.0
	fire.color_ramp = _ramp([
		Color("fffbe0"), Color("ffd233"), Color("f99c0b"), Color("dd3013"), Color(0.35, 0.1, 0.1, 0.0)])
	# Smoke: slower, bigger, drifts up
	var smoke := _burst(from, at, 12, 0.9)
	smoke.spread = 180.0
	smoke.initial_velocity_min = 10.0
	smoke.initial_velocity_max = 35.0
	smoke.gravity = Vector2(0, -30)
	smoke.scale_amount_min = 2.0
	smoke.scale_amount_max = 4.0
	smoke.color_ramp = _ramp([Color(0.55, 0.5, 0.48, 0.9), Color(0.35, 0.32, 0.3, 0.6), Color(0.2, 0.18, 0.17, 0.0)])
	# Debris: dark chunks that arc and fall
	var debris := _burst(from, at, 8, 0.7)
	debris.direction = Vector2.UP
	debris.spread = 70.0
	debris.initial_velocity_min = 60.0
	debris.initial_velocity_max = 130.0
	debris.gravity = Vector2(0, 380)
	debris.scale_amount_min = 1.0
	debris.scale_amount_max = 2.0
	debris.color = Color("352b26")


## Sparks shooting forward out of the barrel, plus a small smoke puff
static func muzzle(from: Node, at: Vector2, direction: Vector2) -> void:
	var sparks := _burst(from, at, 6, 0.16)
	sparks.direction = direction
	sparks.spread = 22.0
	sparks.initial_velocity_min = 70.0
	sparks.initial_velocity_max = 150.0
	sparks.damping_min = 300.0
	sparks.damping_max = 500.0
	sparks.color_ramp = _ramp([Color("fffbe0"), Color("ffd233"), Color(0.98, 0.6, 0.05, 0.0)])
	var puff := _burst(from, at, 3, 0.35)
	puff.direction = direction
	puff.spread = 30.0
	puff.initial_velocity_min = 8.0
	puff.initial_velocity_max = 20.0
	puff.gravity = Vector2(0, -20)
	puff.scale_amount_min = 1.0
	puff.scale_amount_max = 2.0
	puff.color_ramp = _ramp([Color(0.85, 0.82, 0.78, 0.7), Color(0.6, 0.58, 0.55, 0.0)])


## An empty brass casing pops out of the gun, flies back over your shoulder and falls
static func shell(from: Node, at: Vector2, direction: Vector2) -> void:
	if _shell_texture == null:
		var img := Image.create(2, 1, false, Image.FORMAT_RGBA8)
		img.set_pixel(0, 0, Color("f99c0b"))
		img.set_pixel(1, 0, Color("ffd233"))
		_shell_texture = ImageTexture.create_from_image(img)
	var casing := _burst(from, at, 1, 0.6)
	casing.texture = _shell_texture
	var back := -signf(direction.x) if direction.x != 0.0 else 1.0
	casing.direction = Vector2(back * 0.6, -1.0)
	casing.spread = 15.0
	casing.initial_velocity_min = 55.0
	casing.initial_velocity_max = 75.0
	casing.gravity = Vector2(0, 420)
	casing.angular_velocity_min = -720.0
	casing.angular_velocity_max = 720.0
	casing.color_ramp = _ramp([Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])


## Sparks bouncing off a wall the bullet hit
static func impact(from: Node, at: Vector2, normal: Vector2) -> void:
	var sparks := _burst(from, at, 5, 0.2)
	sparks.direction = normal if normal != Vector2.ZERO else Vector2.UP
	sparks.spread = 60.0
	sparks.initial_velocity_min = 30.0
	sparks.initial_velocity_max = 80.0
	sparks.gravity = Vector2(0, 200)
	sparks.color_ramp = _ramp([Color("fffbe0"), Color("ffd233"), Color(0.98, 0.6, 0.05, 0.0)])


# ---------------- helpers ----------------

## A one-shot burst added to the current level. Every particle starts at once.
static func _burst(from: Node, at: Vector2, amount: int, lifetime: float) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.amount = amount
	p.lifetime = lifetime
	p.one_shot = true
	p.explosiveness = 1.0
	p.lifetime_randomness = 0.4
	p.gravity = Vector2.ZERO
	p.spread = 0.0
	p.z_index = 10
	p.finished.connect(p.queue_free)
	var scene := from.get_tree().current_scene
	scene.add_child(p)
	p.global_position = at
	p.set_deferred("emitting", true)  # start after the caller has finished setting it up
	return p


static func _ramp(colors: Array) -> Gradient:
	var g := Gradient.new()
	var offsets := PackedFloat32Array()
	var packed := PackedColorArray()
	for i in colors.size():
		offsets.append(float(i) / float(colors.size() - 1))
		packed.append(colors[i])
	g.offsets = offsets
	g.colors = packed
	return g
