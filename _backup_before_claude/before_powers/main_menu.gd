extends Control

const RunState = preload("res://scripts/run_state.gd")
const Wallet = preload("res://scripts/wallet.gd")
const SETTINGS_PATH := "user://settings.cfg"

@onready var buttons: VBoxContainer = $VBoxContainer

var _options_panel: VBoxContainer


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Engine.time_scale = 1.0
	get_tree().paused = false
	_load_settings()
	_build_options_panel()
	$VBoxContainer/Start.grab_focus()  # lets you use keyboard/controller in the menu

	# Show how much money you have
	var coins := Label.new()
	coins.text = "Coins: %d" % Wallet.get_coins()
	coins.position = Vector2(24, 16)
	coins.add_theme_font_override("font", load("res://assets/fonts/PixelOperator8.ttf"))
	coins.add_theme_font_size_override("font_size", 32)
	coins.add_theme_color_override("font_color", Color(1, 0.85, 0.2))
	coins.add_theme_color_override("font_outline_color", Color.BLACK)
	coins.add_theme_constant_override("outline_size", 8)
	add_child(coins)


func _on_start_pressed() -> void:
	RunState.new_run()  # new game: level 1, no upgrades (your coins stay)
	get_tree().change_scene_to_file(RunState.LEVELS[0])


func _on_options_pressed() -> void:
	buttons.visible = false
	_options_panel.visible = true


func _on_quit_pressed() -> void:
	get_tree().quit()


# ---------- Options: Music / SFX volume (saved between launches) ----------

func _build_options_panel() -> void:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# IGNORE = this invisible full-screen layer must not catch clicks meant for the menu buttons
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	_options_panel = VBoxContainer.new()
	_options_panel.visible = false
	_options_panel.custom_minimum_size = Vector2(500, 0)
	_options_panel.add_theme_constant_override("separation", 20)
	center.add_child(_options_panel)

	_add_volume_slider("Music")
	_add_volume_slider("SFX")

	var back := Button.new()
	back.text = "Back"
	back.add_theme_font_size_override("font_size", 40)
	back.add_theme_stylebox_override("normal", $VBoxContainer/Start.get_theme_stylebox("normal"))
	back.add_theme_stylebox_override("hover", $VBoxContainer/Start.get_theme_stylebox("hover"))
	back.pressed.connect(_on_back_pressed)
	_options_panel.add_child(back)


func _add_volume_slider(bus_name: String) -> void:
	var bus := AudioServer.get_bus_index(bus_name)
	if bus == -1:
		return

	var label := Label.new()
	label.text = bus_name + " volume"
	label.add_theme_font_size_override("font_size", 32)
	_options_panel.add_child(label)

	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.custom_minimum_size = Vector2(0, 32)
	slider.value = 0.0 if AudioServer.is_bus_mute(bus) else db_to_linear(AudioServer.get_bus_volume_db(bus))
	slider.value_changed.connect(func(v: float) -> void: _set_bus_volume(bus, v))
	_options_panel.add_child(slider)


func _set_bus_volume(bus: int, linear: float) -> void:
	AudioServer.set_bus_mute(bus, linear <= 0.0)
	AudioServer.set_bus_volume_db(bus, linear_to_db(max(linear, 0.0001)))


func _on_back_pressed() -> void:
	_save_settings()
	_options_panel.visible = false
	buttons.visible = true
	$VBoxContainer/Options.grab_focus()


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
