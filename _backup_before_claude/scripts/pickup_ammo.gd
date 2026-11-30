extends Area2D

@export var ammo_amount: int = 5

func _on_body_entered(body: Node2D) -> void:
	if body.has_method("get_node") and body.has_node("GunPivot"):  # adjust to your actual gun node name
		var gun = body.get_node("GunPivot")
		gun.refill_ammo(ammo_amount)
		queue_free()
