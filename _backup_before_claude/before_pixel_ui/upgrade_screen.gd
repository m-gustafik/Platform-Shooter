extends Control
## Between levels:
##   1. POWER: banked coins + pick ONE free power that changes your run.
##   2. SHOP:  spend coins on stat upgrades and items. 6 random offers, reroll for coins.
## After the last level it shows the victory screen instead.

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
	UiStyle.background(self, false)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 28)
	add_child(margin)
	_page = VBoxContainer.new()
	_page.add_theme_constant_override("separation", 12)
	margin.add_child(_page)

	if RunState.is_last_level():
		_show_victory()
	elif Powers.roll(1).is_empty():
		_show_shop("")  # you already own every power
	else:
		_show_powers()


func _clear_page() -> void:
	for child in _page.get_children():
		_page.remove_child(child)
		child.queue_free()


## Title on the left, coins on the right
func _header(title: String, color: Color) -> void:
	var row := HBoxContainer.new()
	_page.add_child(row)
	var t := UiStyle.label(title, 40, color, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(t)
	_coin_badge = UiStyle.coin_badge(Wallet.get_coins(), 28)
	row.add_child(_coin_badge)


func _update_coins() -> void:
	var amount: Label = _coin_badge.find_child("Amount", true, false)
	amount.text = str(Wallet.get_coins())
	_coin_badge.pivot_offset = _coin_badge.size / 2.0
	_coin_badge.scale = Vector2(1.08, 1.08)
	_coin_badge.create_tween().tween_property(_coin_badge, "scale", Vector2.ONE, 0.15)


func _spacer() -> Control:
	var c := Control.new()
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## The coins the level paid out, as a row of small chips
func _results_row() -> void:
	var r: Dictionary = RunState.last_results
	if r.is_empty():
		return  # opened straight from the editor
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	_page.add_child(row)
	row.add_child(_chip("Collected", "+%d" % r.collected, UiStyle.ACCENT))
	row.add_child(_chip("Level bonus", "+%d" % r.clear_bonus, UiStyle.ACCENT))
	if int(r.flawless_bonus) > 0:
		row.add_child(_chip("Flawless!", "+%d" % r.flawless_bonus, UiStyle.GOOD))
	else:
		row.add_child(_chip("Flawless", "got hit", Color(0.45, 0.47, 0.55)))
	row.add_child(_chip("Banked", "+%d" % r.total, UiStyle.ACCENT.lightened(0.3)))


func _chip(title: String, value: String, color: Color) -> PanelContainer:
	var p := UiStyle.panel(color.darkened(0.3))
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 2)
	p.add_child(v)
	v.add_child(UiStyle.label(title, 12, UiStyle.SOFT))
	v.add_child(UiStyle.label(value, 22, color, true))
	p.custom_minimum_size = Vector2(150, 0)
	return p


## Small tags showing the powers picked so far
func _owned_powers_row(title: String) -> void:
	if RunState.powers.is_empty():
		return
	var row := HFlowContainer.new()
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	_page.add_child(row)
	row.add_child(UiStyle.label(title, 14, UiStyle.SOFT))
	for id in RunState.powers:
		var p := Powers.by_id(id)
		if p.is_empty():
			continue
		var color := UiStyle.rarity_color(p.rarity)
		var tag := UiStyle.panel(color, UiStyle.PANEL_LIGHT)
		tag.add_theme_stylebox_override("panel", _tag_style(color))
		tag.add_child(UiStyle.label("%s %s" % [p.icon, p.name], 14, color, true))
		row.add_child(tag)


func _tag_style(color: Color) -> StyleBoxFlat:
	var s := UiStyle.box(color, UiStyle.PANEL_LIGHT, 2, 8)
	s.shadow_size = 0
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	return s


# ---------------- 1. Power reward ----------------

func _show_powers() -> void:
	_clear_page()
	_header("LEVEL %d COMPLETE!" % RunState.level_number(), Color.WHITE)
	_results_row()
	_page.add_child(_spacer())
	_page.add_child(UiStyle.label("CHOOSE A POWER", 26, UiStyle.ACCENT, true))
	_page.add_child(UiStyle.label("Free! It changes how you play for the rest of this run.", 14, UiStyle.SOFT))

	var cards := HBoxContainer.new()
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	cards.add_theme_constant_override("separation", 22)
	_page.add_child(cards)
	var i := 0
	for power in Powers.roll(3):
		var card := _power_card(power)
		cards.add_child(card)
		UiStyle.pop_in(card, 0.08 * i)
		if i == 0:
			card.grab_focus.call_deferred()
		i += 1

	var odds := "Odds:   Common %d%%    Rare %d%%    Epic %d%%" % [
		Powers.rarity_percent("Common"), Powers.rarity_percent("Rare"), Powers.rarity_percent("Epic")]
	_page.add_child(UiStyle.label(odds, 13, UiStyle.SOFT))
	_page.add_child(_spacer())
	_owned_powers_row("Your powers:")


func _power_card(power: Dictionary) -> Button:
	var color := UiStyle.rarity_color(power.rarity)
	var card := UiStyle.card(color, Vector2(300, 236))
	card.pressed.connect(_on_power_picked.bind(power))
	var box := UiStyle.card_content(card, 8)
	box.add_child(UiStyle.label(power.icon, 40, color, true))
	box.add_child(UiStyle.wrap_label(power.name, 22, Color.WHITE, true))
	var rarity := UiStyle.label(str(power.rarity).to_upper(), 13, color, true)
	box.add_child(rarity)
	box.add_child(UiStyle.wrap_label(power.text, 15, Color(0.88, 0.9, 0.97)))
	return card


