extends RefCounted

const I18n = preload("res://game/i18n.gd")
const Palette = preload("res://game/palette.gd")

# 제작실 2호 '자막 도각도각!'. 키보드로 자막을 친다. 박자마다 글자가 적힌 키캡을 하나씩 누른다.
# 긴 키를 꾹 누르면 진짜 키보드처럼 같은 글자가 계속 쳐진다. 놓치면 오타가 그대로 방송된다.
const Cutin = preload("res://game/cutin.gd")
const FONT = Palette.FONT
var sheet: Texture2D
const INK := Palette.INK
const NIGHT := Palette.NIGHT
const PAPER := Palette.LIGHT
const GOLD := Palette.GOLD
const RED := Palette.RED
const RULE := "CAPTION_RULE"
const LEAKED := "CAPTION_LEAKED"
# 톡의 개수에 맞춘 자막. 키캡 하나에 한 조각씩 적힌다. 번역에는 "시|청|률|쑥!"처럼 그 개수만큼 나눠 적는다.
const WORDS := {
	1:["CAPTION_1A","CAPTION_1B"],
	2:["CAPTION_2A","CAPTION_2B","CAPTION_2C","CAPTION_2D"],
	3:["CAPTION_3A","CAPTION_3B","CAPTION_3C","CAPTION_3D"],
	4:["CAPTION_4A","CAPTION_4B"],
	5:["CAPTION_5A"]}
const LAST := "CAPTION_LAST"       # 방송이 끝나는 네 음에 치는 자막
const REPEAT := "CAPTION_REPEAT"   # 꾹 누르면 이어서 쳐지는 글자 셋
const TYPOS := "CAPTION_TYPOS"     # 놓쳤을 때 찍히는 오타 넷
# 키캡 원화. 키마다 받침 밑면의 가운데(foot)와 윗면의 가운데(face)를 적는다.
const UP := {"cell":Rect2(0,0,512,512), "foot":Vector2(256,440), "face":Vector2(256,212)}
const DOWN := {"cell":Rect2(512,0,512,512), "foot":Vector2(768,440), "face":Vector2(768,272)}
const LIT := {"cell":Rect2(1024,0,512,512), "foot":Vector2(1280,440), "face":Vector2(1280,272)}   # 딱 맞게 눌린 키
const LONG_UP := {"cell":Rect2(0,512,768,512), "foot":Vector2(384,950), "face":Vector2(384,712)}
const LONG_DOWN := {"cell":Rect2(768,512,768,512), "foot":Vector2(1152,950), "face":Vector2(1152,772)}
const WIDE := 400.0        # 키 하나가 차지하는 원화 폭
const LONG_WIDE := 700.0
const HAND := 0.27

var owner_ref: WeakRef   # 서로를 붙잡아 게임을 닫아도 남는 일을 막는다.
var studio:
	get: return owner_ref.get_ref()
var on: Control
const MINT := Palette.MINT
const TALL := 345.0        # 키 전체의 높이. 눌리면 LOW가 된다.
const LOW := 270.0
const AUTO := 90           # 시범과 자동 보기에서 키를 누르고 있는 시간(ms)
const FLY := 110.0         # 글자가 키에서 자막까지 날아가는 시간(ms)

var finger := -99          # 마지막에 누른 손가락과, 닿고 떨어진 때
var touched := 0
var lifted := 0
var cells := {}            # 자막 속 글자의 자리(동작 시각별). 키에서 튀어나온 글자가 여기로 날아간다.

func _init(owner) -> void:
	owner_ref = weakref(owner)
	on = owner.on

func touch(ms: int, id: int, up: bool) -> bool:
	if not up:
		finger = id
		touched = ms
		return false
	if id != finger:
		return false
	finger = -99
	lifted = ms
	return true

# 키가 올라오기 시작한 때. 아직 누르고 있으면 t보다 뒤다.
func up_at(play, n: Dictionary, t: int) -> int:
	if n.demo or play.watch:
		return n.hit + AUTO
	if touched != n.hit:   # 이미 다른 키를 눌렀다.
		return n.hit + AUTO
	return t + 1 if finger != -99 else maxi(lifted, n.hit + 55)

