extends Node

# TranslationServer의 얇은 래퍼. 언어 목록, 별칭, 글꼴 순서는 locale/locales.json에만 적는다.
# 검사(--script)에서는 Autoload 이름을 쓸 수 없어 상태를 정적 변수에 두고, 게임 코드는 이 파일을 preload해서 부른다.
signal locale_changed(code: String)

static var FONT: FontVariation = preload("res://art/fonts/ui_font.tres")
const TABLE := "res://locale/locales.json"
static var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
static var device := TranslationServer.get_locale()   # 켰을 때의 기기 언어. --language로 정한 값도 여기에 담긴다.
static var chosen := ""   # 설정에서 고른 언어. 비어 있으면 기기를 따른다.
static var current := ""
static var node: Node
static var pseudo_mode := false:   # 글이 길어졌을 때의 배치를 보는 의사 번역
	set(value):
		pseudo_mode = value
		TranslationServer.pseudolocalization_enabled = value

func _enter_tree() -> void:
	node = self
	if current=="":
		set_locale(chosen)

static func locales() -> Array:
	return table.locales

static func codes() -> Array:
	return table.locales.map(func(item): return item.code)

# zh-Hant-TW처럼 긴 표기는 뒤에서부터 줄여 가며 코드와 별칭에서 찾는다.
static func resolve_locale(raw: String) -> String:
	var parts := raw.replace("-","_").get_slice("@",0).get_slice(".",0).split("_",false)
	while not parts.is_empty():
		var tag := "_".join(parts).to_lower()
		for item in table.locales:
			if item.code.to_lower()==tag or item.aliases.any(func(name): return name.to_lower()==tag):
				return item.code
		parts.remove_at(parts.size()-1)
	return table.default

# 빈 문자열은 기기 자동이다. 목록에 없는 코드도 기기를 따른다.
static func set_locale(code: String) -> void:
	chosen = code if code in codes() else ""
	var next := resolve_locale(chosen if chosen else device)
	if next==current and TranslationServer.get_locale()==next:
		return
	current = next
	TranslationServer.set_locale(next)
	dress(next)
	if node:
		node.locale_changed.emit(next)

# 모든 화면이 함께 쓰는 글꼴을 제자리에서 바꾼다. 같은 한자도 앞에 둔 글꼴의 나라 자형으로 나온다.
static func dress(code: String) -> void:
	var order: Array = table.locales[codes().find(code)].font.duplicate()
	for name in table.fonts:   # 언어 이름은 어느 언어에서든 제 글자로 보여야 하므로 나머지도 뒤에 붙인다.
		if name not in order:
			order.append(name)
	var fonts: Array[Font] = []
	for name in order:
		fonts.append(load(table.fonts[name]))
	FONT.base_font = fonts.pop_front()
	FONT.fallbacks = fonts

# 정적 함수에서 쓰는 tr(). 문맥에 번역이 없으면 기본 번역을 쓴다.
static func t(key: StringName, context := &"") -> String:
	var found := TranslationServer.translate(key,context)
	return String(TranslationServer.translate(key) if context and found==key else found)

# 정적 함수에서 쓰는 tr_n().
static func tn(key: StringName, count: int) -> String:
	return String(TranslationServer.translate_plural(key,key,count))

# 박자마다 한 조각씩 쓰는 글. 번역에는 "시|청|률|쑥!"처럼 적고, 조각 수는 언제나 동작 수와 같게 돌려준다.
static func chunks(key: StringName, expected: int) -> PackedStringArray:
	var parts := t(key).split("|")
	if parts.size()!=expected:
		push_error("%s: expected %d chunks, found %d."%[key,expected,parts.size()])
		parts.resize(expected)
	return parts
