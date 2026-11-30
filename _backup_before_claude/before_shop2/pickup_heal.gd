extends Area2D

@export var heal_amount: int = 25


func _on_body_entered(body: Node2D) -> void:
	if body.has_method("heal"):
		# Only disappear if it actually healed (not wasted at full health)
		if body.heal(heal_amount):
			queue_free()
