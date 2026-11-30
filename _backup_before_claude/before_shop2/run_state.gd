extends RefCounted
## The current run: which level you're on and which upgrades you've bought.
## Starting a new game from the main menu resets it. Dying only restarts the level.
## Use it from any script with:  const RunState = preload("res://scripts/run_state.gd")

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
static var coins_this_level: int = 0
static var _bonus: Dictionary = {}  # upgrade id -> total bonus bought so far


static func new_run() -> void:
	level_index = 0
	coins_this_level = 0
	_bonus = {}


## Keeps the level number right even if you start a level straight from the editor (F6)
static func sync_with_scene(scene_path: String) -> void:
	var index := LEVELS.find(scene_path)
	if index != -1:
		level_index = index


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


## Called by the finish line. The upgrade screen shows the shop, or the victory screen after the last level.
static func finish_level(tree: SceneTree, coins_earned: int) -> void:
	coins_this_level = coins_earned
	tree.change_scene_to_file(UPGRADE_SCREEN)


static func start_next_level(tree: SceneTree) -> void:
	level_index = mini(level_index + 1, LEVELS.size() - 1)
	tree.change_scene_to_file(LEVELS[level_index])
