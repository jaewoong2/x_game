extends RefCounted

const I18n = preload("res://game/i18n.gd")
const Palette = preload("res://game/palette.gd")

# 제작실 4호 '틀리면 NG 싹둑!'. 필름이 박자에 맞춰 흘러오고, NG 장면이 가위 밑에 닿는 순간 잘라 낸다.
# 짧은 NG는 위아래로 쓱 긋고, 지루한 장면은 잡고 있다가 휙 던져 통편집한다. 놓치면 NG가 그대로 방송된다.
const Cutin = preload("res://game/cutin.gd")
const Kitchen = preload("res://game/kitchen.gd")
const FONT = Palette.FONT
var sheet: Texture2D
const INK := Palette.INK
const NIGHT := Palette.NIGHT
const PAPER := Palette.LIGHT
const GOLD := Palette.GOLD
const RED := Palette.RED
const RULE := "TAKE_RULE"
const LEAKED := "TAKE_LEAKED"
const DONE := "TAKE_DONE"
const LAST := "TAKE_LAST"
# 출연자(타자, 펭귄, 토끼)마다 내는 NG. 숫자는 톡의 개수, long은 통편집할 장면이다.
# 번역에는 톡의 개수만큼 |로 나눠 적는다.
const TAKES := [
	{1:["TAKE_BATTER_1A"], 2:["TAKE_BATTER_2A","TAKE_BATTER_2B"], 3:["TAKE_BATTER_3A","TAKE_BATTER_3B"], 4:["TAKE_BATTER_4A"], "long":["TAKE_BATTER_LONG_A","TAKE_BATTER_LONG_B"]},
	{1:["TAKE_PENGUIN_1A"], 2:["TAKE_PENGUIN_2A","TAKE_PENGUIN_2B"], 3:["TAKE_PENGUIN_3A","TAKE_PENGUIN_3B"], 4:["TAKE_PENGUIN_4A"], "long":["TAKE_PENGUIN_LONG_A","TAKE_PENGUIN_LONG_B"]},
	{1:["TAKE_RABBIT_1A"], 2:["TAKE_RABBIT_2A","TAKE_RABBIT_2B"], 3:["TAKE_RABBIT_3A","TAKE_RABBIT_3B"], 4:["TAKE_RABBIT_4A"], "long":["TAKE_RABBIT_LONG_A","TAKE_RABBIT_LONG_B"]}]
# 가위 원화의 날 끝(벌림, 반쯤, 다묾)과 필름 원화. 손은 세 칸 모두 같은 자리다.
const TIPS := [Vector2(257,424), Vector2(767,424), Vector2(1281,424)]
const FILM := Rect2(74,622,364,292)     # 양 끝의 테두리를 뺀 한 칸. 옆으로 이어 붙인다.
const SNIPPED := Rect2(577,622,382,292)
const BALL := Rect2(1119,620,322,295)
const ZOOM := 0.5
const TALL := 80.0          # 화면에서 필름의 높이
const PACE := 104.0         # 한 박 동안 흐르는 거리
const MARK := 44.0          # 짧은 NG의 폭. 반 박 간격보다 좁다.
const SIDE := 158.0         # 가운데에서 필름이 보이는 끝까지

var owner_ref: WeakRef   # 서로를 붙잡아 게임을 닫아도 남는 일을 막는다.
var studio:
	get: return owner_ref.get_ref()
var on: Control

func _init(owner) -> void:
	owner_ref = weakref(owner)
	on = owner.on

# 이번 차례에 자를 장면들. 꾹은 누르기와 떼기를 한 장면으로 묶는다.
static func takes(group: int, notes: Array) -> Array:
	var book: Dictionary = TAKES[group % 3]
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

