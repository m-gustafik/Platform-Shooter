extends CanvasLayer

const Wallet = preload("res://scripts/wallet.gd")
const RunState = preload("res://scripts/run_state.gd")
const BULLET_TEXTURE := preload("res://assets/sprites/Bullet.png")
const AMMO_ICON_SCALE := 5            # bullet sprite is 4x8 pixels when standing up
const AMMO_EMPTY_TINT := Color(0.22, 0.22, 0.28, 0.85)

@onready var health_bar: ProgressBar = $Control/HealthBar
@onready var ammo_bar: ProgressBar = $Control/AmmoBar
@onready var dev_menu_button: MenuButton = $Control/DevMenuButton

var player: Node = null
var gun: Node = null
var coin_label: Label
var boost_label: Label
var items_label: Label

# Bullet row at the bottom middle of the screen
var ammo_row: HBoxContainer
var ammo_label: Label
var ammo_icons: Array[TextureProgressBar] = []
var _bullet_icon_texture: Texture2D
var _last_ammo: int = -1

# Match these IDs to the ones set in the Inspector
enum DevMenuItems {
	GOD_MODE = 0,
	INFINITE_AMMO = 1,
	FLYING_MODE = 2,
	HEAL_PLAYER = 3,
	RELOAD_SCENE = 4
}


func _ready() -> void:
	add_to_group("coin_listeners")
	# The level scene is our parent (HUD is placed inside each level)
	# (also resets the coins you're carrying, so dying loses them)
	RunState.begin_level_attempt(get_parent().scene_file_path)
	_create_ammo_display()

	# The HUD only displays things, so let mouse clicks pass through it to the game
	# (otherwise the full-screen Control eats every click and the gun can't shoot)
	$Control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	health_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ammo_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_create_coin_label()

	# Setup Player & Gun
	player = get_tree().get_first_node_in_group("player")
	if player:
		health_bar.max_value = player.max_health
		health_bar.value = player.max_health
		player.health_changed.connect(_on_player_health_changed)
		if player.has_signal("air_boosts_changed"):
			player.air_boosts_changed.connect(_on_air_boosts_changed)
			_on_air_boosts_changed(player.max_air_boosts, player.max_air_boosts)
		if player.has_signal("items_changed"):
			player.items_changed.connect(_on_items_changed)

		gun = player.get_node_or_null("GunPivot")
		if gun:
			gun.ammo_changed.connect(_on_ammo_changed)
			_on_ammo_changed(gun.max_ammo, gun.max_ammo)

	# Setup Dev Menu
	dev_menu_button.visible = DevMode.is_dev_mode_enabled
	DevMode.dev_mode_toggled.connect(_on_dev_mode_toggled)

	var popup: PopupMenu = dev_menu_button.get_popup()
	popup.hide_on_checkable_item_selection = false
	popup.id_pressed.connect(_on_dev_menu_item_pressed)
	popup.about_to_popup.connect(_on_dev_menu_opened)
	popup.popup_hide.connect(_on_dev_menu_closed)

	sync_dev_menu_checkboxes()


func _create_coin_label() -> void:
	coin_label = Label.new()
	coin_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coin_label.position = Vector2(16, 48)
	coin_label.add_theme_font_override("font", load("res://assets/fonts/PixelOperator8.ttf"))
	coin_label.add_theme_font_size_override("font_size", 24)
	coin_label.add_theme_color_override("font_outline_color", Color.BLACK)
	coin_label.add_theme_constant_override("outline_size", 6)
	$Control.add_child(coin_label)
	_update_coin_label()

	# Same style, just below: how many recoil boosts you have left in the air
	boost_label = coin_label.duplicate()
	boost_label.position = Vector2(16, 80)
	$Control.add_child(boost_label)

	# Shop items you own (Second Chance lives, Bubble Shield), empty when you have none
	items_label = coin_label.duplicate()
	items_label.position = Vector2(16, 112)
	items_label.text = ""
	items_label.add_theme_color_override("font_color", Color(0.6, 0.9, 1.0))
	$Control.add_child(items_label)

	# Level number at the top middle
	var level_label := Label.new()
	coin_label_style(level_label)
	level_label.text = "LEVEL %d / %d" % [RunState.level_number(), RunState.level_count()]
	level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	level_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	level_label.offset_left = -200
	level_label.offset_right = 200
	level_label.offset_top = 14
	$Control.add_child(level_label)


func on_coin_collected(_value: int) -> void:
	_update_coin_label()
	# Little "pop" so you notice the number going up
	coin_label.scale = Vector2(1.2, 1.2)
	create_tween().tween_property(coin_label, "scale", Vector2.ONE, 0.15)


func _update_coin_label() -> void:
	# Bank = saved coins. +N = carried this level (only kept if you reach the finish)
	coin_label.text = "Coins: %d  +%d" % [Wallet.get_coins(), RunState.pending_coins]


func _on_items_changed(extra_lives: int, shields: int) -> void:
	var parts: PackedStringArray = []
	if extra_lives > 0:
		parts.append("Lives: %d" % extra_lives)
	if shields > 0:
		parts.append("Shield: %d" % shields)
	items_label.text = "   ".join(parts)


func _on_air_boosts_changed(boosts_left: int, max_boosts: int) -> void:
	boost_label.text = "Boosts: %d/%d" % [boosts_left, max_boosts]
	boost_label.modulate = Color.WHITE if boosts_left > 0 else Color(0.6, 0.7, 1.0)


func _on_dev_menu_opened() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _on_dev_menu_closed() -> void:
	# Don't hide the mouse if the pause menu is open
	if not get_tree().paused:
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


