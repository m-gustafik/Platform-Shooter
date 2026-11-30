extends Node
## Always-loaded helper (autoload). Besides the dev cheats it also keeps the window
## sharp on any monitor size and handles F11 / Alt+Enter fullscreen (see display.gd).

const Display = preload("res://scripts/display.gd")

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
	var window := get_tree().root
	Display.apply_saved(window)
	window.size_changed.connect(func() -> void: Display.fit_window(window))


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_F11 or (key.keycode == KEY_ENTER and key.alt_pressed):
		Display.toggle_fullscreen(get_tree().root)
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	# Dev mode only exists in debug builds (running from the editor),
	# so players of an exported game can't turn on cheats.
	if not OS.is_debug_build():
		return
	if event.is_action_pressed("toggle_dev_mode"):
		is_dev_mode_enabled = !is_dev_mode_enabled
