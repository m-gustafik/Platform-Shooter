extends CanvasLayer

@onready var health_bar: ProgressBar = $Control/HealthBar
@onready var ammo_bar: ProgressBar = $Control/AmmoBar
@onready var dev_menu_button: MenuButton = $Control/DevMenuButton

var player: Node = null
var gun: Node = null

# Match these IDs to the ones set in the Inspector
enum DevMenuItems {
	GOD_MODE = 0,
	INFINITE_AMMO = 1,
	FLYING_MODE = 2,
	HEAL_PLAYER = 3,
	RELOAD_SCENE = 4
}

func _ready() -> void:
	# Setup Player & Gun
	var players = get_tree().get_nodes_in_group("player")
	if players.size() > 0:
		player = players[0]
		health_bar.max_value = player.max_health
		health_bar.value = player.health
		player.health_changed.connect(_on_player_health_changed)

		gun = player.get_node("GunPivot")
		gun.ammo_changed.connect(_on_ammo_changed)
		_on_ammo_changed(gun.current_ammo, gun.max_ammo)

	# Setup Dev Menu
	dev_menu_button.visible = DevMode.is_dev_mode_enabled
	DevMode.dev_mode_toggled.connect(_on_dev_mode_toggled)

	var popup: PopupMenu = dev_menu_button.get_popup()
	popup.hide_on_checkable_item_selection = false
	popup.id_pressed.connect(_on_dev_menu_item_pressed)
	popup.about_to_popup.connect(_on_dev_menu_opened)
	popup.popup_hide.connect(_on_dev_menu_closed)

	sync_dev_menu_checkboxes()

func _on_dev_menu_opened() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _on_dev_menu_closed() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN

func sync_dev_menu_checkboxes() -> void:
	var popup: PopupMenu = dev_menu_button.get_popup()
	
	# Update God Mode checkmark
	var god_idx: int = popup.get_item_index(DevMenuItems.GOD_MODE)
	if god_idx != -1:
		popup.set_item_checked(god_idx, DevMode.god_mode)

	# Update Infinite Ammo checkmark
	var ammo_idx: int = popup.get_item_index(DevMenuItems.INFINITE_AMMO)
	if ammo_idx != -1:
		popup.set_item_checked(ammo_idx, DevMode.infinite_ammo)
		
		# Sync Flying Mode checkbox
	var fly_idx: int = popup.get_item_index(DevMenuItems.FLYING_MODE)
	if fly_idx != -1:
		popup.set_item_checked(fly_idx, DevMode.flying_mode)

func _on_dev_mode_toggled(enabled: bool) -> void:
	dev_menu_button.visible = enabled

	# If Dev Mode was turned off, disable all active cheats and uncheck the items
	if not enabled:
		DevMode.god_mode = false
		DevMode.infinite_ammo = false
		DevMode.flying_mode = false
		sync_dev_menu_checkboxes()

func _on_dev_menu_item_pressed(id: int) -> void:
	var popup: PopupMenu = dev_menu_button.get_popup()
	
	match id:
		DevMenuItems.GOD_MODE:
			DevMode.god_mode = !DevMode.god_mode
			var idx: int = popup.get_item_index(DevMenuItems.GOD_MODE)
			popup.set_item_checked(idx, DevMode.god_mode)
			print("God_mode: ",DevMode.god_mode)

		DevMenuItems.INFINITE_AMMO:
			DevMode.infinite_ammo = !DevMode.infinite_ammo
			var idx: int = popup.get_item_index(DevMenuItems.INFINITE_AMMO)
			popup.set_item_checked(idx, DevMode.infinite_ammo)
			print("Infinite_ammo: ",DevMode.infinite_ammo)
			
		DevMenuItems.FLYING_MODE:
			DevMode.flying_mode = !DevMode.flying_mode
			var idx: int = popup.get_item_index(DevMenuItems.FLYING_MODE)
			popup.set_item_checked(idx, DevMode.flying_mode)
			print("Fly_mode: ",DevMode.flying_mode)

		DevMenuItems.HEAL_PLAYER:
			if player and player.has_method("heal"):
				player.heal(player.max_health)
				print("DevHealed_player")

		DevMenuItems.RELOAD_SCENE:
			get_tree().reload_current_scene()
			print("DevReloaded_scene")


func _on_ammo_changed(current_ammo: int, max_ammo: int) -> void:
	ammo_bar.max_value = max_ammo
	ammo_bar.value = current_ammo

func _on_player_health_changed(current_health: int, max_health: int) -> void:
	health_bar.max_value = max_health
	health_bar.value = current_health
