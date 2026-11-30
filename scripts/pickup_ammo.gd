extends Area2D

const Sfx = preload("res://scripts/sfx.gd")
## Layer 0 in the scene: bullets fly straight through pickups.

@export var ammo_amount: int = 5


func _on_body_entered(body: Node2D) -> void:
	var gun := body.get_node_or_null("GunPivot")
	if gun and gun.has_method("refill_ammo"):
		# Only disappear if it actually gave ammo (not wasted when already full)
		if gun.refill_ammo(ammo_amount):
			Sfx.play(self, "pickup")
			queue_free()


## Gentle float + glow so pickups stand out (only the picture moves, the pickup area stays put)
@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D
var _time: float = randf() * TAU


func _process(delta: float) -> void:
	_time += delta * 3.0
	_sprite.position.y = sin(_time) * 1.5
	var glow := 1.0 + 0.25 * (0.5 + 0.5 * sin(_time * 1.5))
	_sprite.modulate = Color(glow, glow, glow)
