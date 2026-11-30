extends Control
## Between levels:
##   1. POWER: banked coins + pick ONE free power that changes your run.
##   2. SHOP:  spend coins on stat upgrades and items. 6 random offers, reroll for coins.
## After the last level it shows the victory screen instead.

const Sfx = preload("res://scripts/sfx.gd")
const Wallet = preload("res://scripts/wallet.gd")
const RunState = preload("res://scripts/run_state.gd")
const Powers = preload("res://scripts/powers.gd")
const ShopItems = preload("res://scripts/shop_items.gd")
const UiStyle = preload("res://scripts/ui_style.gd")

var _page: VBoxContainer
var _coin_badge: PanelContainer

# shop page
var _stock: Array[Dictionary] = []
var _sold: Array[String] = []
var _rerolls: int = 0
var _shop_grid: GridContainer
var _info_label: Label
var _reroll_button: Button


func _ready() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UiStyle.background(self, true, false)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	add_child(margin)
	_page = VBoxContainer.new()
	_page.add_theme_constant_override("separation", 12)
	margin.add_child(_page)

	if RunState.is_last_level():
		_show_victory()
	elif RunState.power_taken or Powers.roll(1).is_empty():
		_show_shop("")  # already picked (continued game) or you own every power
	else:
		_show_powers()


func _clear_page() -> void:
	for child in _page.get_children():
		_page.remove_child(child)
		child.queue_free()


## Title on the left, your powers and coins on the right
func _header(title: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_page.add_child(row)
	var t := UiStyle.label(title, 48, UiStyle.TEXT, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(t)
	for id in RunState.powers:
		var slot := PanelContainer.new()
		slot.add_theme_stylebox_override("panel", _slot_box())
		slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slot.add_child(UiStyle.icon(id, 2))
		row.add_child(slot)
	_coin_badge = UiStyle.coin_badge(Wallet.get_coins())
	_coin_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_coin_badge)


func _slot_box() -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = UiStyle.piece("slot")
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		s.set_texture_margin(side, 3 * UiStyle.PX)
		s.set_content_margin(side, 2 * UiStyle.PX)
	return s


func _update_coins() -> void:
	var amount: Label = _coin_badge.find_child("Amount", true, false)
	amount.text = str(Wallet.get_coins())


func _spacer() -> Control:
	var c := Control.new()
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## The coins the level paid out, as a row of little wooden signs
func _results_row() -> void:
	var r: Dictionary = RunState.last_results
	if r.is_empty():
		return  # opened straight from the editor
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	_page.add_child(row)
	row.add_child(_chip("COLLECTED", "+%d" % r.collected, UiStyle.GOLD))
	row.add_child(_chip("LEVEL BONUS", "+%d" % r.clear_bonus, UiStyle.GOLD))
	if int(r.flawless_bonus) > 0:
		row.add_child(_chip("FLAWLESS!", "+%d" % r.flawless_bonus, UiStyle.GOOD))
	else:
		row.add_child(_chip("FLAWLESS", "GOT HIT", Color("aeb4ce")))
	row.add_child(_chip("BANKED", "+%d" % r.total, UiStyle.GOLD))


func _chip(title: String, value: String, color: Color) -> PanelContainer:
	var p := UiStyle.panel("panel_dark", 2, -1)
	p.custom_minimum_size = Vector2(200, 0)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 0)
	p.add_child(v)
	v.add_child(UiStyle.label(title, 16, Color("e2c08a")))
	v.add_child(UiStyle.label(value, 32, color))
	return p


# ---------------- 1. Power reward ----------------

func _show_powers() -> void:
	_clear_page()
	_header("LEVEL %d CLEAR!" % RunState.level_number())
	_results_row()
	_page.add_child(_spacer())
	_page.add_child(UiStyle.label("PICK A POWER", 32, UiStyle.GOLD, true))

	var cards := HBoxContainer.new()
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	cards.add_theme_constant_override("separation", 20)
	_page.add_child(cards)
	var i := 0
	for power in Powers.roll(3):
		var card := _power_card(power)
		cards.add_child(card)
		UiStyle.pop_in(card, 0.1 * i)
		if i == 0:
			card.grab_focus.call_deferred()
		i += 1

	var odds := "COMMON %d%%   RARE %d%%   EPIC %d%%" % [
		Powers.rarity_percent("Common"), Powers.rarity_percent("Rare"), Powers.rarity_percent("Epic")]
	_page.add_child(UiStyle.label(odds, 16))
	_page.add_child(_spacer())


func _power_card(power: Dictionary) -> Button:
	var card := UiStyle.card(UiStyle.rarity_card(power.rarity), Vector2(320, 300))
	card.pressed.connect(_on_power_picked.bind(power))
	var box := UiStyle.card_content(card, 6)
	box.add_child(UiStyle.icon(power.id, 4))
	box.add_child(UiStyle.wrap(UiStyle.ink(power.name, 24, UiStyle.INK, true)))
	box.add_child(UiStyle.ink(str(power.rarity).to_upper(), 16, UiStyle.rarity_ink(power.rarity), true))
	box.add_child(UiStyle.wrap(UiStyle.ink(power.text, 16, UiStyle.INK_SOFT)))
	return card


func _on_power_picked(power: Dictionary) -> void:
	Sfx.play(self, "power")
	RunState.add_power(power.id)
	_show_shop("NEW POWER: %s!" % str(power.name).to_upper())


# ---------------- 2. Shop ----------------

