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
const HEART_TEXTURE := preload("res://assets/sprites/Heal_placeholder.png")
const AMMO_ICON_SCALE := 5            # bullet sprite is 4x8 pixels when standing up
const AMMO_EMPTY_TINT := Color(0.22, 0.22, 0.28, 0.85)
const HUD_PANEL := Color(0.05, 0.07, 0.13, 0.72)

@onready var health_bar: ProgressBar = $Control/HealthBar
@onready var ammo_bar: ProgressBar = $Control/AmmoBar
@onready var dev_menu_button: MenuButton = $Control/DevMenuButton

var player: Node = null
var gun: Node = null
var health_label: Label
var coin_label: Label
var carried_label: Label
var boost_pips: HBoxContainer
var items_label: Label
var _health_fill: StyleBoxFlat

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

func _hud_panel(border: Color) -> PanelContainer:
	var p := UiStyle.panel(border)
	var style := UiStyle.box(border, HUD_PANEL, 2, 10)
	style.set_content_margin_all(10)
	p.add_theme_stylebox_override("panel", style)
	return p


func _icon(texture: Texture2D, px: int) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = texture
	icon.custom_minimum_size = Vector2(px, px)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon


func _row(parent: Control, separation: int = 8) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_BEGIN
	row.add_theme_constant_override("separation", separation)
	parent.add_child(row)
	return row


func _build_status_panel() -> void:
	var panel := _hud_panel(Color(1, 1, 1, 0.25))
	panel.position = Vector2(14, 12)
	$Control.add_child(panel)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 6)
	panel.add_child(column)

	# Health: heart + bar with the numbers on it
	var health_row := _row(column)
	health_row.add_child(_icon(HEART_TEXTURE, 24))
	health_bar.reparent(health_row)
	health_bar.custom_minimum_size = Vector2(230, 24)
	health_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	health_bar.show_percentage = false
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(0.1, 0.03, 0.05, 0.9)
	bar_bg.border_color = Color(0, 0, 0, 0.8)
	bar_bg.set_border_width_all(2)
	bar_bg.set_corner_radius_all(6)
	_health_fill = StyleBoxFlat.new()
	_health_fill.bg_color = UiStyle.GOOD
	_health_fill.set_corner_radius_all(6)
	_health_fill.border_color = Color(1, 1, 1, 0.25)
	_health_fill.border_width_top = 3  # shiny top edge
	health_bar.add_theme_stylebox_override("background", bar_bg)
	health_bar.add_theme_stylebox_override("fill", _health_fill)
	health_label = UiStyle.label("", 14, Color.WHITE, true)
	health_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	health_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	health_bar.add_child(health_label)

	# Coins: banked (gold) and carried this level (green, lost if you die)
	var coin_row := _row(column)
	coin_row.add_child(UiStyle.coin_icon(24))
	coin_label = UiStyle.label("", 22, UiStyle.ACCENT, true)
	coin_row.add_child(coin_label)
	carried_label = UiStyle.label("", 18, UiStyle.GOOD, true)
	carried_label.tooltip_text = "Carried: only kept if you reach the finish"
	coin_row.add_child(carried_label)
	_update_coin_label()

	# Air boosts as little pips
	var boost_row := _row(column, 6)
	var boost_title := UiStyle.label("BOOST", 13, UiStyle.SHIELD, true)
	boost_title.custom_minimum_size = Vector2(56, 0)
	boost_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	boost_row.add_child(boost_title)
	boost_pips = _row(boost_row, 4)
	boost_pips.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	# Shop items (Second Chance lives, shields), hidden when you have none
	items_label = UiStyle.label("", 14, UiStyle.SHIELD, true)
	items_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	items_label.visible = false
	column.add_child(items_label)


func _build_level_badge() -> void:
	var strip := CenterContainer.new()
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.set_anchors_preset(Control.PRESET_TOP_WIDE)
	strip.offset_top = 12
	strip.offset_bottom = 60
	$Control.add_child(strip)
	var badge := _hud_panel(UiStyle.ACCENT.darkened(0.2))
	strip.add_child(badge)
	badge.add_child(UiStyle.label("LEVEL %d / %d" % [RunState.level_number(), RunState.level_count()], 20, UiStyle.ACCENT, true))


func _build_powers_list() -> void:
	if RunState.powers.is_empty():
		return
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.alignment = BoxContainer.ALIGNMENT_BEGIN
	column.add_theme_constant_override("separation", 4)
	column.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	column.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	column.offset_left = -260
	column.offset_right = -14
	column.offset_top = 12
	$Control.add_child(column)
	for id in RunState.powers:
		var p := Powers.by_id(id)
		if p.is_empty():
			continue
		var color := UiStyle.rarity_color(p.rarity)
		var tag := _hud_panel(color)
		tag.size_flags_horizontal = Control.SIZE_SHRINK_END
		var style: StyleBoxFlat = tag.get_theme_stylebox("panel")
		style.content_margin_top = 4
		style.content_margin_bottom = 4
		tag.add_child(UiStyle.label("%s  %s" % [p.icon, p.name], 13, color, true))
		column.add_child(tag)


# ---------------- Updates ----------------

func on_coin_collected(_value: int) -> void:
	_update_coin_label()
	# Little "pop" so you notice the number going up
	_pop(carried_label)


func _update_coin_label() -> void:
	coin_label.text = str(Wallet.get_coins())
	carried_label.text = "+%d" % RunState.pending_coins if RunState.pending_coins > 0 else ""


func _on_items_changed(extra_lives: int, shields: int) -> void:
	var parts: PackedStringArray = []
	if extra_lives > 0:
		parts.append("1UP x%d" % extra_lives)
	if shields > 0:
		parts.append("SHIELD x%d" % shields)
	items_label.text = "   ".join(parts)
	items_label.visible = not parts.is_empty()


func _on_air_boosts_changed(boosts_left: int, max_boosts: int) -> void:
	if boost_pips.get_child_count() != max_boosts:
		for child in boost_pips.get_children():
			boost_pips.remove_child(child)
			child.queue_free()
		for i in max_boosts:
			var pip := Panel.new()
			pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pip.custom_minimum_size = Vector2(16, 12)
			boost_pips.add_child(pip)
	for i in max_boosts:
		var pip := boost_pips.get_child(i) as Panel
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(3)
		style.bg_color = UiStyle.SHIELD if i < boosts_left else Color(0.15, 0.18, 0.28)
		style.border_color = Color(0, 0, 0, 0.7)
		style.set_border_width_all(1)
		pip.add_theme_stylebox_override("panel", style)


func _on_player_health_changed(current_health: int, max_health: int) -> void:
	health_bar.max_value = max_health
	health_bar.value = current_health
	health_label.text = "%d / %d" % [current_health, max_health]
	var ratio := float(current_health) / maxf(1.0, float(max_health))
	# Green -> yellow -> red as you lose health
	if ratio > 0.5:
		_health_fill.bg_color = Color(1.0, 0.85, 0.25).lerp(UiStyle.GOOD, (ratio - 0.5) * 2.0)
	else:
		_health_fill.bg_color = UiStyle.BAD.lerp(Color(1.0, 0.85, 0.25), ratio * 2.0)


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

	var panel := _hud_panel(Color(1, 1, 1, 0.25))
	strip.add_child(panel)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 16)
	panel.add_child(row)

	ammo_row = HBoxContainer.new()
	ammo_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ammo_row.add_theme_constant_override("separation", 6)
	row.add_child(ammo_row)

	ammo_label = UiStyle.label("", 26, Color.WHITE, true)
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
