extends RefCounted
## The current run: which level you're on, what you've bought, and the coins you're carrying.
## Starting a new game from the main menu resets it. Dying only restarts the level.
## Use it from any script with:  const RunState = preload("res://scripts/run_state.gd")
##
## Coins you pick up are only "carried" (pending_coins). They go into the Wallet when you
## reach the finish line. Die or quit and the carried coins are lost.

const Wallet = preload("res://scripts/wallet.gd")

const LEVELS: Array[String] = [
	"res://scenes/game.tscn",
	"res://scenes/level_2.tscn",
	"res://scenes/level_3.tscn",
	"res://scenes/level_4.tscn",
	"res://scenes/level_5.tscn",
]
const UPGRADE_SCREEN := "res://scenes/upgrade_screen.tscn"
const MAIN_MENU := "res://scenes/main_menu.tscn"

static var level_index: int = 0
static var pending_coins: int = 0      # picked up this attempt, not banked yet
static var took_damage: bool = false   # for the "Flawless" bonus
static var last_results: Dictionary = {}  # what the finished level paid out (read by the reward screen)
static var _bonus: Dictionary = {}     # shop upgrade / item id -> total amount bought this run
static var powers: Array[String] = []  # ids of the powers picked this run (see powers.gd)


static func new_run() -> void:
	level_index = 0
	pending_coins = 0
	took_damage = false
	last_results = {}
	_bonus = {}
	powers = []


## Called by the HUD every time a level (re)starts
static func begin_level_attempt(scene_path: String) -> void:
	var index := LEVELS.find(scene_path)
	if index != -1:
		level_index = index  # keeps the number right when starting a level from the editor (F6)
	pending_coins = 0
	took_damage = false


static func add_pending_coins(amount: int) -> void:
	pending_coins += amount


static func level_number() -> int:
	return level_index + 1


static func level_count() -> int:
	return LEVELS.size()


static func is_last_level() -> bool:
	return level_index >= LEVELS.size() - 1


static func get_bonus(id: String) -> float:
	return float(_bonus.get(id, 0.0))


static func add_bonus(id: String, amount: float) -> void:
	_bonus[id] = get_bonus(id) + amount


static func has_power(id: String) -> bool:
	return id in powers


static func add_power(id: String) -> void:
	if not has_power(id):
		powers.append(id)


static func clear_bonus() -> int:
	return 5 + 3 * level_index


static func flawless_bonus() -> int:
	return 5 + 2 * level_index


## Banks the carried coins plus the level rewards. Returns the results so the goal can show them.
static func complete_level() -> Dictionary:
	var flawless := 0 if took_damage else flawless_bonus()
	last_results = {
		"level": level_number(),
		"collected": pending_coins,
		"clear_bonus": clear_bonus(),
		"flawless_bonus": flawless,
		"total": pending_coins + clear_bonus() + flawless,
	}
	Wallet.add(int(last_results.total))
	pending_coins = 0
	return last_results


static func go_to_reward_screen(tree: SceneTree) -> void:
	tree.change_scene_to_file(UPGRADE_SCREEN)


static func start_next_level(tree: SceneTree) -> void:
	level_index = mini(level_index + 1, LEVELS.size() - 1)
	tree.change_scene_to_file(LEVELS[level_index])