func _show_shop(message: String) -> void:
	_clear_page()
	_header("SHOP")

	_shop_grid = GridContainer.new()
	_shop_grid.columns = 3
	_shop_grid.add_theme_constant_override("h_separation", 12)
	_shop_grid.add_theme_constant_override("v_separation", 12)
	var grid_center := CenterContainer.new()
	grid_center.add_child(_shop_grid)
	_page.add_child(grid_center)

	_info_label = UiStyle.label(message if message != "" else "WOOD = UPGRADE   BLUE = ITEM   (LASTS THE WHOLE RUN)", 16)
	_page.add_child(_info_label)
	_page.add_child(_spacer())

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 20)
	_page.add_child(buttons)
	_reroll_button = UiStyle.button("", "blue", 32)
	_reroll_button.pressed.connect(_on_reroll_pressed)
	buttons.add_child(_reroll_button)
	var next_button := UiStyle.button("NEXT LEVEL >", "green", 32)
	next_button.pressed.connect(_on_next_pressed)
	buttons.add_child(next_button)

	_stock = ShopItems.roll_stock()
	_sold = []
	_rerolls = 0
	_refresh_shop(true)
	next_button.grab_focus()


func _refresh_shop(animate: bool = false) -> void:
	for child in _shop_grid.get_children():
		_shop_grid.remove_child(child)
		child.queue_free()
	var i := 0
	for item in _stock:
		var card := _shop_card(item)
		_shop_grid.add_child(card)
		if animate:
			UiStyle.pop_in(card, 0.06 * i)
		i += 1
	var cost := ShopItems.reroll_price(_rerolls)
	_reroll_button.text = "REROLL %d" % cost
	_reroll_button.disabled = Wallet.get_coins() < cost


func _shop_card(item: Dictionary) -> Button:
	var sold: bool = item.id in _sold
	var maxed := ShopItems.is_maxed(item)
	var affordable := ShopItems.can_buy(item)
	var frame := "card_common" if item.kind == "stat" else "card_rare"
	var card := UiStyle.card(frame, Vector2(350, 172))
	card.disabled = sold or not affordable
	card.pressed.connect(_on_item_pressed.bind(item))
	var box := UiStyle.card_content(card, 4)

	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 8)
	top.add_child(UiStyle.icon(item.id, 2))
	var name_label := UiStyle.ink(str(item.name).to_upper(), 16, UiStyle.INK, true)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(name_label)
	box.add_child(top)

	var text := UiStyle.wrap(UiStyle.ink(ShopItems.description(item), 16, UiStyle.INK_SOFT))
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	box.add_child(text)

	var bottom := HBoxContainer.new()
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_theme_constant_override("separation", 6)
	box.add_child(bottom)
	if sold:
		bottom.add_child(UiStyle.ink("SOLD!", 24, UiStyle.GOOD_INK, true))
	elif maxed:
		bottom.add_child(UiStyle.ink("MAXED", 24, UiStyle.INK_SOFT, true))
	else:
		bottom.add_child(UiStyle.coin_icon(2))
		bottom.add_child(UiStyle.ink(str(ShopItems.price(item)), 24, UiStyle.INK if affordable else UiStyle.BAD_INK, true))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_child(gap)
	bottom.add_child(UiStyle.ink("%d/%d" % [ShopItems.owned(item), item.max], 16, UiStyle.INK_SOFT))
	for c in bottom.get_children():
		if c is Control:
			c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return card


func _on_item_pressed(item: Dictionary) -> void:
	if ShopItems.buy(item):
		_sold.append(item.id)
		_info_label.text = "BOUGHT %s!" % str(item.name).to_upper()
		_info_label.add_theme_color_override("font_color", UiStyle.GOOD)
		Sfx.play(self, "buy")
		_update_coins()
	else:
		_info_label.text = "NOT ENOUGH COINS!"
		Sfx.play(self, "error")
		_info_label.add_theme_color_override("font_color", UiStyle.BAD)
	_refresh_shop()


func _on_reroll_pressed() -> void:
	if not Wallet.spend(ShopItems.reroll_price(_rerolls)):
		return
	_rerolls += 1
	Sfx.play(self, "buy", -3.0, 1.2)
	_stock = ShopItems.roll_stock()
	_sold = []
	_info_label.text = "NEW OFFERS!"
	_info_label.add_theme_color_override("font_color", UiStyle.TEXT)
	_update_coins()
	_refresh_shop(true)


func _on_next_pressed() -> void:
	RunState.start_next_level(get_tree())


# ---------------- Victory ----------------

func _show_victory() -> void:
	_clear_page()
	_header("VICTORY!")
	_results_row()
	_page.add_child(_spacer())

	var center := CenterContainer.new()
	_page.add_child(center)
	var panel := UiStyle.panel("panel", 6, 3)
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	panel.add_child(column)
	column.add_child(UiStyle.ink("YOU BEAT ALL %d LEVELS!" % RunState.level_count(), 32, UiStyle.INK, true))
	if not RunState.powers.is_empty():
		column.add_child(UiStyle.ink("THIS RUN'S POWERS", 16, UiStyle.INK_SOFT, true))
		var icons := HBoxContainer.new()
		icons.alignment = BoxContainer.ALIGNMENT_CENTER
		icons.add_theme_constant_override("separation", 8)
		column.add_child(icons)
		for id in RunState.powers:
			icons.add_child(UiStyle.icon(id, 3))
	column.add_child(UiStyle.ink("FINAL COINS: %d" % Wallet.get_coins(), 16, UiStyle.INK_SOFT, true))
	RunState.delete_save()  # run is over, nothing to continue
	UiStyle.pop_in(panel)

	_page.add_child(_spacer())
	var menu_button := UiStyle.button("MAIN MENU", "wood", 32)
	menu_button.pressed.connect(_on_main_menu_pressed)
	var row := CenterContainer.new()
	row.add_child(menu_button)
	_page.add_child(row)
	menu_button.grab_focus()


func _on_main_menu_pressed() -> void:
	get_tree().change_scene_to_file(RunState.MAIN_MENU)
