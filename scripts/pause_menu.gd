extends CanvasLayer

const MAIN_MENU := "res://scenes/main_menu.tscn"
const RunState = preload("res://scripts/run_state.gd")
const UiStyle = preload("res://scripts/ui_style.gd")

@onready var _buttons: VBoxContainer = $Control/VBoxContainer
var _panel: PanelContainer
var _powers_row: HBoxContainer


func _ready() -> void:
	visible = false
	_build_look()


func _build_look() -> void:
	$Control/ColorRect.color = Color(0.14, 0.11, 0.1, 0.6)

	# Put the buttons on a wooden board in the middle of the screen
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$Control.add_child(center)
	_panel = UiStyle.panel("panel", 6, 3)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	center.add_child(_panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	column.custom_minimum_size = Vector2(360, 0)
	_panel.add_child(column)
	column.add_child(UiStyle.ink("PAUSED", 48, UiStyle.INK, true))
	column.add_child(UiStyle.ink("LEVEL %d / %d" % [RunState.level_number(), RunState.level_count()], 16, UiStyle.INK_SOFT, true))

	_buttons.reparent(column)  # signal connections from the scene keep working
	_buttons.add_theme_constant_override("separation", 12)
	var colors := {"Resume": "green", "Restart": "wood", "Quit": "red"}
	for b in _buttons.get_children():
		if b is Button:
			UiStyle.style_button(b, colors.get(str(b.name), "wood"), 32)
			b.text = str(b.text).to_upper()

	_powers_row = HBoxContainer.new()
	_powers_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_powers_row.add_theme_constant_override("separation", 4)
	column.add_child(_powers_row)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):  # Esc
		toggle_pause()
		get_viewport().set_input_as_handled()


func toggle_pause() -> void:
	visible = !visible
	get_tree().paused = visible
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if visible else Input.MOUSE_MODE_HIDDEN
	if visible:
		_update_powers()
		(_buttons.get_child(0) as Control).grab_focus()


func _update_powers() -> void:
	for child in _powers_row.get_children():
		child.queue_free()
	for id in RunState.powers:
		_powers_row.add_child(UiStyle.icon(id, 2))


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
	# Goes back to the main menu (quit the game from there). Coins you carried this level are lost.
	_leave_pause()
	get_tree().change_scene_to_file(MAIN_MENU)
