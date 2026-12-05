extends RefCounted
## XP curve and stat formulas (static helpers).

const MAX_LEVEL := 50


static func exp_for_next(level: int) -> int:
	return int(60.0 * pow(float(level), 1.4))


static func base_stats(char_id: String, level: int) -> Dictionary:
	var c: Dictionary = DB.characters[char_id]
	var b: Dictionary = c["base"]
	var p: Dictionary = c["per_level"]
	var l: float = float(level - 1)
	return {
		"hp": int(b["hp"] + p["hp"] * l),
		"mp": int(b["mp"] + p["mp"] * l),
		"atk": int(b["atk"] + p["atk"] * l),
		"def": int(b["def"] + p["def"] * l),
		"speed": float(b["speed"]),
		"crit": float(c.get("crit", 0.1)),
	}


## Damage = attack * multiplier minus half the defender's defence (never below 1).
static func damage(atk: float, mult: float, defense: float, crit_chance: float = 0.0) -> Dictionary:
	var is_crit: bool = randf() < crit_chance
	var raw: float = atk * mult * randf_range(0.92, 1.08)
	if is_crit:
		raw *= 1.6
	return {"amount": maxi(1, int(round(raw - defense * 0.5))), "crit": is_crit}
