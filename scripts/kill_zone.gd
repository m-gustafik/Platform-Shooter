extends Area2D

# Mask now includes Player (2) and Enemy (4th layer), so slimes that fall off die too.


func _on_body_entered(body: Node2D) -> void:
	if body.has_method("die"):
		body.die()
