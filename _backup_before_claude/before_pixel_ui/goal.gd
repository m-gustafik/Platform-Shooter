extends Area2D

## Finish line: touching it banks the coins you carried, shows the rewards,
## then opens the reward + shop screen.

const Wallet = preload("res://scripts/wallet.gd")
const RunState = preload("res://scripts/run_state.gd")
const UiStyle = preload("res://scripts/ui_style.gd")

## Leave empty to go to the upgrade shop / next level. Set a scene to jump somewhere else instead.
@export_file("*.tscn") var next_scene: String = ""
@export var wait_time: float = 2.5

var _done: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if _done or not body.is_in_group("player"):
		return
	_done = true

	var r := RunState.complete_level()
	get_tree().call_group("coin_listeners", "on_coin_collected", 0)  # HUD shows the new total
	_show_results(r)

	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# This timer keeps running while the game is paused
	await get_tree().create_timer(wait_time, true).timeout
	get_tree().paused = false
	if next_scene.is_empty():
		RunState.go_to_reward_screen(get_tree())
	else:
		get_tree().change_scene_to_file(next_scene)


func _show_results(r: Dictionary) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.08, 0.65)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(center)
	var panel := UiStyle.panel(UiStyle.ACCENT)
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(440, 0)
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)

	column.add_child(UiStyle.label("LEVEL %d COMPLETE!" % r.level, 38, UiStyle.ACCENT, true))
	_add_line(column, "Coins collected", "+%d" % r.collected, UiStyle.TEXT)
	_add_line(column, "Level clear bonus", "+%d" % r.clear_bonus, UiStyle.TEXT)
	if int(r.flawless_bonus) > 0:
		_add_line(column, "Flawless (no damage)", "+%d" % r.flawless_bonus, UiStyle.GOOD)
	else:
		_add_line(column, "Flawless bonus", "missed", Color(0.5, 0.52, 0.6))
	var line := ColorRect.new()
	line.color = Color(1, 1, 1, 0.2)
	line.custom_minimum_size = Vector2(0, 2)
	column.add_child(line)
	_add_line(column, "Banked", "+%d" % r.total, UiStyle.ACCENT)
	_add_line(column, "Coins", str(Wallet.get_coins()), UiStyle.ACCENT)
	UiStyle.pop_in(panel)


func _add_line(column: VBoxContainer, title: String, value: String, color: Color) -> void:
	var row := HBoxContainer.new()
	column.add_child(row)
	var left := UiStyle.label(title, 20, UiStyle.SOFT)
	left.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(left)
	row.add_child(UiStyle.label(value, 22, color, true))
