extends RefCounted

const Palette = preload("res://game/palette.gd")

# 제작실 3호 '썰렁하면 해골 쾅!'. 출연자가 썰렁한 개그를 하면 레버를 당겨 해골을 떨군다.
# 톡 한 번에 해골 하나, 꾹 누르면 영혼이 빠져나간다. 놓치면 까마귀만 지나간다.
const Cutin = preload("res://game/cutin.gd")
const FONT = Palette.FONT
var sheet: Texture2D
const INK := Palette.INK
const NIGHT := Palette.NIGHT
const PAPER := Palette.LIGHT
const GOLD := Palette.GOLD
const WALL := Color("8d8b89")
const RULE := "CUTIN_RULE"
const LEAKED := "CUTIN_LEAKED"
# 물음과 답. 구간마다 다음 개그로 넘어간다.
const JOKES := ["JOKE_1","JOKE_2","JOKE_3","JOKE_4","JOKE_5","JOKE_6"]   # 번역에는 물음|답으로 적는다.
const LAST_JOKE := "JOKE_LAST"
const STARE := [5, 5, 5]   # 흑백 컷에 쓸 출연자의 멍한 자세(타자, 펭귄, 토끼)
const SNAP := 420          # 다 떨군 뒤 흑백으로 얼어붙는 시간(ms)
# 레버 원화: 받침 밑면의 가운데와 공의 가운데
const UP := {"foot":Vector2(257,470), "ball":Vector2(256,139)}
const HALF := {"foot":Vector2(753,470), "ball":Vector2(851,181)}
const DOWN := {"foot":Vector2(1249,461), "ball":Vector2(1411,311)}
const GRIP := Vector2(250,862)   # 공을 감싸 쥔 손바닥 안쪽
const OPEN := Vector2(700,900)   # 놓고 펼친 손
const ZOOM := 0.46
const HAND := 0.42

var owner_ref: WeakRef   # 서로를 붙잡아 게임을 닫아도 남는 일을 막는다.
var studio:
	get: return owner_ref.get_ref()
var on: Control

func _init(owner) -> void:
	owner_ref = weakref(owner)
	on = owner.on

# 이번 차례의 해골(톡)과 영혼(꾹) 자리
static func drops(notes: Array) -> Array:
	var out := []
	for i in notes.size():
		if notes[i].kind == "tap":
			out.append({"note":notes[i]})
		elif notes[i].kind == "down":
			out.append({"note":notes[i], "up":notes[i + 1]})
	return out

# 모니터가 얼마나 흑백인지. 이번 차례의 해골을 다 떨구면 출연자가 얼어붙는다. 영혼이 나가는 동안에는 천천히 색이 빠진다.
func grey(notes: Array, t: int, p: Dictionary) -> float:
	if p.stretch >= 0.0:
		return smoothstep(0.0, 0.8, p.stretch)
	for n in notes:
		if n.hit < 0 or n.hit > t:
			return 0.0
	if notes.is_empty():
		return 0.0
	return 1.0 - smoothstep(SNAP - 80.0, SNAP, t - notes.back().hit)

func still(name: String, i: int, at: Vector2, width: float, alpha: float) -> void:
	studio.cast.pose(name, i, at, width, 0.0, Vector2.ONE, alpha, true)

func monitor(play, t: int, mon: Rect2, calm: bool, list: Array) -> void:
	var tall := clampf(mon.size.y * 0.38, 54.0, 76.0)
	var band := Rect2(mon.position.x + 6, mon.end.y - tall - 3, mon.size.x - 12, tall)
	if t < play.intro_ms:
		on.draw_rect(band, Color(NIGHT, 0.85))
		var px := Cutin.fit(tr(RULE), band.size.x - 8, 24)
		var from := Vector2(band.position.x, band.get_center().y + px * 0.36)
		on.draw_string_outline(FONT, from, tr(RULE), HORIZONTAL_ALIGNMENT_CENTER, band.size.x, px, 7, INK)
		on.draw_string(FONT, from, tr(RULE), HORIZONTAL_ALIGNMENT_CENTER, band.size.x, px, PAPER)
		return
	if list.is_empty():
		return
	on.draw_rect(band, Color(NIGHT, 0.72))
	var sum := 0.0
	for c in list:
		sum += 2.4 if c.has("up") else 1.0
	var unit := minf(band.size.x / sum, tall * 1.35)
	var x := band.get_center().x - unit * sum / 2
	for c in list:
		var wide := unit * (2.4 if c.has("up") else 1.0)
		var cell := Rect2(x, band.position.y, wide, tall)
		x += wide
		if c.has("up"):
			soul(play, t, cell, c, calm)
		else:
			skull(play, t, cell, c.note, calm)

