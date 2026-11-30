extends Area2D

var speed = 300
var direction = Vector2.RIGHT

@export var damage: int = 10

func _ready():
	rotation = direction.angle()

func _physics_process(delta):
	position += direction * speed * delta

func _on_body_entered(body):
	if body.has_method("take_damage"):
		body.take_damage(damage)
	_impact()

func _on_area_entered(area):
	if area.has_method("take_damage"):
		area.take_damage(damage)
	_impact()

func _impact():
	queue_free()

func _on_visible_on_screen_notifier_2d_screen_exited():
	queue_free() # cleanup if it flies off screen without hitting anything