# 눌린 깊이. 0은 올라온 키, 1은 바닥. 바닥에 닿을 때와 올라올 때 살짝 튕긴다.
static func depth(since: int, freed: int, still: bool) -> float:
	if since < 0:
		return 0.0
	if freed < 0:
		return 1.0 if still else 0.6 + 0.4 * smoothstep(0.0, 24.0, since) - 0.10 * sin(PI * clampf((since - 24) / 44.0, 0.0, 1.0))
	if still:
		return 0.0
	return exp(-freed / 42.0) * cos(freed * TAU / 150.0) if freed < 260 else 0.0

# 이번 차례의 키들. 꾹은 누르기와 떼기를 긴 키 하나로 묶는다.
static func keys(group: int, notes: Array) -> Array:
	var taps := notes.filter(func(n): return n.kind == "tap").size()
	var words := I18n.chunks(WORDS[taps][floori(group * 0.5) % WORDS[taps].size()], taps) if taps else PackedStringArray()
	var out := []
	var k := 0
	for i in notes.size():
		var n: Dictionary = notes[i]
		if n.kind == "tap":
			out.append({"note":n, "text":words[k]})
			k += 1
		elif n.kind == "down":
			out.append({"note":n, "up":notes[i + 1], "text":I18n.chunks(REPEAT, 3)[group % 3]})
	return out

func monitor(play, t: int, mon: Rect2, still: bool, list: Array) -> void:
	var tall := maxf(42.0, mon.size.y * 0.26)
	var band := Rect2(mon.position.x + 6, mon.end.y - tall - 3, mon.size.x - 12, tall)
	if t < play.intro_ms:
		on.draw_rect(band, Color(NIGHT, 0.85))
		print_word(band, tr(RULE), PAPER, INK, 0.0, 1.0, 24)
		return
	if list.is_empty():
		return
	on.draw_rect(band, Color(NIGHT, 0.85))
	var sum := 0.0
	for c in list:
		sum += weight(c)
	var room := minf(band.size.x, sum * 46.0)   # 짧은 자막은 가운데에 모은다.
	var x := band.get_center().x - room / 2
	var caret := x + 4.0
	for c in list:
		var cell := Rect2(x, band.position.y, room * weight(c) / sum, tall)
		x = cell.end.x
		var n: Dictionary = c.note
		if studio.lost(play, n, t):
			print_word(cell, I18n.chunks(TYPOS, 4)[(n.order + play.group_of(t)) % 4], RED, PAPER, -6.0, 1.0)
			caret = x
		elif n.hit >= 0 and n.hit <= t:
			if c.has("up"):
				caret = repeat(play, t, cell, c)
				continue
			var off: int = n.hit - n.at
			cells[n.at] = cell.get_center()
			caret = x
			if not still and t - n.hit < FLY:   # 아직 날아오는 중
				continue
			var pop := 1.0 if still else 1.0 + 0.35 * (1.0 - smoothstep(FLY, FLY + 80.0, t - n.hit))
			# 살짝 어긋나면 그만큼 삐뚤게 쳐진다.
			var tilt := 0.0 if n.get("exact", true) else (7.0 if off > 0 else -7.0)
			print_word(cell, c.text, GOLD if tilt == 0.0 else PAPER, INK, tilt, pop)
			caret = x
		else:
			# 아직 안 친 글자는 흐리게 보여 준다.
			print_word(cell, c.text.repeat(6) if c.has("up") else c.text, Color(PAPER, 0.32), Color(INK, 0.3), 0.0, 1.0)
	# 다음 글자가 쳐질 자리의 커서
	if still or fposmod(float(t), play.beat_ms) < play.beat_ms * 0.6:
		on.draw_line(Vector2(caret, band.position.y + 8), Vector2(caret, band.end.y - 8), PAPER, 3.0, true)

static func weight(c: Dictionary) -> float:
	return 4.6 if c.has("up") else 0.5 + maxf(1.0, Cutin.span(c.text) * 0.8)

