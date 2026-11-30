extends RefCounted
## POWERS: the free reward after every level. Pick 1 of 3.
## Each power changes how you play for the rest of the run and can only be picked once,
## so with 11 powers and 4 picks per run, every run turns out different.
##
## To add a power: add an entry here, then check RunState.has_power("its_id") where it matters.

const RunState = preload("res://scripts/run_state.gd")

const POWERS: Array[Dictionary] = [
	{"id": "twin_shot", "name": "Twin Shot", "icon": "=>", "rarity": "Rare",
		"text": "Every shot fires 2 bullets in a small spread (75% damage each)."},
	{"id": "ricochet", "name": "Ricochet", "icon": "/\\", "rarity": "Common",
		"text": "Bullets bounce off walls and floors up to 2 times."},
	{"id": "pierce", "name": "Piercing Rounds", "icon": ">>", "rarity": "Common",
		"text": "Bullets fly through up to 2 enemies."},
	{"id": "explosive", "name": "Explosive Rounds", "icon": "(*)", "rarity": "Epic",
		"text": "Bullets explode on impact and hurt every enemy close by."},
	{"id": "homing", "name": "Smart Bullets", "icon": "~>", "rarity": "Epic",
		"text": "Bullets curve toward the nearest enemy."},
	{"id": "vampire", "name": "Vampire Fangs", "icon": "<3", "rarity": "Rare",
		"text": "Every enemy you kill heals you 12 HP."},
	{"id": "adrenaline", "name": "Adrenaline", "icon": "!!", "rarity": "Rare",
		"text": "Kills refill your air boosts and give back 2 bullets."},
	{"id": "sky_walker", "name": "Sky Walker", "icon": "^^", "rarity": "Common",
		"text": "+2 air boosts: shoot down more times before you land."},
	{"id": "trigger_happy", "name": "Trigger Happy", "icon": "|||", "rarity": "Common",
		"text": "Shoot 40% faster and bullets reload 25% faster."},
	{"id": "glass_cannon", "name": "Glass Cannon", "icon": "!", "rarity": "Rare",
		"text": "+80% damage, but 35% less max health. Risky!"},
	{"id": "golden_touch", "name": "Golden Touch", "icon": "$", "rarity": "Epic",
		"text": "Every coin you pick up is worth double."},
]

## weight = how often a rarity is picked, luck = change per Lucky Clover (shop item)
const RARITY_WEIGHTS := {
	"Common": {"weight": 55.0, "luck": -12.0},
	"Rare": {"weight": 32.0, "luck": 7.0},
	"Epic": {"weight": 13.0, "luck": 5.0},
}


static func by_id(id: String) -> Dictionary:
	for p in POWERS:
		if p.id == id:
			return p
	return {}


static func rarity_weight(rarity: String) -> float:
	var r: Dictionary = RARITY_WEIGHTS[rarity]
	return maxf(2.0, float(r.weight) + float(r.luck) * RunState.get_bonus("luck"))


## Chance (0-100) to roll each rarity, shown on the reward screen
static func rarity_percent(rarity: String) -> int:
	var total := 0.0
	for key in RARITY_WEIGHTS:
		total += rarity_weight(key)
	return roundi(100.0 * rarity_weight(rarity) / total)


## Up to `count` different powers you don't have yet, weighted by rarity
static func roll(count: int) -> Array[Dictionary]:
	var pool: Array[Dictionary] = []
	for p in POWERS:
		if not RunState.has_power(p.id):
			pool.append(p)
	var picks: Array[Dictionary] = []
	while picks.size() < count and not pool.is_empty():
		var total := 0.0
		for p in pool:
			total += rarity_weight(p.rarity)
		var roll_value := randf() * total
		var chosen: Dictionary = pool[pool.size() - 1]
		for p in pool:
			roll_value -= rarity_weight(p.rarity)
			if roll_value <= 0.0:
				chosen = p
				break
		pool.erase(chosen)
		picks.append(chosen)
	return picks
