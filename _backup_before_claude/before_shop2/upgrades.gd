extends RefCounted
## All upgrades the shop can offer, how likely each one is to show up, and how rarities work.
## Add a new upgrade by adding an entry to UPGRADES and using RunState.get_bonus("its_id") somewhere.

const RunState = preload("res://scripts/run_state.gd")

## chance = how often it shows up compared to the others (bigger = more common)
## amount = what a Common version gives (Rare and Epic multiply it)
const UPGRADES: Array[Dictionary] = [
	{"id": "max_health",   "name": "Tough Skin",    "text": "+%s max health",          "amount": 20.0, "cost": 8,  "chance": 25},
	{"id": "max_ammo",     "name": "Bigger Mag",    "text": "+%s bullets",             "amount": 1.0,  "cost": 10, "chance": 20},
	{"id": "ammo_regen",   "name": "Quick Loader",  "text": "Bullets reload %s%% faster", "amount": 15.0, "cost": 10, "chance": 20},
	{"id": "jump",         "name": "Spring Boots",  "text": "+%s%% jump power",        "amount": 8.0,  "cost": 12, "chance": 15},
	{"id": "damage",       "name": "Hollow Points", "text": "+%s bullet damage",       "amount": 5.0,  "cost": 14, "chance": 12},
	{"id": "health_regen", "name": "Regeneration",  "text": "Heal %s HP per second",   "amount": 1.0,  "cost": 16, "chance": 8},
]

## weight = chance of rolling this rarity, power = effect multiplier, price = cost multiplier
const RARITIES: Array[Dictionary] = [
	{"name": "Common", "weight": 60, "power": 1.0, "price": 1.0},
	{"name": "Rare",   "weight": 30, "power": 2.0, "price": 1.8},
	{"name": "Epic",   "weight": 10, "power": 3.5, "price": 3.0},
]


static func rarity_color(rarity_name: String) -> Color:
	match rarity_name:
		"Rare":
			return Color(0.35, 0.65, 1.0)
		"Epic":
			return Color(0.8, 0.4, 1.0)
	return Color(0.85, 0.85, 0.85)


## Returns `count` different offers. Each one is a Dictionary with:
## id, name, rarity, amount, cost, description, chance_percent
static func roll_offers(count: int) -> Array[Dictionary]:
	var pool: Array[Dictionary] = []
	pool.assign(UPGRADES)
	var offers: Array[Dictionary] = []
	for i in mini(count, pool.size()):
		var upgrade := _pick_weighted(pool, "chance")
		pool.erase(upgrade)
		var rarity := _pick_weighted(RARITIES, "weight")
		offers.append(_make_offer(upgrade, rarity))
	return offers


static func apply(offer: Dictionary) -> void:
	RunState.add_bonus(offer.id, offer.amount)


static func _make_offer(upgrade: Dictionary, rarity: Dictionary) -> Dictionary:
	var amount: float = upgrade.amount * rarity.power
	if upgrade.id == "max_ammo" or upgrade.id == "max_health" or upgrade.id == "damage":
		amount = maxf(1.0, roundf(amount))  # whole numbers only
	# Later levels make upgrades a bit more expensive
	var cost := roundi(upgrade.cost * rarity.price * (1.0 + 0.2 * RunState.level_index))
	var total_chance := 0
	for u in UPGRADES:
		total_chance += int(u.chance)
	var amount_text := ("%d" % amount) if is_equal_approx(amount, roundf(amount)) else ("%.1f" % amount)
	return {
		"id": upgrade.id,
		"name": upgrade.name,
		"rarity": rarity.name,
		"amount": amount,
		"cost": cost,
		"description": upgrade.text % amount_text,
		"chance_percent": roundi(100.0 * upgrade.chance / total_chance),
	}


static func _pick_weighted(items: Array[Dictionary], weight_key: String) -> Dictionary:
	var total := 0.0
	for item in items:
		total += float(item[weight_key])
	var roll := randf() * total
	for item in items:
		roll -= float(item[weight_key])
		if roll <= 0.0:
			return item
	return items[items.size() - 1]
