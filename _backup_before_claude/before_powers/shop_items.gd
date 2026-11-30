extends RefCounted
## Items sold for coins in the shop between levels.
## These aren't stat boosts (those are the free level rewards in upgrades.gd), they change how you play.
## Everything you buy lasts until the end of the run.

const RunState = preload("res://scripts/run_state.gd")
const Wallet = preload("res://scripts/wallet.gd")

## max = how many you can own at once. price_step = extra cost for every one you already own.
const ITEMS: Array[Dictionary] = [
	{"id": "extra_life", "name": "Second Chance", "icon": "+1UP", "color": Color(1.0, 0.45, 0.5),
		"text": "Die and get back up with half health instead of restarting. Used up when it saves you.",
		"price": 25, "price_step": 15, "max": 3},
	{"id": "shield", "name": "Bubble Shield", "icon": "( )", "color": Color(0.4, 0.8, 1.0),
		"text": "Blocks the first hit in every level. Each extra shield blocks one more hit.",
		"price": 18, "price_step": 14, "max": 3},
	{"id": "magnet", "name": "Coin Magnet", "icon": "<$>", "color": Color(1.0, 0.85, 0.2),
		"text": "Nearby coins fly to you. Each one you own pulls from further away.",
		"price": 12, "price_step": 10, "max": 3},
	{"id": "pierce", "name": "Piercing Rounds", "icon": ">>>", "color": Color(1.0, 0.6, 0.25),
		"text": "Bullets fly through enemies: each one you own lets them hit one more.",
		"price": 22, "price_step": 18, "max": 2},
	{"id": "greed", "name": "Greedy Pouch", "icon": "$$", "color": Color(0.5, 1.0, 0.5),
		"text": "Enemies drop 1 more coin each.",
		"price": 15, "price_step": 12, "max": 3},
	{"id": "luck", "name": "Lucky Clover", "icon": "*", "color": Color(0.8, 0.45, 1.0),
		"text": "Rare and Epic level rewards show up more often.",
		"price": 14, "price_step": 10, "max": 3},
]


static func owned(item: Dictionary) -> int:
	return int(RunState.get_bonus(item.id))


static func price(item: Dictionary) -> int:
	return int(item.price) + int(item.price_step) * owned(item)


static func is_maxed(item: Dictionary) -> bool:
	return owned(item) >= int(item.max)


static func can_buy(item: Dictionary) -> bool:
	return not is_maxed(item) and Wallet.get_coins() >= price(item)


static func buy(item: Dictionary) -> bool:
	if is_maxed(item) or not Wallet.spend(price(item)):
		return false
	RunState.add_bonus(item.id, 1.0)
	return true
