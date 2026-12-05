extends Node
## Static game data loaded from res://data/*.json (characters, items, skills, enemies, worlds).

var characters: Dictionary = {}
var items: Dictionary = {}
var skills: Dictionary = {}
var enemies: Dictionary = {}
var worlds: Array = []


func _ready() -> void:
	characters = _load("res://data/characters.json", {})
	items = _load("res://data/items.json", {})
	skills = _load("res://data/skills.json", {})
	enemies = _load("res://data/enemies.json", {})
	worlds = _load("res://data/worlds.json", [])


func _load(path: String, fallback: Variant) -> Variant:
	if not FileAccess.file_exists(path):
		push_error("Missing data file: " + path)
		return fallback
	var f := FileAccess.open(path, FileAccess.READ)
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if parsed == null:
		push_error("Invalid JSON: " + path)
		return fallback
	return parsed


func get_level(level_id: int) -> Dictionary:
	for w in worlds:
		for lv in w["levels"]:
			if int(lv["id"]) == level_id:
				return lv
	return {}


func get_world_of_level(level_id: int) -> Dictionary:
	for w in worlds:
		for lv in w["levels"]:
			if int(lv["id"]) == level_id:
				return w
	return {}


func color(hex: String) -> Color:
	return Color.html(hex)
