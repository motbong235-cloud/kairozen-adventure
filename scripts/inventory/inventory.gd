extends RefCounted
## Inventory / equipment / shop operations on Game.profile (static helpers).


static func count(item_id: String) -> int:
	return int(Game.profile["inventory"].get(item_id, 0))


static func add(item_id: String, n: int = 1) -> void:
	if not DB.items.has(item_id):
		return
	var inv: Dictionary = Game.profile["inventory"]
	inv[item_id] = int(inv.get(item_id, 0)) + n
	Game.save()


static func remove(item_id: String, n: int = 1) -> bool:
	var inv: Dictionary = Game.profile["inventory"]
	if int(inv.get(item_id, 0)) < n:
		return false
	inv[item_id] = int(inv[item_id]) - n
	if int(inv[item_id]) <= 0:
		inv.erase(item_id)
	return true


static func equipped(char_id: String, slot: String) -> String:
	return str(Game.profile["equipment"][char_id].get(slot, ""))


static func equip(char_id: String, item_id: String) -> bool:
	if not DB.items.has(item_id) or count(item_id) <= 0:
		return false
	var slot: String = DB.items[item_id]["type"]
	if slot != "weapon" and slot != "armor":
		return false
	Game.profile["equipment"][char_id][slot] = item_id
	Game.save()
	Game.profile_changed.emit()
	return true


## Returns true if the purchase succeeded.
static func buy(item_id: String) -> bool:
	if not DB.items.has(item_id):
		return false
	var it: Dictionary = DB.items[item_id]
	var price: int = int(it["price"])
	var cur: String = it["currency"]
	if int(Game.profile[cur]) < price:
		return false
	var t: String = it["type"]
	if t != "potion" and count(item_id) > 0:
		return false  # gear can only be bought once
	Game.profile[cur] = int(Game.profile[cur]) - price
	var inv: Dictionary = Game.profile["inventory"]
	inv[item_id] = int(inv.get(item_id, 0)) + 1
	Game.save()
	Game.profile_changed.emit()
	return true


## Sum of equipment bonuses for a character.
static func bonuses(char_id: String) -> Dictionary:
	var out := {"atk": 0, "def": 0, "hp": 0, "mp": 0}
	for slot in ["weapon", "armor"]:
		var id: String = equipped(char_id, slot)
		if id != "" and DB.items.has(id):
			var it: Dictionary = DB.items[id]
			for k in out.keys():
				out[k] += int(it.get(k, 0))
	return out
