extends Node

@onready var score_counter: Label = $ScoreCounter

var score = 0

func add_point():
	score += 1
	score_counter.text = "You collected " + str(score) + " coins."
