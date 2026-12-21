class_name SaveManager
extends RefCounted

const SAVE_PATH := "user://save.json"

var max_unlocked_level: int = 1
var stars: Dictionary = {} # String(level_id) -> int (1..3)
var muted: bool = false


func load_data() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return
	var text := file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var data: Dictionary = parsed
	max_unlocked_level = maxi(1, int(data.get("max_unlocked_level", 1)))
	muted = bool(data.get("muted", false))
	var saved_stars: Variant = data.get("stars", {})
	stars = {}
	if typeof(saved_stars) == TYPE_DICTIONARY:
		for key in saved_stars.keys():
			stars[str(key)] = clampi(int(saved_stars[key]), 0, 3)


func save_data() -> void:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		return
	var payload := {
		"max_unlocked_level": max_unlocked_level,
		"stars": stars,
		"muted": muted
	}
	file.store_string(JSON.stringify(payload, "\t"))
	file.close()


func get_stars(level_id: int) -> int:
	return int(stars.get(str(level_id), 0))


func record_win(level_id: int, earned_stars: int, total_levels: int) -> void:
	var key := str(level_id)
	var prev := int(stars.get(key, 0))
	if earned_stars > prev:
		stars[key] = clampi(earned_stars, 1, 3)
	if level_id + 1 <= total_levels and level_id + 1 > max_unlocked_level:
		max_unlocked_level = level_id + 1
	save_data()


func set_muted(value: bool) -> void:
	muted = value
	save_data()


func is_unlocked(level_id: int) -> bool:
	return level_id <= max_unlocked_level


func get_total_stars() -> int:
	var total := 0
	for k in stars.keys():
		total += int(stars[k])
	return total