# 꾹 누르는 동안 같은 글자가 늘어난다. 커서 자리를 돌려준다.
func repeat(play, t: int, cell: Rect2, c: Dictionary) -> float:
	var up: Dictionary = c.up
	var gone: bool = studio.lost(play, up, t)
	var done: bool = up.hit >= 0 and up.hit <= t
	var fill := 1.0 if done else clampf(float(studio.held_until(play, up, t) - c.note.hit) / maxf(1.0, up.at - c.note.hit), 0.0, 1.0)
	var soon: bool = not done and not gone and up.at - t <= play.step_ms
	var px := Cutin.fit(c.text.repeat(7), cell.size.x - 18, 27)
	var text: String = c.text.repeat(maxi(1, ceili(fill * 7.0)))
	var from := Vector2(cell.position.x + 9, cell.get_center().y + px * 0.36)
	on.draw_string_outline(FONT, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 8, PAPER if gone else INK)
	on.draw_string(FONT, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, RED if gone else (GOLD if soon or done else PAPER))
	return from.x + FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 4.0

func print_word(cell: Rect2, text: String, color: Color, edge: Color, tilt: float, pop: float, px := 32) -> void:
	px = Cutin.fit(text, cell.size.x - 6, px)
	on.draw_set_transform(cell.get_center(), deg_to_rad(tilt), Vector2.ONE * pop)
	var from := Vector2(-cell.size.x / 2, px * 0.36)
	on.draw_string_outline(FONT, from, text, HORIZONTAL_ALIGNMENT_CENTER, cell.size.x, px, 8, edge)
	on.draw_string(FONT, from, text, HORIZONTAL_ALIGNMENT_CENTER, cell.size.x, px, color)
	on.draw_set_transform(Vector2.ZERO)

