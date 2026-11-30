extends CanvasLayer

func _ready():
	visible = false

func _unhandled_input(event):
	if event.is_action_pressed("ui_cancel"): # Esc key by default
		toggle_pause()

func toggle_pause():
	visible = !visible
	get_tree().paused = visible

	if visible:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN

func _on_resume_pressed():
	toggle_pause()

func _on_restart_pressed():
	get_tree().paused = false
	get_tree().reload_current_scene()

func _on_quit_pressed():
	get_tree().quit()
