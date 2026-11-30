extends CanvasLayer

const MAIN_MENU := "res://scenes/main_menu.tscn"
const RunState = preload("res://scripts/run_state.gd")
const Powers = preload("res://scripts/powers.gd")
const UiStyle = preload("res://scripts/ui_style.gd")

@onready var _buttons: VBoxContainer = $Control/VBoxContainer
var _panel: PanelContainer
var _powers_label: Label


func _ready() -> void:
	visible = false
	_build_look()


func _build_look() -> void:
	$Control/ColorRect.color = Color(0.02, 0.03, 0.08, 0.7)

	# Put the buttons in a framed panel in the middle of the screen
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$Control.add_child(center)
	_panel = UiStyle.panel(UiStyle.ACCENT)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	center.add_child(_panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	column.custom_minimum_size = Vector2(380, 0)
	_panel.add_child(column)
	column.add_child(UiStyle.label("PAUSED", 40, UiStyle.ACCENT, true))
	column.add_child(UiStyle.label("Level %d / %d" % [RunState.level_number(), RunState.level_count()], 18, UiStyle.SOFT))

	_buttons.reparent(column)  # signal connections from the scene keep working
	_buttons.add_theme_constant_override("separation", 12)
	for b in _buttons.get_children():
		if b is Button:
			UiStyle.style_button(b, UiStyle.ACCENT, 26)

	_powers_label = UiStyle.label("", 14, UiStyle.SOFT)
	_powers_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_powers_label.custom_minimum_size = Vector2(380, 0)
	column.add_child(_powers_label)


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
		UiStyle.pop_in(_panel)
		(_buttons.get_child(0) as Control).grab_focus()


func _update_powers() -> void:
	var names: PackedStringArray = []
	for id in RunState.powers:
		var p := Powers.by_id(id)
		if not p.is_empty():
			names.append(p.name)
	_powers_label.text = "Powers: " + (", ".join(names) if not names.is_empty() else "none yet")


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
