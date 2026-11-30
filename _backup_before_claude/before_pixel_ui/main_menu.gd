extends Control

const RunState = preload("res://scripts/run_state.gd")
const Wallet = preload("res://scripts/wallet.gd")
const UiStyle = preload("res://scripts/ui_style.gd")
const SETTINGS_PATH := "user://settings.cfg"

@onready var buttons: VBoxContainer = $VBoxContainer
@onready var start_button: Button = $VBoxContainer/Start
@onready var options_button: Button = $VBoxContainer/Options
@onready var quit_button: Button = $VBoxContainer/Quit

var _options_panel: PanelContainer
var _title: Label


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Engine.time_scale = 1.0
	get_tree().paused = false
	_load_settings()
	_build_look()
	_build_options_panel()
	start_button.grab_focus()  # lets you use keyboard/controller in the menu


func _build_look() -> void:
	# Night sky + grass instead of the flat blue rectangle
	$ColorRect.visible = false
	var bg := Control.new()
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	move_child(bg, 0)
	UiStyle.background(bg, true)

	# Title
	_title = UiStyle.label("PLATFORM SHOOTER", 64, UiStyle.ACCENT, true)
	_title.add_theme_constant_override("outline_size", 14)
	_title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	_title.add_theme_constant_override("shadow_offset_y", 6)
	_title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_title.offset_left = -500
	_title.offset_right = 500
	_title.offset_top = 56
	add_child(_title)
	var tagline := UiStyle.label("5 levels.  Random powers.  One gun.", 20, UiStyle.SOFT)
	tagline.set_anchors_preset(Control.PRESET_CENTER_TOP)
	tagline.offset_left = -500
	tagline.offset_right = 500
	tagline.offset_top = 140
	add_child(tagline)
	var tw := _title.create_tween().set_loops()
	tw.tween_property(_title, "offset_top", 64.0, 1.2).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_title, "offset_top", 56.0, 1.2).set_trans(Tween.TRANS_SINE)

	# Buttons
	buttons.add_theme_constant_override("separation", 16)
	buttons.custom_minimum_size = Vector2(340, 0)
	buttons.set_anchors_preset(Control.PRESET_CENTER)
	buttons.offset_left = -170
	buttons.offset_right = 170
	buttons.offset_top = -40
	buttons.offset_bottom = 170
	UiStyle.style_button(start_button, UiStyle.GOOD, 30)
	UiStyle.style_button(options_button, UiStyle.SHIELD, 30)
	UiStyle.style_button(quit_button, UiStyle.BAD, 30)
	start_button.text = "Play"

	# Coins top-left
	var badge := UiStyle.coin_badge(Wallet.get_coins(), 26)
	badge.position = Vector2(20, 18)
	add_child(badge)

	# Controls hint on the grass
	var hint := UiStyle.label("A/D move   Space jump   Click shoot (shoot down to fly!)   Esc pause", 14, Color.WHITE)
	hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	hint.offset_top = -100
	hint.offset_bottom = -76
	add_child(hint)

	UiStyle.pop_in(buttons, 0.1)


func _on_start_pressed() -> void:
	RunState.new_run()  # new game: level 1, no upgrades or powers (your coins stay)
	get_tree().change_scene_to_file(RunState.LEVELS[0])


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
	center.offset_top = 80
	# IGNORE = this invisible full-screen layer must not catch clicks meant for the menu buttons
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	_options_panel = UiStyle.panel(UiStyle.SHIELD)
	_options_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_options_panel.visible = false
	center.add_child(_options_panel)

	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(460, 0)
	column.add_theme_constant_override("separation", 14)
	_options_panel.add_child(column)
	column.add_child(UiStyle.label("OPTIONS", 32, UiStyle.SHIELD, true))

	_add_volume_slider(column, "Music")
	_add_volume_slider(column, "SFX")

	var back := UiStyle.button("Back", UiStyle.SHIELD, 26)
	back.pressed.connect(_on_back_pressed)
	column.add_child(back)


func _add_volume_slider(column: VBoxContainer, bus_name: String) -> void:
	var bus := AudioServer.get_bus_index(bus_name)
	if bus == -1:
		return

	var label := UiStyle.label(bus_name + " volume", 20, UiStyle.TEXT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	column.add_child(label)

	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.custom_minimum_size = Vector2(0, 32)
	var track := UiStyle.box(UiStyle.SOFT.darkened(0.4), UiStyle.PANEL_LIGHT, 2, 6)
	track.set_content_margin_all(4)
	track.shadow_size = 0
	var fill := UiStyle.box(UiStyle.SHIELD, UiStyle.SHIELD.darkened(0.2), 2, 6)
	fill.set_content_margin_all(4)
	fill.shadow_size = 0
	slider.add_theme_stylebox_override("slider", track)
	slider.add_theme_stylebox_override("grabber_area", fill)
	slider.add_theme_stylebox_override("grabber_area_highlight", fill)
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
