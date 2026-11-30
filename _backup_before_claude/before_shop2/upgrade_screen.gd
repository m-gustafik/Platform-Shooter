extends Control
## Shown after every level: pick ONE of three random upgrades (or skip / reroll).
## After the last level it shows the victory screen instead.

const Wallet = preload("res://scripts/wallet.gd")
const RunState = preload("res://scripts/run_state.gd")
const Upgrades = preload("res://scripts/upgrades.gd")

const REROLL_COST := 3
const GOLD := Color(1.0, 0.85, 0.2)

var _offers: Array[Dictionary] = []
var _bought_id: String = ""
var _font: Font

var _coins_label: Label
var _cards_box: HBoxContainer
var _info_label: Label
var _reroll_button: Button
var _continue_button: Button


func _ready() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_font = load("res://assets/fonts/PixelOperator8.ttf")

	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := ColorRect.new()
	background.color = Color(0.06, 0.09, 0.18)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 22)
	center.add_child(column)

	if RunState.is_last_level():
		_build_victory(column)
	else:
		_build_shop(column)


# ---------------- Shop ----------------

func _build_shop(column: VBoxContainer) -> void:
	column.add_child(_make_label("LEVEL %d COMPLETE!" % RunState.level_number(), 52, Color.WHITE))
	column.add_child(_make_label("Coins earned this level: %d" % RunState.coins_this_level, 24, Color(0.7, 0.75, 0.85)))
	_coins_label = _make_label("", 36, GOLD)
	column.add_child(_coins_label)
	column.add_child(_make_label("Choose ONE upgrade", 28, Color.WHITE))

	_cards_box = HBoxContainer.new()
	_cards_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_cards_box.add_theme_constant_override("separation", 24)
	column.add_child(_cards_box)

	_info_label = _make_label(" ", 24, Color(0.7, 0.75, 0.85))
	column.add_child(_info_label)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 24)
	column.add_child(buttons)
	_reroll_button = _make_button("Reroll (%d coins)" % REROLL_COST)
	_reroll_button.pressed.connect(_on_reroll_pressed)
	buttons.add_child(_reroll_button)
	_continue_button = _make_button("Skip  >")
	_continue_button.pressed.connect(_on_continue_pressed)
	buttons.add_child(_continue_button)

	_offers = Upgrades.roll_offers(3)
	_refresh()
	_continue_button.grab_focus()


func _refresh() -> void:
	_coins_label.text = "Coins: %d" % Wallet.get_coins()
	for child in _cards_box.get_children():
		child.queue_free()
	for offer in _offers:
		_cards_box.add_child(_make_card(offer))
	_reroll_button.disabled = _bought_id != "" or Wallet.get_coins() < REROLL_COST


func _make_card(offer: Dictionary) -> Button:
	var color := Upgrades.rarity_color(offer.rarity)
	var bought: bool = offer.id == _bought_id
	var can_buy: bool = _bought_id == "" and Wallet.get_coins() >= int(offer.cost)

	var card := Button.new()
	card.custom_minimum_size = Vector2(300, 280)
	card.disabled = not can_buy
	card.focus_mode = Control.FOCUS_ALL
	card.add_theme_stylebox_override("normal", _card_style(color, 0.16, 4))
	card.add_theme_stylebox_override("hover", _card_style(color, 0.26, 6))
	card.add_theme_stylebox_override("pressed", _card_style(color, 0.32, 6))
	card.add_theme_stylebox_override("focus", _card_style(color, 0.26, 6))
	card.add_theme_stylebox_override("disabled", _card_style(color, 0.32 if bought else 0.08, 6 if bought else 2))
	if not can_buy and not bought:
		card.modulate = Color(1, 1, 1, 0.55)
	card.pressed.connect(_on_card_pressed.bind(offer))

	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 14)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 14
	box.offset_right = -14
	card.add_child(box)

	box.add_child(_make_label(str(offer.rarity).to_upper(), 20, color, true))
	box.add_child(_make_label(offer.name, 28, Color.WHITE, true))
	box.add_child(_make_label(offer.description, 20, Color(0.85, 0.88, 0.95), true))
	box.add_child(_make_label("%d%% drop chance" % offer.chance_percent, 14, Color(0.6, 0.65, 0.75), true))
	var price_text := "BOUGHT!" if bought else "%d coins" % offer.cost
	var price_color := Color(0.5, 1.0, 0.5) if bought else (GOLD if can_buy else Color(1.0, 0.4, 0.4))
	box.add_child(_make_label(price_text, 26, price_color, true))
	return card


func _on_card_pressed(offer: Dictionary) -> void:
	if _bought_id != "":
		return
	if not Wallet.spend(int(offer.cost)):
		_info_label.text = "Not enough coins!"
		return
	Upgrades.apply(offer)
	_bought_id = offer.id
	_info_label.text = "Bought %s %s: %s" % [offer.rarity, offer.name, offer.description]
	_continue_button.text = "Next level  >"
	_refresh()
	_continue_button.grab_focus()


func _on_reroll_pressed() -> void:
	if _bought_id != "" or not Wallet.spend(REROLL_COST):
		return
	_offers = Upgrades.roll_offers(3)
	_info_label.text = "New upgrades rolled!"
	_refresh()


func _on_continue_pressed() -> void:
	RunState.start_next_level(get_tree())


# ---------------- Victory ----------------

func _build_victory(column: VBoxContainer) -> void:
	column.add_child(_make_label("YOU BEAT ALL %d LEVELS!" % RunState.level_count(), 56, GOLD))
	column.add_child(_make_label("Coins earned in the last level: %d" % RunState.coins_this_level, 24, Color(0.7, 0.75, 0.85)))
	column.add_child(_make_label("Total coins: %d" % Wallet.get_coins(), 36, GOLD))
	column.add_child(_make_label("Your coins are saved. Spend them on your next run!", 22, Color.WHITE))
	var menu_button := _make_button("Main menu")
	menu_button.pressed.connect(_on_main_menu_pressed)
	column.add_child(menu_button)
	menu_button.grab_focus()


func _on_main_menu_pressed() -> void:
	RunState.new_run()
	get_tree().change_scene_to_file(RunState.MAIN_MENU)


# ---------------- UI helpers ----------------

func _make_label(text: String, size: int, color: Color, wrap: bool = false) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # only inside fixed-width cards
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", _font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 6)
	return label


func _make_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(280, 64)
	button.add_theme_font_override("font", _font)
	button.add_theme_font_size_override("font_size", 26)
	button.add_theme_stylebox_override("normal", _card_style(Color(0.6, 0.6, 0.65), 0.2, 3))
	button.add_theme_stylebox_override("hover", _card_style(Color(0.9, 0.9, 0.95), 0.3, 3))
	button.add_theme_stylebox_override("focus", _card_style(Color(0.9, 0.9, 0.95), 0.3, 3))
	button.add_theme_stylebox_override("pressed", _card_style(Color(1, 1, 1), 0.4, 3))
	button.add_theme_stylebox_override("disabled", _card_style(Color(0.3, 0.3, 0.35), 0.1, 2))
	return button


func _card_style(border: Color, fill_strength: float, border_width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.1, 0.12, 0.2).lerp(border, fill_strength)
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(10)
	return style