func _on_power_picked(power: Dictionary) -> void:
	RunState.add_power(power.id)
	_show_shop("New power: %s!" % power.name)


# ---------------- 2. Shop ----------------

func _show_shop(message: String) -> void:
	_clear_page()
	_header("SHOP", UiStyle.ACCENT)
	_page.add_child(_spacer())

	_shop_grid = GridContainer.new()
	_shop_grid.columns = 3
	_shop_grid.add_theme_constant_override("h_separation", 16)
	_shop_grid.add_theme_constant_override("v_separation", 14)
	var grid_center := CenterContainer.new()
	grid_center.add_child(_shop_grid)
	_page.add_child(grid_center)

	_info_label = UiStyle.label(message if message != "" else "Upgrades and items last until the end of the run.", 15, UiStyle.SOFT)
	_page.add_child(_info_label)
	_page.add_child(_spacer())

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 20)
	_page.add_child(buttons)
	_reroll_button = UiStyle.button("", UiStyle.SHIELD, 22)
	_reroll_button.pressed.connect(_on_reroll_pressed)
	buttons.add_child(_reroll_button)
	var next_button := UiStyle.button("Next level  >", UiStyle.GOOD, 22)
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
			UiStyle.pop_in(card, 0.05 * i)
		i += 1
	var cost := ShopItems.reroll_price(_rerolls)
	_reroll_button.text = "Reroll  (%d)" % cost
	_reroll_button.disabled = Wallet.get_coins() < cost


func _shop_card(item: Dictionary) -> Button:
	var color: Color = item.color
	var sold: bool = item.id in _sold
	var maxed := ShopItems.is_maxed(item)
	var affordable := ShopItems.can_buy(item)
	var card := UiStyle.card(color, Vector2(310, 172))
	card.disabled = sold or not affordable
	card.pressed.connect(_on_item_pressed.bind(item))
	var box := UiStyle.card_content(card, 5)

	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_theme_constant_override("separation", 10)
	top.add_child(UiStyle.label(item.icon, 20, color, true))
	top.add_child(UiStyle.label(item.name, 20, Color.WHITE, true))
	box.add_child(top)

	var kind := "UPGRADE" if item.kind == "stat" else "ITEM"
	box.add_child(UiStyle.label(kind, 11, color.darkened(0.1), true))
	box.add_child(UiStyle.wrap_label(ShopItems.description(item), 13, Color(0.88, 0.9, 0.97)))
	box.add_child(UiStyle.label(_pips(ShopItems.owned(item), int(item.max)), 14, color))

	var price_text: String
	var price_color: Color
	if sold:
		price_text = "SOLD!"
		price_color = UiStyle.GOOD
	elif maxed:
		price_text = "MAXED"
		price_color = UiStyle.SOFT
	else:
		price_text = "%d coins" % ShopItems.price(item)
		price_color = UiStyle.ACCENT if affordable else UiStyle.BAD
	box.add_child(UiStyle.label(price_text, 18, price_color, true))

	if card.disabled and not sold:
		card.modulate = Color(1, 1, 1, 0.65)
	return card


## "[x][x][ ][ ]" style counter of how many you own
func _pips(owned: int, max_count: int) -> String:
	var text := ""
	for i in max_count:
		text += "[x]" if i < owned else "[ ]"
	return text


func _on_item_pressed(item: Dictionary) -> void:
	if ShopItems.buy(item):
		_sold.append(item.id)
		_info_label.text = "Bought %s!" % item.name
		_info_label.add_theme_color_override("font_color", UiStyle.GOOD)
		_update_coins()
	else:
		_info_label.text = "Not enough coins!"
		_info_label.add_theme_color_override("font_color", UiStyle.BAD)
	_refresh_shop()


func _on_reroll_pressed() -> void:
	if not Wallet.spend(ShopItems.reroll_price(_rerolls)):
		return
	_rerolls += 1
	_stock = ShopItems.roll_stock()
	_sold = []
	_info_label.text = "New offers!"
	_info_label.add_theme_color_override("font_color", UiStyle.SOFT)
	_update_coins()
	_refresh_shop(true)


func _on_next_pressed() -> void:
	RunState.start_next_level(get_tree())


# ---------------- Victory ----------------

func _show_victory() -> void:
	_clear_page()
	_header("VICTORY!", UiStyle.ACCENT)
	_page.add_child(_spacer())
	var title := UiStyle.label("You beat all %d levels!" % RunState.level_count(), 36, Color.WHITE, true)
	_page.add_child(title)
	UiStyle.pop_in(title)
	_results_row()
	_owned_powers_row("This run's powers:")
	_page.add_child(UiStyle.label("Your coins are saved. Spend them in your next run!", 16, UiStyle.SOFT))
	_page.add_child(_spacer())
	var menu_button := UiStyle.button("Main menu", UiStyle.ACCENT, 24)
	menu_button.pressed.connect(_on_main_menu_pressed)
	var row := CenterContainer.new()
	row.add_child(menu_button)
	_page.add_child(row)
	menu_button.grab_focus()


func _on_main_menu_pressed() -> void:
	RunState.new_run()
	get_tree().change_scene_to_file(RunState.MAIN_MENU)
