extends Node
## Persistent high score save/load.

const SAVE_PATH := "user://highscores.dat"

var high_score := 0.0
var high_score_distance := 0.0
var high_score_landings := 0
var total_deaths := 0
var highest_stage := 0


func _ready() -> void:
	load_data()


func submit_score(score: float, distance: float, landings: int) -> bool:
	var is_new := false
	if score > high_score:
		high_score = score
		high_score_distance = distance
		high_score_landings = landings
		is_new = true
	if is_new:
		save_data()
	return is_new


func add_death() -> void:
	total_deaths += 1
	save_data()


func submit_stage(stage: int) -> void:
	if stage > highest_stage:
		highest_stage = stage
		save_data()


func save_data() -> void:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		file.store_var(high_score)
		file.store_var(high_score_distance)
		file.store_var(high_score_landings)
		file.store_var(total_deaths)
		file.store_var(highest_stage)


func load_data() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	# Delete corrupted/old format saves and start fresh
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not file or file.get_length() < 12:
		_delete_save()
		return
	var v1 = file.get_var()
	var v2 = file.get_var()
	var v3 = file.get_var()
	if v1 == null or v2 == null or v3 == null:
		_delete_save()
		return
	high_score = v1
	high_score_distance = v2
	high_score_landings = v3
	var v4 = file.get_var()
	if v4 != null:
		total_deaths = v4
	var v5 = file.get_var()
	if v5 != null:
		highest_stage = v5


func reset_all() -> void:
	_delete_save()


func _delete_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)
	high_score = 0.0
	high_score_distance = 0.0
	high_score_landings = 0
	total_deaths = 0
	highest_stage = 0
