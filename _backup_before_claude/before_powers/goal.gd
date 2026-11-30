extends Area2D

## Finish line: touching it banks the coins you carried, shows the rewards,
## then opens the reward + shop screen.

const Wallet = preload("res://scripts/wallet.gd")
const RunState = preload("res://scripts/run_state.gd")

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
	var text := "LEVEL %d COMPLETE!\n\nCoins collected: +%d\nLevel clear bonus: +%d" % [r.level, r.collected, r.clear_bonus]
	if int(r.flawless_bonus) > 0:
		text += "\nFlawless bonus: +%d" % r.flawless_bonus
	text += "\n\nCoins: %d" % Wallet.get_coins()
	get_tree().call_group("coin_listeners", "on_coin_collected", 0)  # HUD shows the new total
	_show_message(text)

	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# This timer keeps running while the game is paused
	await get_tree().create_timer(wait_time, true).timeout
	get_tree().paused = false
	if next_scene.is_empty():
		RunState.go_to_reward_screen(get_tree())
	else:
		get_tree().change_scene_to_file(next_scene)


func _show_message(text: String) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)

	var label := Label.new()
	label.text = text
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", load("res://assets/fonts/PixelOperator8-Bold.ttf"))
	label.add_theme_font_size_override("font_size", 48)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 10)
	layer.add_child(label)
