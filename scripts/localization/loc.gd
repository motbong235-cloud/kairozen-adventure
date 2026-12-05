extends Node
## Khmer + English localization. Strings live in res://data/localization/{en,km}.json.

signal language_changed

var lang: String = "km"
var _tables: Dictionary = {"en": {}, "km": {}}

const KHMER_FONT := "res://assets/fonts/NotoSansKhmer-Regular.ttf"


func _ready() -> void:
	for l in ["en", "km"]:
		var p := "res://data/localization/%s.json" % l
		if FileAccess.file_exists(p):
			var parsed: Variant = JSON.parse_string(FileAccess.open(p, FileAccess.READ).get_as_text())
			if typeof(parsed) == TYPE_DICTIONARY:
				_tables[l] = parsed
	_setup_font_fallbacks()


## Khmer glyphs: use a bundled font if present, otherwise ask the OS (Android ships Noto Sans Khmer).
func _setup_font_fallbacks() -> void:
	var fallbacks: Array[Font] = []
	if ResourceLoader.exists(KHMER_FONT):
		var f: Font = load(KHMER_FONT)
		if f != null:
			fallbacks.append(f)
	var sys := SystemFont.new()
	sys.font_names = PackedStringArray(["Noto Sans Khmer", "Noto Serif Khmer", "Khmer OS", "Khmer UI", "Leelawadee UI", "Hanuman", "sans-serif"])
	fallbacks.append(sys)
	var base: Font = ThemeDB.fallback_font
	if base != null:
		base.fallbacks = fallbacks


func set_language(l: String) -> void:
	if l != "km" and l != "en":
		l = "en"
	lang = l
	TranslationServer.set_locale(l)
	language_changed.emit()


func t(key: String, args: Array = []) -> String:
	var s: String = ""
	if _tables[lang].has(key):
		s = _tables[lang][key]
	elif _tables["en"].has(key):
		s = _tables["en"][key]
	else:
		return key
	if args.size() > 0:
		return s % args
	return s