func desk(play, t: int, p: Dictionary, center: Vector2, line: float, still: bool, list: Array) -> void:
	if list.is_empty():
		list = [{"note":{}, "text":""},{"note":{}, "text":""},{"note":{}, "text":""}]
	var sum := 0.0
	for c in list:
		sum += LONG_WIDE if c.has("up") else WIDE
	var zoom := minf(0.31, 322.0 / sum)
	var row := center.y + 42.0
	var x := center.x - sum * zoom / 2
	var spots := []
	var taps := []   # 손끝이 닿는 자리. 긴 키는 글자를 피해 오른쪽을 누른다.
	for c in list:
		var wide := (LONG_WIDE if c.has("up") else WIDE) * zoom
		spots.append(Vector2(x + wide / 2, row))
		taps.append(Vector2(x + wide * (0.74 if c.has("up") else 0.5), row))
		x += wide
	# 손가락은 방금 누른 키에 잠깐 머물다 다음 키로 옮겨 간다.
	var last := -1
	var next := -1
	var struck := -1   # 마지막으로 맞게 친 키
	var typed := 0
	for i in list.size():
		var n: Dictionary = list[i].note
		if n.is_empty():
			continue
		if n.hit >= 0 and n.hit <= t:
			struck = i
			typed += 1
		if n.hit >= 0 and n.hit <= t or studio.lost(play, n, t):
			last = i
		elif next < 0:
			next = i
	var depths := []
	for c in list:
		depths.append(depth_of(play, c, t, still))
	var press: float = clampf(depths[last], 0.0, 1.0) if last >= 0 else 0.0
	var at: Vector2 = taps[last] if last >= 0 else center + Vector2(0, 40)
	if next >= 0:
		var goal: Dictionary = list[next].note
		var left: float = maxf(goal.at - play.step_ms, (list[last].note.at if last >= 0 else goal.at - play.step_ms) + 110.0)
		at = at.lerp(taps[next], smoothstep(left, maxf(left + 60.0, goal.at - 70.0), t))
	if p.swing > 0:
		var nearest := 0
		for i in range(1, taps.size()):
			if absf(taps[i].x - at.x) < absf(taps[nearest].x - at.x):
				nearest = i
		at = at.lerp(taps[nearest], p.swing)
		depths[nearest] = maxf(depths[nearest], p.swing)
		press = maxf(press, p.swing)
	small_keys(center, spots[struck].x if struck >= 0 else 0.0, t - list[struck].note.hit if struck >= 0 else 9999, still)
	# 다 치면 키가 차례로 한 번씩 뛴다.
	var done: bool = typed == list.size() and list.all(func(c): return not c.has("up"))
	var tail: int = t - list[-1].note.hit if done else -1
	# 키 아래 불빛. 다음 키는 박자가 다가올수록 밝아지고, 친 키는 번쩍한 뒤 은은하게 남는다. 옆 키를 덮지 않게 먼저 그린다.
	for i in list.size():
		var n: Dictionary = list[i].note
		var half: float = (LONG_WIDE if list[i].has("up") else WIDE) * zoom * 0.5
		if n.is_empty():
			continue
		if n.hit >= 0 and n.hit <= t:
			var flash: float = 0.0 if still else 1.0 - smoothstep(0.0, 260.0, t - n.hit)
			glow(spots[i], half * (1.0 + 0.24 * flash), GOLD if n.get("exact",false) or n.demo else MINT, 0.4 + 0.6 * flash)
		elif not studio.lost(play, n, t):
			glow(spots[i], half, PAPER, 0.75 * clampf(1.0 - (n.at - t) / play.step_ms, 0.0, 1.0))
	for i in list.size():
		var c: Dictionary = list[i]
		var n: Dictionary = c.note
		var long: bool = c.has("up")
		var foot: Vector2 = spots[i]
		if done and not still:
			var u := clampf((tail - 150.0 - 45.0 * i) / 150.0, 0.0, 1.0)
			foot.y -= 11.0 * sin(PI * u)
		var d: float = depths[i]
		var hit: bool = not n.is_empty() and n.hit >= 0 and n.hit <= t
		var exact: bool = hit and p.swing == 0 and (n.get("exact",false) or n.demo)
		# 눌린 깊이만큼 키의 높이를 줄인다. 반쯤 내려가면 눌린 그림으로 바꾼다.
		var down := d > 0.5
		var art: Dictionary = (LONG_DOWN if down else LONG_UP) if long else ((LIT if exact else DOWN) if down else UP)
		var squash := lerpf(TALL, LOW, d) / (LOW if down else TALL)
		var size := Vector2(1.0 + 0.05 * maxf(d, 0.0), squash) * zoom
		key(art, foot, size, Color.WHITE)
		var face: Vector2 = foot + (art.face - art.foot) * size - Vector2(LONG_WIDE * 0.13 * zoom if long else 0.0, 0)
		var text: String = tr("CAPTION_HOLD_KEY").format({"key":c.text}) if long else c.text
		var px := Cutin.fit(text, (400.0 if long else 250.0) * zoom, roundi(150 * zoom))
		var ink := PAPER if long else INK
		if long:
			on.draw_string_outline(FONT, face + Vector2(-100, px * 0.36), text, HORIZONTAL_ALIGNMENT_CENTER, 200, px, 6, INK)
		on.draw_string(FONT, face + Vector2(-100, px * 0.36), text, HORIZONTAL_ALIGNMENT_CENTER, 200, px, ink)
	var top := lerpf(UP.foot.y - UP.face.y, DOWN.foot.y - DOWN.face.y, press) * zoom
	# 손끝은 글자를 가리지 않게 윗면의 위쪽 가장자리에 닿는다.
	var off := 1.0 - clampf(press * 2.0, 0.0, 1.0)
	var reach: float = off * (16.0 + 44.0 * p.lift - 16.0 * p.contact)
	var tip := Vector2(at.x, maxf(row - top - 14.0 - reach, line + 128.0))
	var shake: float = 0.0 if still or p.stretch < 0.0 else 0.8 * sin(t * TAU / 70.0)
	studio.stamp(studio.PUSH if press > 0.4 else studio.READY, tip + Vector2(shake, 0), HAND, 6.0 * p.lift * (1.0 - press))
	on.draw_set_transform(Vector2.ZERO)
	if struck >= 0 and not list[struck].has("up"):
		say(play, list[struck], spots[struck], t, zoom, still)
		if not still:
			fly(list[struck], spots[struck] + (DOWN.face - DOWN.foot) * zoom, t)

