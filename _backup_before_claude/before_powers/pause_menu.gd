extends CanvasLayer

const MAIN_MENU := "res://scenes/main_menu.tscn"


func _ready() -> void:
	visible = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):  # Esc
		toggle_pause()
		get_viewport().set_input_as_handled()


func toggle_pause() -> void:
	visible = !visible
	get_tree().paused = visible
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if visible else Input.MOUSE_MODE_HIDDEN


func _leave_pause() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0  # in case you paused during the slow-mo death
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _on_resume_pressed() -> void:
	toggle_pause()


func _on_restart_pressed() -> void:
	_leave_pause()
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	get_tree().reload_current_scene()


func _on_quit_pressed() -> void:
	# Goes back to the main menu (quit the game from there)
	_leave_pause()
	get_tree().change_scene_to_file(MAIN_MENU)
