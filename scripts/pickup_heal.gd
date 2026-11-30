extends Area2D

const Sfx = preload("res://scripts/sfx.gd")
## Layer 0 in the scene: bullets fly straight through pickups.

@export var heal_amount: int = 25


func _on_body_entered(body: Node2D) -> void:
	if body.has_method("heal"):
		# Only disappear if it actually healed (not wasted at full health)
		if body.heal(heal_amount):
			Sfx.play(self, "pickup", 0.0, 1.25)
			queue_free()


## Gentle float + glow so pickups stand out (only the picture moves, the pickup area stays put)
@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D
var _time: float = randf() * TAU


func _process(delta: float) -> void:
	_time += delta * 3.0
	_sprite.position.y = sin(_time) * 1.5
	var glow := 1.0 + 0.25 * (0.5 + 0.5 * sin(_time * 1.5))
	_sprite.modulate = Color(glow, glow, glow)
