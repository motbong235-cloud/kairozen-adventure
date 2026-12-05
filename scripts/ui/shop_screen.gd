extends "res://scripts/ui/screen_base.gd"
## Offline shop: buy weapons, armor and potions with coins / diamonds. No real-money purchases.

const Inv := preload("res://scripts/inventory/inventory.gd")

var _tab: String = "potion"
var _msg: Label


func _ready() -> void:
	title_key = "menu_shop"
	back_to = "menu"
	super._ready()
	Game.profile_changed.connect(_rebuild)


func _build() -> void:
	var v := content_box()
	v.add_theme_constant_override("separation", 12)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	v.add_child(tabs)
	for t in ["potion", "weapon", "armor"]:
		var b: Button = UI.primary_button(Loc.t("tab_" + t), func(): _set_tab(t), 24, Vector2(0, 64)) if t == _tab else UI.button(Loc.t("tab_" + t), func(): _set_tab(t), 24, Vector2(0, 64))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs.add_child(b)
	_msg = UI.label("", 22, UI.C_GOOD, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(_msg)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	sc.add_child(list)
	for id in DB.items.keys():
		var it: Dictionary = DB.items[id]
		if it["type"] == _tab and int(it["price"]) > 0:
			list.add_child(_row(id, it))


func _set_tab(t: String) -> void:
	_tab = t
	_rebuild()


func _row(id: String, it: Dictionary) -> Control:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", UI.box(UI.C_PANEL, UI.rarity_color(int(it["rarity"])), 16, 2))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	pc.add_child(h)
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(tv)
	var owned: int = Inv.count(id)
	tv.add_child(UI.label("%s%s" % [Loc.t(str(it["name_key"])), "   (×%d)" % owned if owned > 0 else ""], 26, UI.rarity_color(int(it["rarity"]))))
	tv.add_child(UI.label(Loc.t(str(it["desc_key"])), 19, UI.C_MUTED))
	var sym: String = "🪙" if it["currency"] == "coins" else "💎"
	var sold_out: bool = it["type"] != "potion" and owned > 0
	var b := UI.primary_button(Loc.t("owned") if sold_out else "%s %d" % [sym, int(it["price"])], func(): _buy(id), 24, Vector2(190, 66))
	b.disabled = sold_out or int(Game.profile[str(it["currency"])]) < int(it["price"])
	h.add_child(b)
	return pc


func _buy(id: String) -> void:
	if Inv.buy(id):
		Game.vibrate(30)
