extends Area2D

@export var ammo_amount: int = 5


func _on_body_entered(body: Node2D) -> void:
	var gun := body.get_node_or_null("GunPivot")
	if gun and gun.has_method("refill_ammo"):
		# Only disappear if it actually gave ammo (not wasted when already full)
		if gun.refill_ammo(ammo_amount):
			queue_free()
