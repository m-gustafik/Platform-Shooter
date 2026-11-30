extends Area2D

## Finish line: touching it banks the coins you carried, shows the rewards,
## then opens the reward + shop screen.

const Sfx = preload("res://scripts/sfx.gd")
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
	Sfx.play(self, "level_complete")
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
	dim.color = Color(0.14, 0.11, 0.1, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(center)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	center.add_child(column)
	column.add_child(UiStyle.label("LEVEL %d CLEAR!" % r.level, 48, UiStyle.TEXT, true))

	var panel := UiStyle.panel("panel", 6, 2)
	column.add_child(panel)
	var lines := VBoxContainer.new()
	lines.custom_minimum_size = Vector2(380, 0)
	lines.add_theme_constant_override("separation", 6)
	panel.add_child(lines)
	_add_line(lines, "COINS", "+%d" % r.collected, UiStyle.INK)
	_add_line(lines, "LEVEL BONUS", "+%d" % r.clear_bonus, UiStyle.INK)
	if int(r.flawless_bonus) > 0:
		_add_line(lines, "FLAWLESS!", "+%d" % r.flawless_bonus, UiStyle.GOOD_INK)
	else:
		_add_line(lines, "FLAWLESS", "-", UiStyle.INK_SOFT)
	var line := ColorRect.new()
	line.color = UiStyle.INK_SOFT
	line.custom_minimum_size = Vector2(0, UiStyle.PX)
	lines.add_child(line)
	_add_line(lines, "BANKED", "+%d" % r.total, UiStyle.INK)

	var badge_row := CenterContainer.new()
	badge_row.add_child(UiStyle.coin_badge(Wallet.get_coins()))
	column.add_child(badge_row)
	UiStyle.pop_in(column)


func _add_line(lines: VBoxContainer, title: String, value: String, color: Color) -> void:
	var row := HBoxContainer.new()
	lines.add_child(row)
	var left := UiStyle.ink(title, 24, UiStyle.INK_SOFT, true)
	left.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(left)
	row.add_child(UiStyle.ink(value, 24, color, true))
