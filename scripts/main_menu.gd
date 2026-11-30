extends Control

const RunState = preload("res://scripts/run_state.gd")
const UiStyle = preload("res://scripts/ui_style.gd")
const Display = preload("res://scripts/display.gd")
const SETTINGS_PATH := "user://settings.cfg"

@onready var buttons: VBoxContainer = $VBoxContainer
@onready var start_button: Button = $VBoxContainer/Start
@onready var options_button: Button = $VBoxContainer/Options
@onready var quit_button: Button = $VBoxContainer/Quit

var continue_button: Button
var _options_panel: PanelContainer
var _title: Label


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Engine.time_scale = 1.0
	get_tree().paused = false
	_load_settings()
	_build_look()
	_build_options_panel()
	# keyboard/controller focus on the first button
	(continue_button if continue_button else start_button).grab_focus()


func _build_look() -> void:
	# The level's own sky, grass and characters instead of a flat blue rectangle
	$ColorRect.visible = false
	var bg := Control.new()
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	move_child(bg, 0)
	UiStyle.background(bg, true, true)

	# Title
	_title = UiStyle.label("PLATFORM SHOOTER", 64, UiStyle.TEXT, true)
	_title.add_theme_constant_override("outline_size", 16)
	_title.add_theme_constant_override("shadow_offset_y", 8)
	_title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_title.offset_left = -560
	_title.offset_right = 560
	_title.offset_top = 64
	add_child(_title)
	var tagline := UiStyle.label("5 LEVELS - RANDOM POWERS - ONE GUN", 16, UiStyle.TEXT)
	tagline.set_anchors_preset(Control.PRESET_CENTER_TOP)
	tagline.offset_left = -560
	tagline.offset_right = 560
	tagline.offset_top = 152
	add_child(tagline)
	# Title bobs up and down in whole art pixels
	var tw := _title.create_tween().set_loops()
	tw.tween_property(_title, "offset_top", 68.0, 0.5)
	tw.tween_property(_title, "offset_top", 64.0, 0.5)

	# Buttons
	buttons.add_theme_constant_override("separation", 12)
	buttons.set_anchors_preset(Control.PRESET_CENTER)
	buttons.offset_left = -170
	buttons.offset_right = 170
	buttons.offset_top = -100
	buttons.offset_bottom = 130
	UiStyle.style_button(start_button, "green", 32)
	UiStyle.style_button(options_button, "wood", 32)
	UiStyle.style_button(quit_button, "red", 32)
	start_button.text = "PLAY"
	options_button.text = "OPTIONS"
	quit_button.text = "QUIT"

	# Saved game? Then CONTINUE goes on top and PLAY becomes NEW GAME
	if RunState.has_save():
		continue_button = UiStyle.button("CONTINUE", "green", 32)
		continue_button.pressed.connect(_on_continue_pressed)
		buttons.add_child(continue_button)
		buttons.move_child(continue_button, 0)
		UiStyle.style_button(start_button, "blue", 32)
		start_button.text = "NEW GAME"
		buttons.offset_top = -120
		buttons.offset_bottom = 190

	# Controls hint on the dirt
	var hint := UiStyle.label("A/D MOVE   W JUMP   SPACE/CLICK SHOOT (SHOOT DOWN TO FLY)   ESC PAUSE   F11 FULLSCREEN", 16, UiStyle.TEXT)
	hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	hint.offset_top = -48
	hint.offset_bottom = -16
	add_child(hint)


func _on_start_pressed() -> void:
	RunState.start_new_game(get_tree())  # level 1, 0 coins, no upgrades or powers


func _on_continue_pressed() -> void:
	RunState.continue_game(get_tree())


func _on_options_pressed() -> void:
	buttons.visible = false
	_options_panel.visible = true
	UiStyle.pop_in(_options_panel)


func _on_quit_pressed() -> void:
	get_tree().quit()


# ---------- Options: Music / SFX volume (saved between launches) ----------

func _build_options_panel() -> void:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# IGNORE = this invisible full-screen layer must not catch clicks meant for the menu buttons
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	_options_panel = UiStyle.panel("panel", 6, 3)
	_options_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_options_panel.visible = false
	center.add_child(_options_panel)

	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(400, 0)
	column.add_theme_constant_override("separation", 12)
	_options_panel.add_child(column)
	column.add_child(UiStyle.ink("OPTIONS", 32, UiStyle.INK, true))

	_add_volume_slider(column, "Music")
	_add_volume_slider(column, "SFX")

	var fullscreen := UiStyle.button("", "blue", 24)
	var update_text := func() -> void:
		fullscreen.text = "FULLSCREEN: " + ("ON" if Display.is_fullscreen(get_tree().root) else "OFF")
	update_text.call()
	fullscreen.pressed.connect(func() -> void:
		Display.toggle_fullscreen(get_tree().root)
		update_text.call())
	column.add_child(fullscreen)
	column.add_child(UiStyle.ink("F11 also toggles it", 16, UiStyle.INK_SOFT))

	var back := UiStyle.button("BACK", "wood", 32)
	back.pressed.connect(_on_back_pressed)
	column.add_child(back)


func _add_volume_slider(column: VBoxContainer, bus_name: String) -> void:
	var bus := AudioServer.get_bus_index(bus_name)
	if bus == -1:
		return

	var label := UiStyle.ink(bus_name.to_upper() + " VOLUME", 16, UiStyle.INK, true)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	column.add_child(label)

	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.custom_minimum_size = Vector2(0, 32)
	# Pixel bar as the track, the blue boost gem as the handle
	var track := UiStyle.box("bar_frame", 2, 0, 0)
	track.content_margin_top = 4 * UiStyle.PX
	track.content_margin_bottom = 4 * UiStyle.PX
	var fill := UiStyle.box("bar_fill", 1, 0, 0)
	fill.modulate_color = UiStyle.SKY
	slider.add_theme_stylebox_override("slider", track)
	slider.add_theme_stylebox_override("grabber_area", fill)
	slider.add_theme_stylebox_override("grabber_area_highlight", fill)
	slider.add_theme_icon_override("grabber", UiStyle.piece("pip_on"))
	slider.add_theme_icon_override("grabber_highlight", UiStyle.piece("pip_on"))
	slider.value = 0.0 if AudioServer.is_bus_mute(bus) else db_to_linear(AudioServer.get_bus_volume_db(bus))
	slider.value_changed.connect(func(v: float) -> void: _set_bus_volume(bus, v))
	column.add_child(slider)


func _set_bus_volume(bus: int, linear: float) -> void:
	AudioServer.set_bus_mute(bus, linear <= 0.0)
	AudioServer.set_bus_volume_db(bus, linear_to_db(max(linear, 0.0001)))


func _on_back_pressed() -> void:
	_save_settings()
	_options_panel.visible = false
	buttons.visible = true
	options_button.grab_focus()


func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)  # keep the fullscreen setting that lives in the same file
	for bus_name in ["Music", "SFX"]:
		var bus := AudioServer.get_bus_index(bus_name)
		if bus != -1:
			var linear: float = 0.0 if AudioServer.is_bus_mute(bus) else db_to_linear(AudioServer.get_bus_volume_db(bus))
			cfg.set_value("audio", bus_name, linear)
	cfg.save(SETTINGS_PATH)


func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	for bus_name in ["Music", "SFX"]:
		var bus := AudioServer.get_bus_index(bus_name)
		if bus != -1 and cfg.has_section_key("audio", bus_name):
			_set_bus_volume(bus, cfg.get_value("audio", bus_name))
