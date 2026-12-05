extends "res://scripts/ui/screen_base.gd"
## Inventory + equipment for the active character.

const Inv := preload("res://scripts/inventory/inventory.gd")

var _tab: String = "weapon"


func _ready() -> void:
	title_key = "menu_inventory"
	back_to = "menu"
	super._ready()
	Game.profile_changed.connect(_rebuild)


func _build() -> void:
	var cid: String = Game.current_char()
	var v := content_box()
	v.add_theme_constant_override("separation", 12)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	v.add_child(tabs)
	for t in ["weapon", "armor", "potion"]:
		var b: Button = UI.primary_button(Loc.t("tab_" + t), func(): _set_tab(t), 24, Vector2(0, 64)) if t == _tab else UI.button(Loc.t("tab_" + t), func(): _set_tab(t), 24, Vector2(0, 64))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs.add_child(b)
	var st: Dictionary = Game.get_stats(cid)
	v.add_child(UI.label("%s: %s  |  ATK %d  DEF %d  HP %d  MP %d" % [Loc.t("equipped"), Loc.t(DB.characters[cid]["name_key"]), st["atk"], st["def"], st["hp"], st["mp"]], 22, UI.C_BLUE))
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	sc.add_child(list)
	var any := false
	for id in DB.items.keys():
		var it: Dictionary = DB.items[id]
		if it["type"] != _tab or Inv.count(id) <= 0:
			continue
		any = true
		list.add_child(_row(cid, id, it))
	if not any:
		list.add_child(UI.label(Loc.t("empty"), 26, UI.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER))


func _set_tab(t: String) -> void:
	_tab = t
	_rebuild()


func _row(cid: String, id: String, it: Dictionary) -> Control:
	var pc := PanelContainer.new()
	var is_eq: bool = Inv.equipped(cid, str(it["type"])) == id
	pc.add_theme_stylebox_override("panel", UI.box(UI.C_PANEL, UI.rarity_color(int(it["rarity"])) if is_eq else UI.C_PANEL2, 16, 3 if is_eq else 1))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	pc.add_child(h)
	var sw := ColorRect.new()
	sw.color = DB.color(str(it["color"]))
	sw.custom_minimum_size = Vector2(14, 60)
	h.add_child(sw)
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(tv)
	var nm := Loc.t(str(it["name_key"]))
	if it["type"] == "potion":
		nm += "  ×%d" % Inv.count(id)
	tv.add_child(UI.label(nm, 26, UI.rarity_color(int(it["rarity"]))))
	tv.add_child(UI.label(_stat_text(it) + "  " + Loc.t(str(it["desc_key"])), 19, UI.C_MUTED))
	if it["type"] == "potion":
		pass
	elif is_eq:
		h.add_child(UI.label("✔ " + Loc.t("equipped"), 22, UI.C_GOOD))
	else:
		h.add_child(UI.primary_button(Loc.t("equip"), func(): Inv.equip(cid, id), 22, Vector2(150, 60)))
	return pc


static func _stat_text(it: Dictionary) -> String:
	var parts: Array = []
	for k in ["atk", "def", "hp", "mp", "heal_hp", "heal_mp"]:
		if int(it.get(k, 0)) != 0:
			parts.append("%s +%d" % [k.to_upper().replace("HEAL_", "+"), int(it[k])])
	return "  ".join(parts)