# ---------- 모니터: 이번 장면의 이름표 ----------
func monitor(play, t: int, mon: Rect2, still: bool, list: Array, end: float) -> void:
	var tall := maxf(42.0, mon.size.y * 0.26)
	var band := Rect2(mon.position.x + 6, mon.end.y - tall - 3, mon.size.x - 12, tall)
	if t < play.intro_ms or end >= Kitchen.TADA:
		on.draw_rect(band, Color(NIGHT, 0.85))
		word(band, tr(RULE if end < 0 else DONE), 24, PAPER if end < 0 else GOLD, INK)
		return
	if list.is_empty():
		return
	on.draw_rect(band, Color(NIGHT, 0.85))
	var sum := 0.0
	for c in list:
		sum += 1.6 + Cutin.span(c.text)
	var room := minf(band.size.x, sum * 34.0)   # 짧은 장면은 가운데에 모은다.
	var x := band.get_center().x - room / 2
	for c in list:
		var cell := Rect2(x, band.position.y, room * (1.6 + Cutin.span(c.text)) / sum, tall)
		x = cell.end.x
		take(play, t, cell.grow_individual(-3, -5, -3, -5), c, still)

func take(play, t: int, card: Rect2, c: Dictionary, still: bool) -> void:
	var n: Dictionary = c.note
	if studio.lost(play, n, t):
		studio.box(card, RED, 7, 2, PAPER)
		word(card, c.text, 24, PAPER, INK)
		return
	if n.hit < 0 or n.hit > t:
		# 잘라야 할 박자가 다가오면 붉어진다.
		var near := clampf(1.0 - (n.at - t) / play.step_ms, 0.0, 1.0)
		studio.box(card.grow(0.0 if still else 2.0 * near), Color("59607f").lerp(Color("a8483f"), near), 7, 2, INK)
		word(card, c.text, 24, Color(PAPER, 0.75).lerp(GOLD, near), INK)
		return
	if c.has("up"):
		var up: Dictionary = c.up
		if up.hit >= 0 and up.hit <= t:
			word(card, tr("TAKE_CUT_ALL"), 27, GOLD, INK, 1.0 if still else 1.0 + 0.35 * (1.0 - smoothstep(0.0, 110.0, t - up.hit)))
			return
		var leak: bool = studio.lost(play, up, t)
		var fill := clampf(float(studio.held_until(play, up, t) - n.hit) / maxf(1.0, up.at - n.hit), 0.0, 1.0)
		var y := card.get_center().y
		var at := card.position.x + card.size.x * fill
		on.draw_dashed_line(Vector2(card.position.x, y), Vector2(at, y), Color(PAPER, 0.5), 3.0, 7.0)
		var rest := Rect2(at, card.position.y, card.end.x - at, card.size.y)
		if rest.size.x > 8.0:
			studio.box(rest, RED if leak or up.at - t > play.step_ms else GOLD, 7, 2, PAPER if leak else INK)
			if rest.size.x > 60.0:
				word(rest, c.text if fill < 0.15 else tr("TAKE_CUTTING"), 20, PAPER, INK)
		return
	# 두 쪽으로 갈라진 이름표. 살짝 어긋나면 한쪽으로 치우쳐 잘린다.
	var split := 0.5 if n.get("exact", true) else (0.68 if n.hit > n.at else 0.32)
	var gap := 3.0 if still else 3.0 + 4.0 * (1.0 - smoothstep(0.0, 140.0, t - n.hit))
	var cut := card.position.x + card.size.x * split
	studio.box(Rect2(card.position.x - gap / 2, card.position.y + 2, cut - card.position.x - 2, card.size.y - 2), Color("434a68"), 5, 2, INK)
	studio.box(Rect2(cut + gap / 2 + 1, card.position.y - 2, card.end.x - cut - 2, card.size.y - 2), Color("434a68"), 5, 2, INK)
	word(card, tr("TAKE_SNIP"), 25, GOLD, INK, 1.0 if still else 1.0 + 0.35 * (1.0 - smoothstep(0.0, 90.0, t - n.hit)))

