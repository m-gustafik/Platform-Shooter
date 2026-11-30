extends RefCounted
## Everything the SHOP sells for coins: stat upgrades and special items.
## Each visit the shop stocks 6 random offers (reroll for a few coins), so runs play out differently.
## Every purchase lasts until the end of the run, and each copy you own makes the next one pricier.

const RunState = preload("res://scripts/run_state.gd")
const Wallet = preload("res://scripts/wallet.gd")

const STOCK_SIZE := 6
const REROLL_BASE := 3
const REROLL_STEP := 2

## kind: "stat" or "item"   amount: added per purchase   max: most copies you can own
## price / price_step: cost of the first copy / extra cost per copy you already own
## weight: how often it shows up in the shop
const ITEMS: Array[Dictionary] = [
	# ---- stat upgrades ----
	{"id": "max_health", "kind": "stat", "name": "Tough Skin", "icon": "+HP", "color": Color(1.0, 0.45, 0.45),
		"text": "+%s max health", "amount": 15.0, "price": 10, "price_step": 6, "max": 6, "weight": 10},
	{"id": "max_ammo", "kind": "stat", "name": "Bigger Mag", "icon": "+1", "color": Color(1.0, 0.75, 0.3),
		"text": "+%s bullet in your gun", "amount": 1.0, "price": 14, "price_step": 8, "max": 4, "weight": 8},
	{"id": "ammo_regen", "kind": "stat", "name": "Quick Loader", "icon": ">>", "color": Color(1.0, 0.9, 0.4),
		"text": "Bullets reload %s%% faster", "amount": 15.0, "price": 10, "price_step": 6, "max": 5, "weight": 9},
	{"id": "jump", "kind": "stat", "name": "Spring Boots", "icon": "^", "color": Color(0.5, 1.0, 0.7),
		"text": "+%s%% jump height", "amount": 6.0, "price": 9, "price_step": 6, "max": 4, "weight": 7},
	{"id": "damage", "kind": "stat", "name": "Hollow Points", "icon": "+DMG", "color": Color(1.0, 0.55, 0.3),
		"text": "+%s bullet damage", "amount": 3.0, "price": 14, "price_step": 9, "max": 5, "weight": 8},
	{"id": "health_regen", "kind": "stat", "name": "Regeneration", "icon": "+", "color": Color(0.5, 1.0, 0.5),
		"text": "Heal %s HP every second", "amount": 0.5, "price": 16, "price_step": 10, "max": 4, "weight": 5},
	# ---- special items ----
	{"id": "extra_life", "kind": "item", "name": "Second Chance", "icon": "1UP", "color": Color(1.0, 0.45, 0.6),
		"text": "Die and get back up with half health. Used up when it saves you.",
		"amount": 1.0, "price": 30, "price_step": 15, "max": 2, "weight": 5},
	{"id": "shield", "kind": "item", "name": "Bubble Shield", "icon": "( )", "color": Color(0.45, 0.85, 1.0),
		"text": "Blocks the first hit in every level. Each one blocks one more.",
		"amount": 1.0, "price": 18, "price_step": 12, "max": 3, "weight": 6},
	{"id": "magnet", "kind": "item", "name": "Coin Magnet", "icon": "<$>", "color": Color(1.0, 0.85, 0.25),
		"text": "Nearby coins fly to you. More magnets, bigger range.",
		"amount": 1.0, "price": 10, "price_step": 8, "max": 3, "weight": 6},
	{"id": "greed", "kind": "item", "name": "Greedy Pouch", "icon": "$$", "color": Color(0.55, 1.0, 0.45),
		"text": "Enemies drop 1 more coin each.",
		"amount": 1.0, "price": 14, "price_step": 10, "max": 3, "weight": 6},
	{"id": "luck", "kind": "item", "name": "Lucky Clover", "icon": "*", "color": Color(0.8, 0.5, 1.0),
		"text": "Rare and Epic powers show up more often.",
		"amount": 1.0, "price": 12, "price_step": 8, "max": 3, "weight": 5},
]


static func owned(item: Dictionary) -> int:
	return roundi(RunState.get_bonus(item.id) / float(item.amount))


static func price(item: Dictionary) -> int:
	# Later levels make things a little more expensive
	var base := int(item.price) + int(item.price_step) * owned(item)
	return roundi(base * (1.0 + 0.1 * RunState.level_index))


static func is_maxed(item: Dictionary) -> bool:
	return owned(item) >= int(item.max)


static func can_buy(item: Dictionary) -> bool:
	return not is_maxed(item) and Wallet.get_coins() >= price(item)


static func buy(item: Dictionary) -> bool:
	if is_maxed(item) or not Wallet.spend(price(item)):
		return false
	RunState.add_bonus(item.id, float(item.amount))
	return true


static func description(item: Dictionary) -> String:
	if item.kind != "stat":
		return item.text
	var amount: float = item.amount
	var amount_text := ("%d" % amount) if is_equal_approx(amount, roundf(amount)) else ("%.1f" % amount)
	return item.text % amount_text


static func reroll_price(rerolls_done: int) -> int:
	return REROLL_BASE + REROLL_STEP * rerolls_done


## A random shop stock: up to STOCK_SIZE different offers you can still buy.
## Always tries to include at least 2 stat upgrades and 2 items.
static func roll_stock() -> Array[Dictionary]:
	var stats: Array[Dictionary] = []
	var items: Array[Dictionary] = []
	for i in ITEMS:
		if not is_maxed(i):
			if i.kind == "stat":
				stats.append(i)
			else:
				items.append(i)
	var stock: Array[Dictionary] = []
	for n in 2:
		_take_weighted(stats, stock)
		_take_weighted(items, stock)
	var rest: Array[Dictionary] = []
	rest.append_array(stats)
	rest.append_array(items)
	while stock.size() < STOCK_SIZE and not rest.is_empty():
		_take_weighted(rest, stock)
	return stock


static func _take_weighted(from: Array[Dictionary], into: Array[Dictionary]) -> void:
	if from.is_empty():
		return
	var total := 0.0
	for i in from:
		total += float(i.weight)
	var r := randf() * total
	var chosen: Dictionary = from[from.size() - 1]
	for i in from:
		r -= float(i.weight)
		if r <= 0.0:
			chosen = i
			break
	from.erase(chosen)
	into.append(chosen)
