extends Node

signal dev_mode_toggled(enabled: bool)

var god_mode: bool = false
var infinite_ammo: bool = false
var flying_mode: bool = false

var is_dev_mode_enabled: bool = false:
	set(value):
		is_dev_mode_enabled = value
		print("Dev_mode: ", is_dev_mode_enabled)
		dev_mode_toggled.emit(is_dev_mode_enabled)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.is_echo():
		if event.keycode == KEY_SEMICOLON:
			is_dev_mode_enabled = !is_dev_mode_enabled