func skull(play, t: int, cell: Rect2, n: Dictionary, calm: bool) -> void:
	var at := cell.get_center()
	var size := cell.size.y * 0.82
	if studio.lost(play, n, t):
		crow(at, size)
		return
	if n.hit >= 0 and n.hit <= t:
		# 떨어져 찌그러졌다가 튀어 오른다. 살짝 어긋나면 기울어 박힌다.
		var age: int = t - n.hit
		var off: int = n.hit - n.at
		var slam := 0.0 if calm else 1.0 - smoothstep(0.0, 70.0, age)
		var hop := 0.0 if calm else 7.0 * sin(PI * clampf((age - 70) / 110.0, 0.0, 1.0))
		Cutin.draw(on, Cutin.Kind.SKULL, at + Vector2(0, -26.0 * slam - hop), size * (1.0 + 0.22 * slam), 0.0 if n.get("exact", true) else (16.0 if off > 0 else -16.0))
		return
	var near := clampf(1.0 - (n.at - t) / play.step_ms, 0.0, 1.0)
	ring(at, size * (0.44 + (0.0 if calm else 0.05 * near)), near)
	# 떨어질 해골이 자리 위에 매달려 기다린다.
	if near > 0.0:
		var sway := 0.0 if calm else 7.0 * sin(t * TAU / 180.0) * near
		Cutin.draw(on, Cutin.Kind.SKULL, at + Vector2(0, -size * lerpf(1.1, 0.72, near)), size * 0.8, sway, near)

# 꾹 누르는 동안 영혼이 줄을 따라 오른쪽 끝까지 빠져나간다.
func soul(play, t: int, cell: Rect2, c: Dictionary, calm: bool) -> void:
	var size := cell.size.y * 0.84
	var from := Vector2(cell.position.x + size * 0.5, cell.get_center().y)
	var to := Vector2(cell.end.x - size * 0.5, from.y)
	var n: Dictionary = c.note
	var up: Dictionary = c.up
	if studio.lost(play, n, t):
		crow(cell.get_center(), size)
		return
	var begun: bool = n.hit >= 0 and n.hit <= t
	var near := 1.0 if begun else clampf(1.0 - (n.at - t) / play.step_ms, 0.0, 1.0)
	on.draw_dashed_line(from, to, Color(PAPER, 0.35).lerp(GOLD, near), 4.0, 9.0)
	ring(to, size * 0.4, 1.0 if begun else near)
	if not begun:
		Cutin.draw(on, Cutin.Kind.SOUL, from, size * lerpf(0.7, 0.85, near), 0.0, lerpf(0.45, 1.0, near))
		return
	var done: bool = up.hit >= 0 and up.hit <= t
	var fill := 1.0 if done else clampf(float(studio.held_until(play, up, t) - n.hit) / maxf(1.0, up.at - n.hit), 0.0, 1.0)
	var at := from.lerp(to, fill)
	on.draw_line(from, at, GOLD, 6.0, true)
	if studio.lost(play, up, t):
		crow(at, size)
		return
	var soon: bool = not done and up.at - t <= play.step_ms
	var pop := 0.25 * (1.0 - smoothstep(0.0, 120.0, t - up.hit)) if done and not calm else 0.0
	Cutin.draw(on, Cutin.Kind.SOUL, at, size * ((1.08 if soon else 0.95) + pop), 0.0 if calm else 6.0 * sin(t * TAU / 700.0), 1.0, GOLD.lightened(0.15) if soon else Color.WHITE)

# 놓친 자리에 앉은 까마귀. 어두운 띠에 묻히지 않게 밝은 바탕을 깐다.
func crow(at: Vector2, size: float) -> void:
	on.draw_circle(at, size * 0.54, Color(PAPER, 0.9), true, -1.0, true)
	Cutin.draw(on, Cutin.Kind.CROW, at, size * 0.8)

# 해골이나 영혼이 들어갈 점선 자리
func ring(at: Vector2, radius: float, near: float) -> void:
	for i in 10:
		on.draw_arc(at, radius, i * TAU / 10.0, (i + 0.55) * TAU / 10.0, 6, Color(PAPER, 0.4).lerp(GOLD, near), 2.0 + 1.5 * near, true)

func desk(p: Dictionary, center: Vector2) -> void:
	var press: float = studio.press_of(p)
	# 손이 공에 닿은 뒤 레버가 내려간다.
	var art: Dictionary = DOWN if press > 0.62 else (HALF if press > 0.2 else UP)
	var foot := center + Vector2(-24, 82)
	studio.stamp(art.foot, foot, ZOOM, 0.0, 1.0, sheet)
	on.draw_set_transform(Vector2.ZERO)
	on.draw_string(FONT, foot + Vector2(-70, -9), tr("CUTIN_SKULL"), HORIZONTAL_ALIGNMENT_CENTER, 140, Cutin.fit(tr("CUTIN_SKULL"), 92, 21), INK)
	var ball: Vector2 = foot + (art.ball - art.foot) * ZOOM
	var reach: float = 0.0 if press > 0.2 else 12.0 + 34.0 * p.lift - 12.0 * p.contact
	# 놓친 직후에는 빈손을 편다.
	if p.miss > 0.15 and press <= 0.2:
		studio.stamp(OPEN, ball + Vector2(26, -26), HAND, 0.0, 1.0, sheet)
	else:
		studio.stamp(GRIP, ball + Vector2(0, -reach), HAND, 6.0 * p.lift * (1.0 - press), 1.0, sheet)
	on.draw_set_transform(Vector2.ZERO)
