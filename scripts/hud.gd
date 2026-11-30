extends CanvasLayer
## In-game display:
##   top-left:   health, coins (banked + carried), air boosts, shop items
##   top-middle: level number
##   top-right:  powers picked this run
##   bottom:     bullets (the next one fills up while it reloads)

const Wallet = preload("res://scripts/wallet.gd")
const RunState = preload("res://scripts/run_state.gd")
const Powers = preload("res://scripts/powers.gd")
const UiStyle = preload("res://scripts/ui_style.gd")
const BULLET_TEXTURE := preload("res://assets/sprites/Bullet.png")
const AMMO_ICON_SCALE := UiStyle.PX  # bullet sprite is 4x8 pixels when standing up
const AMMO_EMPTY_TINT := Color(0.14, 0.11, 0.1, 0.85)

@onready var health_bar: ProgressBar = $Control/HealthBar
@onready var ammo_bar: ProgressBar = $Control/AmmoBar
@onready var dev_menu_button: MenuButton = $Control/DevMenuButton

var player: Node = null
var gun: Node = null
var health_label: Label
var coin_label: Label
var carried_label: Label
var boost_pips: HBoxContainer
var items_row: HBoxContainer
var _health_fill: StyleBoxTexture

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
	# The level scene is our parent (HUD is placed inside each level).
	# This also resets the coins you're carrying, so dying loses them.
	RunState.begin_level_attempt(get_parent().scene_file_path)

	# The HUD only displays things, so let mouse clicks pass through it to the game
	# (otherwise the full-screen Control eats every click and the gun can't shoot)
	$Control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	health_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ammo_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_build_status_panel()
	_build_level_badge()
	_build_powers_list()
	_create_ammo_display()

	# Setup Player & Gun
	player = get_tree().get_first_node_in_group("player")
	if player:
		_on_player_health_changed(player.max_health, player.max_health)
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
	dev_menu_button.position = Vector2(16, 210)

	var popup: PopupMenu = dev_menu_button.get_popup()
	popup.hide_on_checkable_item_selection = false
	popup.id_pressed.connect(_on_dev_menu_item_pressed)
	popup.about_to_popup.connect(_on_dev_menu_opened)
	popup.popup_hide.connect(_on_dev_menu_closed)

	sync_dev_menu_checkboxes()


# ---------------- Building the HUD ----------------

func _row(parent: Control, separation: int = 8) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", separation)
	parent.add_child(row)
	return row


func _slot_box() -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = UiStyle.piece("slot")
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		s.set_texture_margin(side, 3 * UiStyle.PX)
		s.set_content_margin(side, 2 * UiStyle.PX)
	return s


func _build_status_panel() -> void:
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 12)  # room for the text outlines
	column.position = Vector2(16, 12)
	$Control.add_child(column)

	# Health: heart + pixel bar with the numbers on it
	var health_row := _row(column, 6)
	var heart := UiStyle.piece_rect("heart")
	heart.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	health_row.add_child(heart)
	var frame := PanelContainer.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame_box := UiStyle.box("bar_frame", 2, -1, -1)
	frame.add_theme_stylebox_override("panel", frame_box)
	health_row.add_child(frame)
	health_bar.reparent(frame)
	health_bar.custom_minimum_size = Vector2(240, 24)
	health_bar.show_percentage = false
	health_bar.add_theme_stylebox_override("background", StyleBoxEmpty.new())
	_health_fill = UiStyle.box("bar_fill", 1, 0, 0)
	_health_fill.modulate_color = UiStyle.GOOD
	health_bar.add_theme_stylebox_override("fill", _health_fill)
	health_label = UiStyle.label("", 16)
	health_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	health_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	health_bar.add_child(health_label)

	# Coins: banked (gold) and carried this level (green, lost if you die)
	var coin_row := _row(column, 8)
	coin_row.add_child(UiStyle.coin_icon(2))
	coin_label = UiStyle.label("", 24, UiStyle.GOLD)
	coin_label.custom_minimum_size.y = 32  # outline + shadow are drawn outside the text
	coin_row.add_child(coin_label)
	carried_label = UiStyle.label("", 16, UiStyle.GOOD)
	carried_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	coin_row.add_child(carried_label)
	_update_coin_label()

	# Air boosts as blue gems
	boost_pips = _row(column, 4)

	# Shop items (Second Chance, Bubble Shield), only shown when you have some
	items_row = _row(column, 8)