# ---------- 콘솔: 흘러오는 필름과 가위 ----------
func desk(play, t: int, p: Dictionary, center: Vector2, line: float, still: bool) -> void:
	var mid := center + Vector2(0, 42)
	var pace: float = PACE / play.beat_ms
	# 동작 줄이기에서는 흐르는 대신 반 박마다 한 칸씩 넘어간다. 장면이 가위 밑에 오는 시각은 같다.
	var now: float = t
	if still:
		now = play.intro_ms + floorf((t - play.intro_ms) / play.step_ms) * play.step_ms
	var left := mid.x - SIDE
	var right := mid.x + SIDE
	var marks := []
	var holes := []   # 이미 잘려 나간 자리
	var ahead := t + roundi(SIDE / pace) + 200
	for i in range(play.window_start(t), play.notes.size()):
		var n: Dictionary = play.notes[i]
		if n.at > ahead:
			break
		if n.kind == "up":
			continue
		var x: float = mid.x + (n.at - now) * pace
		var mark := {"note":n, "from":x - MARK / 2, "to":x + MARK / 2}
		if n.kind == "down":
			mark.up = play.notes[i + 1]
			mark.from = x
			mark.to = mid.x + (mark.up.at - now) * pace
		marks.append(mark)
		if n.hit < 0 or n.hit > t:
			continue
		var gone: float = mark.to
		if mark.has("up") and not (mark.up.hit >= 0 and mark.up.hit <= t):
			gone = clampf(mid.x + (studio.held_until(play, mark.up, t) - now) * pace, mark.from, mark.to)
		holes.append([mark.from, gone])
		mark.from = gone
	var from := left
	for hole in holes:
		strip(from, minf(hole[0], right), left, mid, now * pace)
		from = maxf(from, hole[1])
	strip(from, right, left, mid, now * pace)
	for mark in marks:
		label(play, t, mark, left + 9, right - 9, mid, still)
	# 필름이 드나드는 양쪽 롤러
	for x in [left, right]:
		studio.box(Rect2(x - 8, mid.y - TALL / 2 - 7, 16, TALL + 14), NIGHT, 7, 3)
	if not still:
		for mark in marks:
			scrap(t, mark, mid)
	scissors(t, p, mid, line, still)
	for mark in marks:
		slash(t, mark, mid, still)

# 필름 한 토막. 잘린 끝에는 선을 그어 끊긴 자리가 보이게 한다.
func strip(from: float, to: float, left: float, mid: Vector2, flow: float) -> void:
	if to - from < 2.0:
		return
	var top := mid.y - TALL / 2
	var k := FILM.size.x / PACE
	var x := from
	while x < to - 0.01:
		var inside := fposmod(x - mid.x + flow, PACE)
		var wide := minf(PACE - inside, to - x)
		if wide < 0.05:
			wide = minf(0.05, to - x)
		on.draw_texture_rect_region(sheet, Rect2(x, top, wide, TALL), Rect2(FILM.position.x + inside * k, FILM.position.y, wide * k, FILM.size.y))
		x += wide
	if from > left:
		on.draw_line(Vector2(from, top + 2), Vector2(from, top + TALL - 2), INK, 3.0)
	if to < mid.x + SIDE:
		on.draw_line(Vector2(to, top + 2), Vector2(to, top + TALL - 2), INK, 3.0)

# 필름에 붙은 붉은 NG 표시. 놓친 장면은 그대로 흘러간다.
func label(play, t: int, mark: Dictionary, left: float, right: float, mid: Vector2, still: bool) -> void:
	var n: Dictionary = mark.note
	var hit: bool = n.hit >= 0 and n.hit <= t
	if hit and not mark.has("up"):
		return
	var from := maxf(mark.from, left)
	var to := minf(mark.to, right)
	if to - from < 6.0:
		return
	var lost: bool = studio.lost(play, n, t) or mark.has("up") and studio.lost(play, mark.up, t)
	var near := clampf(1.0 - (n.at - t) / play.step_ms, 0.0, 1.0) if not hit and not lost else 0.0
	var soon: bool = hit and not lost and mark.up.at - t <= play.step_ms
	var rect := Rect2(from, mid.y - 24, to - from, 48).grow(0.0 if still else 2.5 * near)
	studio.box(rect, Color("7b6a72") if lost else GOLD if soon else RED, 6, 2, GOLD if near > 0.0 else INK)
	var text := tr("TAKE_LOST") if lost else tr("TAKE_LONG") if mark.has("up") else "NG"
	if rect.size.x > 30.0:
		word(rect, text, 22, INK if soon else PAPER, PAPER if soon else INK)

