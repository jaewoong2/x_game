extends RefCounted

const I18n = preload("res://game/i18n.gd")
const Palette = preload("res://game/palette.gd")

# 제작실 1호 '음향실 삐— 처리!'. 출연자가 비밀을 털어놓으면 그 말이 나오는 박자에 삐로 가린다.
# 짧은 말은 톡, 긴 말은 꾹. 놓치면 비밀이 그대로 방송된다.
const Cutin = preload("res://game/cutin.gd")
const Kitchen = preload("res://game/kitchen.gd")
const FONT = Palette.FONT
const INK := Palette.INK
const NIGHT := Palette.NIGHT
const PAPER := Palette.LIGHT
const GOLD := Palette.GOLD
const RED := Palette.RED
const RULE := "SECRET_RULE"
const LEAKED := "SECRET_LEAKED"
# 출연자(타자, 펭귄, 토끼)마다 꺼내는 말과 비밀. 숫자는 톡의 개수, long은 꾹 눌러 가릴 말이다.
const PRAISE := "SECRET_PRAISE"   # 방송 끝에 가렸던 말. 알고 보니 칭찬이다.
const OPENING := ["SECRET_OPEN_BATTER","SECRET_OPEN_PENGUIN","SECRET_OPEN_RABBIT"]
# 번역에는 톡의 개수만큼 |로 나눠 적는다.
const SECRETS := [
	{1:["SECRET_BATTER_1A"], 2:["SECRET_BATTER_2A","SECRET_BATTER_2B","SECRET_BATTER_2C"], 3:["SECRET_BATTER_3A","SECRET_BATTER_3B"], 4:["SECRET_BATTER_4A"], "long":["SECRET_BATTER_LONG_A","SECRET_BATTER_LONG_B"]},
	{1:["SECRET_PENGUIN_1A"], 2:["SECRET_PENGUIN_2A","SECRET_PENGUIN_2B","SECRET_PENGUIN_2C"], 3:["SECRET_PENGUIN_3A","SECRET_PENGUIN_3B"], 4:["SECRET_PENGUIN_4A"], "long":["SECRET_PENGUIN_LONG_A","SECRET_PENGUIN_LONG_B"]},
	{1:["SECRET_RABBIT_1A"], 2:["SECRET_RABBIT_2A","SECRET_RABBIT_2B","SECRET_RABBIT_2C"], 3:["SECRET_RABBIT_3A","SECRET_RABBIT_3B"], 4:["SECRET_RABBIT_4A"], "long":["SECRET_RABBIT_LONG_A","SECRET_RABBIT_LONG_B"]}]

var owner_ref: WeakRef
var studio:
	get: return owner_ref.get_ref()
var on: Control

func _init(owner) -> void:
	owner_ref = weakref(owner)
	on = owner.on

# 이번 차례에 가릴 말들. 꾹은 누르기와 떼기를 한 칸으로 묶는다.
static func cells(group: int, notes: Array) -> Array:
	var book: Dictionary = SECRETS[group % 3]
	var turn := floori(group / 3.0)
	var taps := notes.filter(func(n): return n.kind == "tap").size()
	var words := I18n.chunks(book[taps][turn % book[taps].size()], taps) if taps else PackedStringArray()
	var out := []
	var k := 0
	for i in notes.size():
		var n: Dictionary = notes[i]
		if n.kind == "tap":
			out.append({"note":n, "text":words[k]})
			k += 1
		elif n.kind == "down":
			out.append({"note":n, "up":notes[i + 1], "text":I18n.t(book.long[turn % 2])})
	return out

func monitor(play, t: int, mon: Rect2, still: bool, list: Array) -> void:
	var tall := maxf(42.0, mon.size.y * 0.26)
	var band := Rect2(mon.position.x + 6, mon.end.y - tall - 3, mon.size.x - 12, tall)
	if t < play.intro_ms:
		on.draw_rect(band, Color(NIGHT, 0.85))
		word(band, tr(RULE), 24, PAPER, INK)
		return
	if list.is_empty():
		return
	on.draw_rect(band, Color(NIGHT, 0.85))
	var sum := 0.0
	for c in list:
		sum += 1.4 + Cutin.span(c.text)
	var x := band.position.x
	for c in list:
		var cell := Rect2(x, band.position.y, band.size.x * (1.4 + Cutin.span(c.text)) / sum, tall)
		x = cell.end.x
		secret(play, t, cell, c, still)

# 끝나는 세 음에 하나씩 가리고, 마지막 음에 삐가 모두 떨어져 나가 칭찬이 드러난다.
func confess(mon: Rect2, end: float, still: bool) -> void:
	var tall := maxf(42.0, mon.size.y * 0.26)
	var band := Rect2(mon.position.x + 6, mon.end.y - tall - 3, mon.size.x - 12, tall)
	on.draw_rect(band, Color(NIGHT, 0.85))
	var tada := end - Kitchen.TADA
	var x := band.position.x
	for i in 3:
		var cell := Rect2(x, band.position.y, band.size.x * [0.38, 0.29, 0.33][i], tall)
		x = cell.end.x
		var since: float = end - Kitchen.KNOCKS[i]
		if tada >= 0:
			var pop := 1.0 if still else 1.0 + 0.4 * exp(-tada * 5.0) * cos(tada * 11.0) + 0.1 * absf(sin(PI * tada))
			word(cell, I18n.chunks(PRAISE, 3)[i], 29, GOLD, INK, pop)
		elif since < 0:
			word(cell, "???", 25, Color(PAPER, 0.5), INK)
		else:
			cover(cell.grow_individual(-4, -5, -4, -5).grow(5.0 * (1.0 - smoothstep(0.0, 0.18, since))), tr("SECRET_BLEEP"), RED, PAPER)

