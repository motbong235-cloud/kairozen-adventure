extends Node
## Local, offline save system.
## Writes user://save.json with a checksum, keeps a backup (user://save.bak) and
## falls back to a fresh profile if both files are missing or corrupted.

const SAVE_PATH := "user://save.json"
const BACKUP_PATH := "user://save.bak"
const TMP_PATH := "user://save.tmp"
const VERSION := 1
const SALT := "kairozen-adventure-v1"


func default_profile() -> Dictionary:
	return {
		"version": VERSION,
		"char_chosen": false,
		"character": "male",
		"chars": {
			"male": {"level": 1, "exp": 0},
			"female": {"level": 1, "exp": 0},
		},
		"coins": 200,
		"diamonds": 10,
		"highest_level": 1,
		"completed": {},
		"inventory": {"hp_potion": 3, "mp_potion": 2, "iron_sword": 1, "apprentice_blade": 1, "cloth_armor": 1},
		"equipment": {
			"male": {"weapon": "iron_sword", "armor": "cloth_armor"},
			"female": {"weapon": "apprentice_blade", "armor": "cloth_armor"},
		},
		"skills": {"arc_wave": 1, "guardian_burst": 1, "mana_bolt": 1, "starfall": 1},
		"settings": {"lang": "km", "music": 0.8, "sfx": 1.0, "graphics": "medium", "shadows": true, "vibration": true},
	}


func _checksum(data: Dictionary) -> String:
	return (JSON.stringify(data, "", true) + SALT).md5_text()


func save_profile(profile: Dictionary) -> bool:
	var wrapper := {"data": profile, "sum": _checksum(profile)}
	var f := FileAccess.open(TMP_PATH, FileAccess.WRITE)
	if f == null:
		push_warning("Cannot write save file")
		return false
	f.store_string(JSON.stringify(wrapper))
	f.close()
	# keep the previous good save as a backup, then promote the new one
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.copy_absolute(SAVE_PATH, BACKUP_PATH)
	var err := DirAccess.rename_absolute(TMP_PATH, SAVE_PATH)
	if err != OK:
		# some platforms cannot rename over an existing file
		DirAccess.remove_absolute(SAVE_PATH)
		err = DirAccess.rename_absolute(TMP_PATH, SAVE_PATH)
	return err == OK


func _read(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var wrapper: Variant = JSON.parse_string(f.get_as_text())
	if typeof(wrapper) != TYPE_DICTIONARY or not wrapper.has("data") or not wrapper.has("sum"):
		return null
	var data: Variant = wrapper["data"]
	if typeof(data) != TYPE_DICTIONARY or _checksum(data) != str(wrapper["sum"]):
		return null
	return data


func load_profile() -> Dictionary:
	var data: Variant = _read(SAVE_PATH)
	if data == null:
		data = _read(BACKUP_PATH)
		if data != null:
			push_warning("Main save was corrupted; restored from backup")
	if data == null:
		return default_profile()
	return _merge_defaults(data, default_profile())


## Adds any keys missing from an older/partial save without touching existing values.
func _merge_defaults(data: Dictionary, defaults: Dictionary) -> Dictionary:
	for k in defaults.keys():
		if not data.has(k):
			data[k] = defaults[k]
		elif typeof(defaults[k]) == TYPE_DICTIONARY and typeof(data[k]) == TYPE_DICTIONARY:
			data[k] = _merge_defaults(data[k], defaults[k])
		elif typeof(defaults[k]) != typeof(data[k]) and not (typeof(defaults[k]) in [TYPE_INT, TYPE_FLOAT] and typeof(data[k]) in [TYPE_INT, TYPE_FLOAT]):
			data[k] = defaults[k]
	data["version"] = VERSION
	return data


func delete_save() -> void:
	for p in [SAVE_PATH, BACKUP_PATH, TMP_PATH]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