func depth_of(play, c: Dictionary, t: int, still: bool) -> float:
	var n: Dictionary = c.note
	if n.is_empty() or n.hit < 0 or n.hit > t:
		return 0.0
	if not c.has("up"):
		return depth(t - n.hit, t - up_at(play, n, t), still)
	var end: Dictionary = c.up
	if end.hit >= 0 and end.hit <= t:
		return depth(t - n.hit, t - end.hit, still)
	if studio.lost(play, end, t):
		return depth(t - n.hit, t - mini(t, studio.held_until(play, end, t)), still) if end.get("release_miss","") == "early" else 0.0
	return depth(t - n.hit, -1, still)

# 아래 줄의 빈 키. 치는 키에서 퍼진 울림에 조금씩 눌린다. 누르지는 않는다.
func small_keys(center: Vector2, from: float, age: int, still: bool) -> void:
	for i in 5:
		var foot := center + Vector2((i - 2) * 61.0, 94)
		var u := clampf((age - absf(foot.x - from) * 0.35) / 130.0, 0.0, 1.0)
		var dip: float = 0.0 if still else 0.13 * sin(PI * u)
		key(UP, foot, Vector2(0.145, 0.145 * (1.0 - dip)), Color("cfc2ab"))

# 받침 둘레로 번지는 불빛
func glow(foot: Vector2, half: float, color: Color, power: float) -> void:
	on.draw_set_transform(foot - Vector2(0, half * 0.28), 0, Vector2(1.0, 0.5))
	for k in 4:
		on.draw_circle(Vector2.ZERO, half * (1.28 - 0.09 * k), Color(color, 0.26 * power), true, -1.0, true)
	on.draw_set_transform(Vector2.ZERO)

# 예능 효과음 자막. 눌리면 '도', 올라오면 '각!'이 붙는다.
func say(play, c: Dictionary, foot: Vector2, t: int, zoom: float, still: bool) -> void:
	var age: int = t - c.note.hit
	var freed := t - up_at(play, c.note, t)
	var fade := 1.0 - smoothstep(170.0, 260.0, freed)
	if fade <= 0.0:
		return
	var pop := 1.0 if still else 1.0 + 0.4 * (1.0 - smoothstep(0.0, 60.0, age if freed < 0 else freed))
	on.draw_set_transform(Vector2(minf(foot.x + 52.0, 354.0), foot.y - TALL * zoom - 12.0), deg_to_rad(8), Vector2.ONE * pop)
	var text := tr("CAPTION_CLACK_DOWN") if freed < 0 else tr("CAPTION_CLACK")
	var px := Cutin.fit(text, 92, 27)
	on.draw_string_outline(FONT, Vector2(-60, 8), text, HORIZONTAL_ALIGNMENT_CENTER, 120, px, 9, Color(PAPER, fade))
	on.draw_string(FONT, Vector2(-60, 8), text, HORIZONTAL_ALIGNMENT_CENTER, 120, px, Color(RED, fade))
	on.draw_set_transform(Vector2.ZERO)

# 친 글자가 키에서 튀어나와 자막으로 날아간다.
func fly(c: Dictionary, from: Vector2, t: int) -> void:
	var u: float = (t - c.note.hit) / FLY
	if u < 0.0 or u >= 1.0 or not cells.has(c.note.at):
		return
	var to: Vector2 = cells[c.note.at]
	var spot := from.lerp(to, u * u * (3.0 - 2.0 * u)) + Vector2(18.0 * sin(PI * u), 0)
	print_word(Rect2(spot - Vector2(45, 20), Vector2(90, 40)), c.text, GOLD, INK, 14.0 * sin(PI * u), 1.0 + 0.45 * sin(PI * u))

func key(art: Dictionary, foot: Vector2, zoom: Vector2, tint: Color) -> void:
	on.draw_texture_rect_region(sheet, Rect2(foot + (art.cell.position - art.foot) * zoom, art.cell.size * zoom), art.cell, tint)
