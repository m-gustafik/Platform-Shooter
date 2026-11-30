extends Control
## Between levels:
##   1. REWARD: shows the coins you banked and lets you pick ONE free stat upgrade.
##   2. SHOP:   spend coins on special items (extra lives, shields, magnet...).
## After the last level it shows the victory screen instead.

const Wallet = preload("res://scripts/wallet.gd")
const RunState = preload("res://scripts/run_state.gd")
const Upgrades = preload("res://scripts/upgrades.gd")
const ShopItems = preload("res://scripts/shop_items.gd")

const GOLD := Color(1.0, 0.85, 0.2)
const SOFT := Color(0.72, 0.77, 0.88)

var _font: Font
var _font_bold: Font
var _column: VBoxContainer

# shop page
var _coins_label: Label
var _info_label: Label
var _shop_grid: GridContainer


func _ready() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_font = load("res://assets/fonts/PixelOperator8.ttf")
	_font_bold = load("res://assets/fonts/PixelOperator8-Bold.ttf")

	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := ColorRect.new()
	background.color = Color(0.06, 0.09, 0.18)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_column = VBoxContainer.new()
	_column.add_theme_constant_override("separation", 14)
	center.add_child(_column)

	if RunState.is_last_level():
		_show_victory()
	else:
		_show_reward()


func _clear() -> void:
	for child in _column.get_children():
		child.queue_free()


# ---------------- 1. Level reward ----------------

func _show_reward() -> void:
	_clear()
	_column.add_child(_make_label("LEVEL %d COMPLETE!" % RunState.level_number(), 40, Color.WHITE, _font_bold))
	_add_results()
	_column.add_child(_make_label("Pick a FREE reward", 22, Color.WHITE))

	var cards := HBoxContainer.new()
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	cards.add_theme_constant_override("separation", 20)
	_column.add_child(cards)
	for offer in Upgrades.roll_offers(3):
		cards.add_child(_make_reward_card(offer))

	var odds := "Odds:  Common %d%%   Rare %d%%   Epic %d%%" % [
		Upgrades.rarity_percent("Common"), Upgrades.rarity_percent("Rare"), Upgrades.rarity_percent("Epic")]
	_column.add_child(_make_label(odds, 14, SOFT))


func _add_results() -> void:
	var r: Dictionary = RunState.last_results
	if r.is_empty():
		return  # opened straight from the editor
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	_column.add_child(box)
	box.add_child(_make_label("Coins collected:  +%d" % r.collected, 18, SOFT))
	box.add_child(_make_label("Level clear bonus:  +%d" % r.clear_bonus, 18, SOFT))
	if int(r.flawless_bonus) > 0:
		box.add_child(_make_label("FLAWLESS (no damage):  +%d" % r.flawless_bonus, 18, Color(0.5, 1.0, 0.5)))
	else:
		box.add_child(_make_label("Flawless bonus: missed (you got hit)", 18, Color(0.55, 0.55, 0.6)))
	box.add_child(_make_label("Banked +%d   |   Coins: %d" % [r.total, Wallet.get_coins()], 24, GOLD))


func _make_reward_card(offer: Dictionary) -> Button:
	var color := Upgrades.rarity_color(offer.rarity)
	var card := _make_card_button(color, Vector2(280, 210))
	card.pressed.connect(_on_reward_picked.bind(offer))
	var box := _card_box(card)
	box.add_child(_make_label(str(offer.rarity).to_upper(), 16, color, null, true))
	box.add_child(_make_label(offer.name, 24, Color.WHITE, _font_bold, true))
	box.add_child(_make_label(offer.description, 18, Color(0.88, 0.9, 0.96), null, true))
	box.add_child(_make_label("%d%% to show up" % offer.chance_percent, 12, SOFT, null, true))
	box.add_child(_make_label("FREE", 20, Color(0.5, 1.0, 0.5), _font_bold, true))
	return card


func _on_reward_picked(offer: Dictionary) -> void:
	Upgrades.apply(offer)
	_show_shop("Got %s %s: %s" % [offer.rarity, offer.name, offer.description])


# ---------------- 2. Coin shop ----------------

func _show_shop(message: String = "") -> void:
	_clear()
	_column.add_child(_make_label("SHOP", 40, GOLD, _font_bold))
	_coins_label = _make_label("", 26, GOLD)
	_column.add_child(_coins_label)

	_shop_grid = GridContainer.new()
	_shop_grid.columns = 3
	_shop_grid.add_theme_constant_override("h_separation", 16)
	_shop_grid.add_theme_constant_override("v_separation", 16)
	_column.add_child(_shop_grid)

	_info_label = _make_label(message if message != "" else "Items last until the end of the run.", 16, SOFT)
	_column.add_child(_info_label)

	var next_button := _make_button("Next level  >")
	next_button.pressed.connect(_on_next_pressed)
	var row := CenterContainer.new()
	row.add_child(next_button)
	_column.add_child(row)
	_refresh_shop()
	next_button.grab_focus()


