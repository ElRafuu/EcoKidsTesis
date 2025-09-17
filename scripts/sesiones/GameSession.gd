extends Node
var current_level_path := ""
var total := 0
var correct := 0
var stars := 0
var time_ms := 0

func set_results(level_path: String, total_q: int, correct_q: int, stars_q: int, elapsed_ms: int) -> void:
	current_level_path = level_path
	total = total_q
	correct = correct_q
	stars = stars_q
	time_ms = elapsed_ms
