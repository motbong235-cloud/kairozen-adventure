extends Node
## Global game state: profile (saved), current run context, scene routing, graphics settings.

signal profile_changed

const Progression := preload("res://scripts/progression/progression.gd")
const Inv := preload("res://scripts/inventory/inventory.gd")
const UI := preload("res://scripts/ui/ui.gd")

const SCENES := {
	"boot": "res://scenes/main/Boot.tscn",
	"menu": "res://scenes/ui/MainMenu.tscn",
	"char": "res://scenes/ui/CharacterSelect.tscn",
	"worlds": "res://scenes/ui/WorldSelect.tscn",
	"levels": "res://scenes/ui/LevelSelect.tscn",
	"inventory": "res://scenes/ui/InventoryScreen.tscn",
	"skills": "res://scenes/ui/SkillsScreen.tscn",
	"shop": "res://scenes/ui/ShopScreen.tscn",
	"settings": "res://scenes/ui/SettingsScreen.tscn",
	"level": "res://scenes/gameplay/Level.tscn",
}

var profile: Dictionary = {}
var run: Dictionary = {}            # {level_id:int}
var selected_world: int = 1
var _fade: ColorRect
var _changing: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	profile = Save.load_profile()
	Loc.set_language(str(profile["settings"]["lang"]))
	get_tree().root.theme = UI.make_theme()
	apply_graphics()
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	_fade = ColorRect.new()
	_fade.color = Color(0.03, 0.02, 0.08, 1.0)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.modulate.a = 0.0
	layer.add_child(_fade)
	Engine.max_fps = 60


func save() -> void:
	Save.save_profile(profile)


func goto(scene_key: String) -> void:
	if _changing or not SCENES.has(scene_key):
		return
	_changing = true
	get_tree().paused = false
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	var t := create_tween()
	t.tween_property(_fade, "modulate:a", 1.0, 0.18)
	await t.finished
	get_tree().change_scene_to_file(SCENES[scene_key])
	await get_tree().process_frame
	await get_tree().process_frame
	var t2 := create_tween()
	t2.tween_property(_fade, "modulate:a", 0.0, 0.22)
	await t2.finished
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_changing = false


# ---------------------------------------------------------------- character
func current_char() -> String:
	return str(profile["character"])


func char_level(char_id: String) -> int:
	return int(profile["chars"][char_id]["level"])


func char_exp(char_id: String) -> int:
	return int(profile["chars"][char_id]["exp"])


## Final stats = level-based stats + equipment.
func get_stats(char_id: String) -> Dictionary:
	var s: Dictionary = Progression.base_stats(char_id, char_level(char_id))
	var b: Dictionary = Inv.bonuses(char_id)
	s["hp"] += b["hp"]
	s["mp"] += b["mp"]
	s["atk"] += b["atk"]
	s["def"] += b["def"]
	return s


## Adds EXP; returns the number of levels gained.
func add_exp(char_id: String, amount: int) -> int:
	var c: Dictionary = profile["chars"][char_id]
	var gained := 0
	c["exp"] = int(c["exp"]) + amount
	while int(c["level"]) < Progression.MAX_LEVEL and int(c["exp"]) >= Progression.exp_for_next(int(c["level"])):
		c["exp"] = int(c["exp"]) - Progression.exp_for_next(int(c["level"]))
		c["level"] = int(c["level"]) + 1
		gained += 1
	if int(c["level"]) >= Progression.MAX_LEVEL:
		c["exp"] = 0
	profile_changed.emit()
	return gained


func add_currency(coins: int, diamonds: int) -> void:
	profile["coins"] = int(profile["coins"]) + coins
	profile["diamonds"] = int(profile["diamonds"]) + diamonds
	profile_changed.emit()


# ---------------------------------------------------------------- levels
func is_level_unlocked(level_id: int) -> bool:
	return level_id <= int(profile["highest_level"])


func complete_level(level_id: int) -> void:
	var key := str(level_id)
	var done: Dictionary = profile["completed"]
	done[key] = int(done.get(key, 0)) + 1
	var nxt: int = level_id + 1
	if nxt <= 25 and nxt > int(profile["highest_level"]):
		profile["highest_level"] = nxt
	save()


func start_level(level_id: int) -> void:
	run = {"level_id": level_id}
	goto("level")


func skill_level(skill_id: String) -> int:
	return int(profile["skills"].get(skill_id, 1))


# ---------------------------------------------------------------- settings
func set_setting(key: String, value: Variant) -> void:
	profile["settings"][key] = value
	if key == "lang":
		Loc.set_language(str(value))
	if key == "graphics" or key == "shadows":
		apply_graphics()
	save()


func apply_graphics() -> void:
	var vp := get_tree().root
	var q: String = str(profile["settings"]["graphics"])
	match q:
		"low":
			vp.scaling_3d_scale = 0.7
			vp.msaa_3d = Viewport.MSAA_DISABLED
		"high":
			vp.scaling_3d_scale = 1.0
			vp.msaa_3d = Viewport.MSAA_2X
		_:
			vp.scaling_3d_scale = 0.85
			vp.msaa_3d = Viewport.MSAA_DISABLED
	for n in get_tree().get_nodes_in_group("sun"):
		n.shadow_enabled = shadows_on()


func shadows_on() -> bool:
	return bool(profile["settings"]["shadows"]) and str(profile["settings"]["graphics"]) != "low"


func vibrate(ms: int) -> void:
	if bool(profile["settings"].get("vibration", true)):
		Input.vibrate_handheld(ms)


## The active level's effects node (damage numbers, telegraphs, bursts). May be null outside levels.
func fx() -> Node:
	return get_tree().get_first_node_in_group("fx")