# 잘린 장면은 책상 아래로 떨어지고, 통편집한 필름은 뭉쳐서 떨어진다.
func scrap(t: int, mark: Dictionary, mid: Vector2) -> void:
	var last: Dictionary = mark.up if mark.has("up") else mark.note
	if last.hit < 0 or last.hit > t:
		return
	var u: float = (t - last.hit) / 520.0
	if u >= 1.0:
		return
	var art := BALL if mark.has("up") else SNIPPED
	var wide := 74.0 if mark.has("up") else 62.0
	var dim := Vector2(wide, wide * art.size.y / art.size.x)
	var way: float = -1.0 if last.order % 2 else 1.0
	var far := 210.0 if mark.has("up") else 70.0   # 통편집한 뭉치는 멀리 던진다.
	on.draw_set_transform(mid + Vector2(way * far * u, -46.0 * u + 250.0 * u * u), way * 1.9 * u)
	on.draw_texture_rect_region(sheet, Rect2(-dim / 2, dim), art, Color(1, 1, 1, 1.0 - smoothstep(0.75, 1.0, u)))
	if not mark.has("up"):
		on.draw_string(FONT, Vector2(-30, 7), "NG", HORIZONTAL_ALIGNMENT_CENTER, 60, 19, Color(RED, 1.0 - smoothstep(0.75, 1.0, u)))
	on.draw_set_transform(Vector2.ZERO)

# 손가락이 지나간 흰 자국. 위아래로 번갈아 긋는다.
func slash(t: int, mark: Dictionary, mid: Vector2, still: bool) -> void:
	var n: Dictionary = mark.note
	if mark.has("up") or n.hit < 0 or n.hit > t or t - n.hit > 170:
		return
	var u: float = (t - n.hit) / 170.0
	var way := -1.0 if n.side else 1.0
	var from := mid + Vector2(14.0, -way * 74.0)
	var to := mid + Vector2(-14.0, way * 74.0)
	var tail := from if still else from.lerp(to, u)
	var fade := 1.0 - u * u
	for stroke in [[13.0, INK], [7.0, PAPER]]:
		if tail.distance_to(to) > 2.0:
			on.draw_line(tail, to, Color(stroke[1], fade), stroke[0], true)

func scissors(t: int, p: Dictionary, mid: Vector2, line: float, still: bool) -> void:
	var press: float = studio.press_of(p)
	var k := 2 if press > 0.62 else (1 if press > 0.2 else 0)
	if p.stretch >= 0.0 and not still:
		k = 2 if fposmod(t, 150.0) < 75.0 else 1   # 통편집하는 동안 싹둑싹둑 움직인다.
	# 날이 필름을 물 때 가장 낮고, 쉬는 동안 위에서 벌린 채 기다린다.
	var reach: float = 0.0 if press > 0.2 else 14.0 + 34.0 * p.lift - 14.0 * p.contact
	var tip := Vector2(mid.x, maxf(mid.y + 36.0 - reach + clampf(studio.slide.y * 0.5, -14.0, 14.0), line + 190.0))
	studio.stamp(TIPS[k], tip, ZOOM, 5.0 * p.lift * (1.0 - press), 1.0, sheet)
	on.draw_set_transform(Vector2.ZERO)

func word(cell: Rect2, text: String, px: int, color: Color, edge: Color, pop := 1.0) -> void:
	px = Cutin.fit(text, cell.size.x - 6, px)
	on.draw_set_transform(cell.get_center(), 0, Vector2.ONE * pop)
	var from := Vector2(-cell.size.x / 2, px * 0.36)
	on.draw_string_outline(FONT, from, text, HORIZONTAL_ALIGNMENT_CENTER, cell.size.x, px, 6, edge)
	on.draw_string(FONT, from, text, HORIZONTAL_ALIGNMENT_CENTER, cell.size.x, px, color)
	on.draw_set_transform(Vector2.ZERO)