func _set_checked(id: int, value: bool) -> void:
	var popup: PopupMenu = dev_menu_button.get_popup()
	var idx: int = popup.get_item_index(id)
	if idx != -1:
		popup.set_item_checked(idx, value)


func sync_dev_menu_checkboxes() -> void:
	_set_checked(DevMenuItems.GOD_MODE, DevMode.god_mode)
	_set_checked(DevMenuItems.INFINITE_AMMO, DevMode.infinite_ammo)
	_set_checked(DevMenuItems.FLYING_MODE, DevMode.flying_mode)


func _on_dev_mode_toggled(enabled: bool) -> void:
	dev_menu_button.visible = enabled
	# DevMode turns the cheats off itself; just update the checkmarks
	sync_dev_menu_checkboxes()


func _on_dev_menu_item_pressed(id: int) -> void:
	match id:
		DevMenuItems.GOD_MODE:
			DevMode.god_mode = !DevMode.god_mode
			print("God_mode: ", DevMode.god_mode)

		DevMenuItems.INFINITE_AMMO:
			DevMode.infinite_ammo = !DevMode.infinite_ammo
			print("Infinite_ammo: ", DevMode.infinite_ammo)

		DevMenuItems.FLYING_MODE:
			DevMode.flying_mode = !DevMode.flying_mode
			print("Fly_mode: ", DevMode.flying_mode)

		DevMenuItems.HEAL_PLAYER:
			if player and player.has_method("heal"):
				player.heal(player.max_health)
				print("DevHealed_player")

		DevMenuItems.RELOAD_SCENE:
			Engine.time_scale = 1.0
			get_tree().reload_current_scene()
			print("DevReloaded_scene")

	sync_dev_menu_checkboxes()


# ---------------- Ammo display ----------------

func _create_ammo_display() -> void:
	ammo_bar.visible = false  # replaced by the bullet row (node kept so nothing else breaks)

	# Stand the bullet sprite upright: cut out the bullet, rotate it to point up
	var img := BULLET_TEXTURE.get_image().get_region(Rect2i(0, 2, 8, 4))
	img.rotate_90(COUNTERCLOCKWISE)
	_bullet_icon_texture = ImageTexture.create_from_image(img)

	# Full-width strip at the bottom that centers whatever is inside it
	var strip := CenterContainer.new()
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	strip.offset_top = -80
	strip.offset_bottom = -16
	$Control.add_child(strip)

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 16)
	strip.add_child(row)

	ammo_row = HBoxContainer.new()
	ammo_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ammo_row.add_theme_constant_override("separation", 6)
	row.add_child(ammo_row)

	ammo_label = coin_label_style(Label.new())
	ammo_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ammo_label.custom_minimum_size = Vector2(110, 0)
	ammo_label.pivot_offset = Vector2(20, 20)
	row.add_child(ammo_label)


func _rebuild_ammo_icons(count: int) -> void:
	for icon in ammo_icons:
		icon.queue_free()
	ammo_icons.clear()
	for i in count:
		var icon := TextureProgressBar.new()
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.texture_under = _bullet_icon_texture
		icon.texture_progress = _bullet_icon_texture
		icon.tint_under = AMMO_EMPTY_TINT
		icon.fill_mode = TextureProgressBar.FILL_BOTTOM_TO_TOP
		icon.nine_patch_stretch = true
		icon.custom_minimum_size = Vector2(4, 8) * AMMO_ICON_SCALE
		icon.min_value = 0.0
		icon.max_value = 1.0
		icon.step = 0.0
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.pivot_offset = icon.custom_minimum_size / 2.0
		ammo_row.add_child(icon)
		ammo_icons.append(icon)


func _process(_delta: float) -> void:
	if gun == null or not is_instance_valid(gun):
		return
	var current: int = gun.current_ammo
	var max_ammo: int = gun.max_ammo
	if ammo_icons.size() != max_ammo:
		_rebuild_ammo_icons(max_ammo)

	# The next bullet to come back fills up from dark to bright as it regenerates
	var regen_progress := clampf(gun.regen_timer / gun.regen_time, 0.0, 1.0) if gun.regen_time > 0.0 else 0.0
	for i in max_ammo:
		if i < current:
			ammo_icons[i].value = 1.0
		elif i == current:
			ammo_icons[i].value = regen_progress
		else:
			ammo_icons[i].value = 0.0

	if DevMode.infinite_ammo:
		ammo_label.text = "INF"
		ammo_label.modulate = Color(0.6, 1.0, 0.6)
	else:
		ammo_label.text = "%d/%d" % [current, max_ammo]
		ammo_label.modulate = Color(1.0, 0.35, 0.35) if current == 0 else Color.WHITE


func _on_ammo_changed(current_ammo: int, max_ammo: int) -> void:
	if ammo_icons.size() != max_ammo:
		_rebuild_ammo_icons(max_ammo)
	if _last_ammo != -1 and current_ammo != _last_ammo:
		_pop(ammo_label)
		# Bounce the bullet that was just fired or just finished loading
		var index := mini(current_ammo, _last_ammo)
		if index < ammo_icons.size():
			_pop(ammo_icons[index])
	_last_ammo = current_ammo


func _pop(node: Control) -> void:
	node.scale = Vector2(1.25, 1.25)
	create_tween().tween_property(node, "scale", Vector2.ONE, 0.15)


func coin_label_style(label: Label) -> Label:
	# Same pixel font + outline as the coin counter
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", load("res://assets/fonts/PixelOperator8.ttf"))
	label.add_theme_font_size_override("font_size", 32)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 8)
	return label


func _on_player_health_changed(current_health: int, max_health: int) -> void:
	health_bar.max_value = max_health
	health_bar.value = current_health