func _refresh_shop() -> void:
	_coins_label.text = "Coins: %d" % Wallet.get_coins()
	for child in _shop_grid.get_children():
		child.queue_free()
	for item in ShopItems.ITEMS:
		_shop_grid.add_child(_make_shop_card(item))


func _make_shop_card(item: Dictionary) -> Button:
	var color: Color = item.color
	var maxed := ShopItems.is_maxed(item)
	var can_buy := ShopItems.can_buy(item)
	var card := _make_card_button(color, Vector2(300, 150))
	card.disabled = not can_buy
	if not can_buy:
		card.modulate = Color(1, 1, 1, 0.6)
	card.pressed.connect(_on_item_pressed.bind(item))
	var box := _card_box(card)
	box.add_theme_constant_override("separation", 6)
	box.add_child(_make_label("%s  %s" % [item.icon, item.name], 18, color, _font_bold, true))
	box.add_child(_make_label(item.text, 12, Color(0.88, 0.9, 0.96), null, true))
	box.add_child(_make_label("Owned: %d / %d" % [ShopItems.owned(item), item.max], 12, SOFT, null, true))
	var price_text := "MAXED" if maxed else "%d coins" % ShopItems.price(item)
	var price_color := SOFT if maxed else (GOLD if can_buy else Color(1.0, 0.4, 0.4))
	box.add_child(_make_label(price_text, 18, price_color, _font_bold, true))
	return card


func _on_item_pressed(item: Dictionary) -> void:
	if ShopItems.buy(item):
		_info_label.text = "Bought %s! (%d owned)" % [item.name, ShopItems.owned(item)]
	else:
		_info_label.text = "Not enough coins!"
	_refresh_shop()


func _on_next_pressed() -> void:
	RunState.start_next_level(get_tree())


# ---------------- Victory ----------------

func _show_victory() -> void:
	_clear()
	_column.add_child(_make_label("YOU BEAT ALL %d LEVELS!" % RunState.level_count(), 44, GOLD, _font_bold))
	_add_results()
	_column.add_child(_make_label("Your coins are saved for your next run.", 20, Color.WHITE))
	var menu_button := _make_button("Main menu")
	menu_button.pressed.connect(_on_main_menu_pressed)
	var row := CenterContainer.new()
	row.add_child(menu_button)
	_column.add_child(row)
	menu_button.grab_focus()


func _on_main_menu_pressed() -> void:
	RunState.new_run()
	get_tree().change_scene_to_file(RunState.MAIN_MENU)


# ---------------- UI helpers ----------------

func _make_card_button(color: Color, size: Vector2) -> Button:
	var card := Button.new()
	card.custom_minimum_size = size
	card.focus_mode = Control.FOCUS_ALL
	card.add_theme_stylebox_override("normal", _style(color, 0.14, 3))
	card.add_theme_stylebox_override("hover", _style(color, 0.28, 5))
	card.add_theme_stylebox_override("pressed", _style(color, 0.36, 5))
	card.add_theme_stylebox_override("focus", _style(color, 0.28, 5))
	card.add_theme_stylebox_override("disabled", _style(color, 0.06, 2))
	return card


func _card_box(card: Button) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 10)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 12
	box.offset_right = -12
	card.add_child(box)
	return box


func _make_label(text: String, size: int, color: Color, font: Font = null, wrap: bool = false) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # only inside fixed-width cards
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", font if font else _font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 5)
	return label


func _make_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(280, 54)
	button.add_theme_font_override("font", _font_bold)
	button.add_theme_font_size_override("font_size", 22)
	button.add_theme_stylebox_override("normal", _style(Color(0.6, 0.6, 0.65), 0.2, 3))
	button.add_theme_stylebox_override("hover", _style(Color(0.9, 0.9, 0.95), 0.3, 3))
	button.add_theme_stylebox_override("focus", _style(Color(0.9, 0.9, 0.95), 0.3, 3))
	button.add_theme_stylebox_override("pressed", _style(Color(1, 1, 1), 0.4, 3))
	return button


func _style(border: Color, fill_strength: float, border_width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.1, 0.12, 0.2).lerp(border, fill_strength)
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(10)
	return style
