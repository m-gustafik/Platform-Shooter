extends RefCounted
## The player's money. Coins stay through deaths, restarts and closing the game.
## Use it from any script with:  const Wallet = preload("res://scripts/wallet.gd")
##   Wallet.add(5)            -> gives coins
##   Wallet.spend(20)         -> takes coins, returns false if you can't afford it
##   Wallet.get_coins()       -> how many you have

const SAVE_PATH := "user://wallet.cfg"

static var _coins: int = 0
static var _loaded: bool = false


static func get_coins() -> int:
	_ensure_loaded()
	return _coins


static func add(amount: int) -> void:
	_ensure_loaded()
	_coins += amount
	_save()


static func spend(amount: int) -> bool:
	_ensure_loaded()
	if _coins < amount:
		return false
	_coins -= amount
	_save()
	return true


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		_coins = int(cfg.get_value("wallet", "coins", 0))


static func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("wallet", "coins", _coins)
	cfg.save(SAVE_PATH)
