extends Node

signal dev_mode_toggled(enabled: bool)

var god_mode: bool = false
var infinite_ammo: bool = false
var flying_mode: bool = false

var is_dev_mode_enabled: bool = false:
	set(value):
		is_dev_mode_enabled = value
		# Turning dev mode off always turns every cheat off too
		if not value:
			god_mode = false
			infinite_ammo = false
			flying_mode = false
		print("Dev_mode: ", is_dev_mode_enabled)
		dev_mode_toggled.emit(is_dev_mode_enabled)


func _ready() -> void:
	# Keep working while the game is paused
	process_mode = Node.PROCESS_MODE_ALWAYS


func _unhandled_input(event: InputEvent) -> void:
	# Dev mode only exists in debug builds (running from the editor),
	# so players of an exported game can't turn on cheats.
	if not OS.is_debug_build():
		return
	if event.is_action_pressed("toggle_dev_mode"):
		is_dev_mode_enabled = !is_dev_mode_enabled