# 떨어져 나가는 삐 딱지. 모니터 테두리보다 앞에 그린다.
func peel(mon: Rect2, end: float) -> void:
	var u := (end - Kitchen.TADA) / 0.9
	if u < 0 or u >= 1:
		return
	for i in 3:
		var from := Vector2(mon.position.x + mon.size.x * [0.2, 0.53, 0.83][i], mon.end.y - 28)
		on.draw_set_transform(from + Vector2((i - 1) * 150.0 * u, -260.0 * u + 620.0 * u * u), (i - 1.4) * 3.0 * u)
		cover(Rect2(-44, -17, 88, 34), tr("SECRET_BLEEP"), RED, PAPER)
	on.draw_set_transform(Vector2.ZERO)

func secret(play, t: int, cell: Rect2, c: Dictionary, still: bool) -> void:
	var n: Dictionary = c.note
	var px := Cutin.fit(c.text, cell.size.x - 12, 25)
	if studio.lost(play, n, t):
		# 가리지 못한 말은 빨갛게 커진다.
		word(cell, c.text, mini(px + 3, Cutin.fit(c.text, cell.size.x - 4, 28)), RED, PAPER, 1.0 if still else 1.08)
		return
	# 아직 안 나온 말은 흐리고, 나올 박자가 다가오면 밝아지며 들썩인다.
	var near := clampf(1.0 - (n.at - t) / play.step_ms, 0.0, 1.0) if n.hit < 0 or n.hit > t else 1.0
	var said: bool = n.hit >= 0 and n.hit <= t
	var off: int = n.hit - n.at if said else 0
	# 제때 다 가린 짧은 말은 그리지 않아 옆으로 새지 않는다.
	if not said or c.has("up") or not n.get("exact", true):
		word(cell, c.text, px, Color(PAPER, 0.5).lerp(GOLD, near), INK, 1.0 if still or said else 1.0 + 0.12 * near)
	if not said:
		return
	var bar := cell.grow_individual(-4, -5, -4, -5)
	if c.has("up"):
		var up: Dictionary = c.up
		var full: float = maxf(1.0, up.at - n.hit)
		var leak: bool = studio.lost(play, up, t)
		var until: float = studio.held_until(play, up, t)
		var fill := 1.0 if up.hit >= 0 and up.hit <= t else clampf((until - n.hit) / full, 0.0, 1.0)
		var soon: bool = up.hit < 0 and not leak and up.at - t <= play.step_ms
		bar.size.x = maxf(20.0, bar.size.x * fill)
		cover(bar, "", GOLD if soon else RED, INK)
		long_beep(bar, INK if soon else PAPER)
		return
	# 살짝 어긋나면 그만큼 밀려 붙어 글자 끝이 보인다.
	if not n.get("exact", true):
		bar = bar.grow_individual(-bar.size.x * 0.42 if off > 0 else 0.0, 0, 0.0 if off > 0 else -bar.size.x * 0.42, 0)
	var pop := 0.0 if still else 5.0 * (1.0 - smoothstep(0.0, 90.0, t - n.hit))
	cover(bar.grow(pop), tr("SECRET_BLEEP"), RED, PAPER)

# '삐' 뒤로 이어지는 한 줄
func long_beep(bar: Rect2, ink: Color) -> void:
	var y := bar.get_center().y
	if bar.size.x < 34.0:
		return
	var text := tr("SECRET_BLEEP_LONG")
	var px := Cutin.fit(text, bar.size.x - 12, 24)
	on.draw_string(FONT, Vector2(bar.position.x + 8, y + px * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)
	var from := 16.0 + Cutin.span(text) * px * 0.83
	if bar.size.x > from + 22.0:
		on.draw_line(Vector2(bar.position.x + from, y), Vector2(bar.end.x - 10, y), ink, 4.0, true)

func cover(bar: Rect2, text: String, color: Color, ink: Color) -> void:
	studio.box(bar, color, 8, 2, INK)
	var px := Cutin.fit(text, bar.size.x - 6, 24)
	on.draw_string(FONT, Vector2(bar.position.x, bar.get_center().y + px * 0.36), text, HORIZONTAL_ALIGNMENT_CENTER, bar.size.x, px, ink)

func word(cell: Rect2, text: String, px: int, color: Color, edge: Color, pop := 1.0) -> void:
	on.draw_set_transform(cell.get_center(), 0, Vector2.ONE * pop)
	var from := Vector2(-cell.size.x / 2, px * 0.36)
	on.draw_string_outline(FONT, from, text, HORIZONTAL_ALIGNMENT_CENTER, cell.size.x, px, 7, edge)
	on.draw_string(FONT, from, text, HORIZONTAL_ALIGNMENT_CENTER, cell.size.x, px, color)
	on.draw_set_transform(Vector2.ZERO)