func _build_level_badge() -> void:
	var strip := CenterContainer.new()
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.set_anchors_preset(Control.PRESET_TOP_WIDE)
	strip.offset_top = 12
	strip.offset_bottom = 70
	$Control.add_child(strip)
	var plank_sign := PanelContainer.new()
	plank_sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var plank := StyleBoxTexture.new()
	plank.texture = UiStyle.piece("plank")
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		plank.set_texture_margin(side, 4 * UiStyle.PX)
	plank.set_content_margin(SIDE_LEFT, 6 * UiStyle.PX)
	plank.set_content_margin(SIDE_RIGHT, 6 * UiStyle.PX)
	plank.set_content_margin(SIDE_TOP, 2 * UiStyle.PX)
	plank.set_content_margin(SIDE_BOTTOM, 3 * UiStyle.PX)
	plank_sign.add_theme_stylebox_override("panel", plank)
	strip.add_child(plank_sign)
	plank_sign.add_child(UiStyle.label("LEVEL %d/%d" % [RunState.level_number(), RunState.level_count()], 32))


func _build_powers_list() -> void:
	if RunState.powers.is_empty():
		return
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 4)
	row.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	row.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	row.offset_left = -400
	row.offset_right = -16
	row.offset_top = 12
	$Control.add_child(row)
	for id in RunState.powers:
		var slot := PanelContainer.new()
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_theme_stylebox_override("panel", _slot_box())
		slot.add_child(UiStyle.icon(id, 2))
		row.add_child(slot)


# ---------------- Updates ----------------

func on_coin_collected(_value: int) -> void:
	_update_coin_label()
	# Little "pop" so you notice the number going up
	_pop(carried_label)


func _update_coin_label() -> void:
	coin_label.text = str(Wallet.get_coins())
	carried_label.text = "+%d" % RunState.pending_coins if RunState.pending_coins > 0 else ""


func _on_items_changed(extra_lives: int, shields: int) -> void:
	for child in items_row.get_children():
		items_row.remove_child(child)
		child.queue_free()
	for entry in [["extra_life", extra_lives], ["shield", shields]]:
		if int(entry[1]) <= 0:
			continue
		items_row.add_child(UiStyle.icon(str(entry[0]), 2))
		var count := UiStyle.label("x%d" % int(entry[1]), 16)
		count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		items_row.add_child(count)


func _on_air_boosts_changed(boosts_left: int, max_boosts: int) -> void:
	if boost_pips.get_child_count() != max_boosts:
		for child in boost_pips.get_children():
			boost_pips.remove_child(child)
			child.queue_free()
		for i in max_boosts:
			boost_pips.add_child(UiStyle.piece_rect("pip_on"))
	for i in max_boosts:
		var pip := boost_pips.get_child(i) as TextureRect
		pip.texture = UiStyle.piece("pip_on" if i < boosts_left else "pip_off")


func _on_player_health_changed(current_health: int, max_health: int) -> void:
	health_bar.max_value = max_health
	health_bar.value = current_health
	health_label.text = "%d / %d" % [current_health, max_health]
	var ratio := float(current_health) / maxf(1.0, float(max_health))
	# Green, then yellow, then red as you lose health (flat colors from the tileset)
	if ratio > 0.6:
		_health_fill.modulate_color = Color("4dbd27")
	elif ratio > 0.3:
		_health_fill.modulate_color = Color("ffd233")
	else:
		_health_fill.modulate_color = Color("dd3013")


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

	# Full-width strip at the bottom that centers a panel with the bullets in it
	var strip := CenterContainer.new()
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	strip.offset_top = -90
	strip.offset_bottom = -14
	$Control.add_child(strip)

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 16)
	strip.add_child(row)

	ammo_row = HBoxContainer.new()
	ammo_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ammo_row.add_theme_constant_override("separation", 4)
	row.add_child(ammo_row)

	ammo_label = UiStyle.label("", 32)
	ammo_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ammo_label.custom_minimum_size = Vector2(90, 0)
	ammo_label.pivot_offset = Vector2(45, 20)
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
	node.pivot_offset = node.size / 2.0
	node.scale = Vector2(1.25, 1.25)
	create_tween().tween_property(node, "scale", Vector2.ONE, 0.15)
