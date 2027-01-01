extends RefCounted

const Palette = preload("res://game/palette.gd")

# 제작실 5호 '도망치면 휙휙 따라가!'. 부끄러운 출연자가 박자마다 좌우로 달아나고, 카메라를 밀어 따라간다.
# 꾹 대신 출연자가 얼어붙는다. 그동안 손을 가만히 두었다가 다시 튈 때 민다. 놓치면 화면 밖으로 나간다.
const Cutin = preload("res://game/cutin.gd")
const Kitchen = preload("res://game/kitchen.gd")
const Strokes = preload("res://game/strokes.gd")
const FONT = Palette.FONT
var sheet: Texture2D
const INK := Palette.INK
const NIGHT := Palette.NIGHT
const PAPER := Palette.LIGHT
const GOLD := Palette.GOLD
const RED := Palette.RED
const RULE := "CAMERA_RULE"
const LEAKED := "CAMERA_LEAKED"
const DONE := "CAMERA_DONE"
const STARE := 5            # 카메라와 눈이 마주친 자세
const HOP := 120.0          # 반대쪽으로 튀는 시간(ms). 가운데를 지날 때가 박자다.
const SNAP := 80.0          # 카메라가 따라붙는 시간(ms)
const SPAN := 0.25          # 모니터 가운데에서 출연자가 서는 곳까지
const RAIL := 84.0          # 책상에서 카메라가 오가는 거리
# 카메라 원화: 받침 밑면의 가운데(at)와 버튼 윗면(top)
const UP := {"at":Vector2(256,459), "top":71.0}
const DOWN := {"at":Vector2(767,459), "top":114.0}
const LIT := {"at":Vector2(1279,459), "top":114.0}
const ZOOM := 0.35
const HAND := 0.27

var owner_ref: WeakRef   # 서로를 붙잡아 게임을 닫아도 남는 일을 막는다.
var studio:
	get: return owner_ref.get_ref()
var on: Control
# 이번 그림에서 쓸 값. 모니터, 책상과 반짝임이 함께 읽는다.
var guest := -1.0     # 출연자의 자리. -1은 왼쪽 끝, 1은 오른쪽 끝
var air := 0.0        # 뛰어오른 높이(0~1)
var lens := -1.0      # 카메라의 자리
var chase := 0.0      # 카메라가 움직이는 빠르기와 방향
var frozen := -1.0    # 얼어붙어 있는 동안 지난 비율
var next := {}        # 다음에 튈 동작

func _init(owner) -> void:
	owner_ref = weakref(owner)
	on = owner.on

func track(play, t: int, end: float, demo: Array, still: bool) -> void:
	air = 0.0
	chase = 0.0
	frozen = -1.0
	next = {}
	if end >= 0:
		# 끝나는 네 음: 세 번 달아나다가 마지막에 가운데로 나와 포즈를 잡는다.
		var hops := 0
		for knock in Kitchen.KNOCKS:
			hops += int(knock <= end)
		guest = 0.0 if end >= Kitchen.TADA else (1.0 if hops % 2 else -1.0)
		lens = guest
		return
	# 리믹스에서는 앞 방의 타격을 카메라 이동으로 읽거나 다음 방의 방향을 예고하지 않는다.
	if play.is_remix and demo.is_empty():
		var group: int = play.group_of(t)
		if group>=0:
			demo = play.phrases[2*group] + play.phrases[2*group+1]
	var notes: Array = play.notes if demo.is_empty() else demo
	if notes.is_empty():
		return
	# 가운데를 지날 때가 박자이므로 절반만큼 먼저 튄다.
	var lead := 0 if still else roundi(HOP / 2)
	var i := -1
	if demo.is_empty():
		i = play.note_times.bsearch(t + lead, false) - 1
	else:
		while i + 1 < notes.size() and notes[i + 1].at <= t + lead:
			i += 1
	if i < 0:
		guest = -Strokes.toward(notes[0])
	else:
		var to := Strokes.toward(notes[i])
		var from := Strokes.toward(notes[i - 1]) if i > 0 else -to
		var u := 1.0 if still else clampf((t + lead - notes[i].at) / HOP, 0.0, 1.0)
		guest = lerpf(from, to, smoothstep(0.0, 1.0, u))
		air = sin(PI * u) if from != to else 0.0
		if notes[i].kind == "down" and i + 1 < notes.size() and u >= 1.0:
			frozen = clampf(float(t - notes[i].at) / (notes[i + 1].at - notes[i].at), 0.0, 1.0)
	if i + 1 < notes.size():
		next = notes[i + 1]
	# 카메라는 맞힌 동작만 따라간다.
	var found := []
	var j := mini(i + 2, notes.size() - 1)
	while j >= 0 and found.size() < 2:
		if notes[j].hit >= 0 and notes[j].hit <= t:
			found.append(notes[j])
		j -= 1
	if found.is_empty():
		lens = -Strokes.toward(notes[0])
	else:
		var to := Strokes.toward(found[0])
		var from := Strokes.toward(found[1]) if found.size() > 1 else -to
		var u := 1.0 if still else clampf((t - found[0].hit) / SNAP, 0.0, 1.0)
		lens = lerpf(from, to, 1.0 - (1.0 - u) * (1.0 - u))
		chase = (to - from) * 0.5 * (1.0 - u)
	# 아직 다 밀지 않은 손도 조금 따라간다.
	lens = clampf(lens + 0.3 * clampf(studio.slide.x / Strokes.REACH, -1.0, 1.0), -1.12, 1.12)

func caught() -> bool:
	return absf(guest - lens) < 0.7

func foot(mon: Rect2, still: bool) -> Vector2:
	return Vector2(mon.get_center().x + guest * SPAN * mon.size.x, mon.end.y - 10.0 - (0.0 if still else 20.0 * air))

# 떡메처럼 한쪽으로 치우친 소품까지 카메라 네모의 가운데에 들도록 옮기는 거리
func balance(name: String, pose: int, wide: float) -> float:
	var art = studio.cast.poses[name]
	var base := STARE if pose == STARE else 0   # 나머지 자세는 첫 자세에 맞춰야 흔들리지 않는다.
	var mark: Array = art.feet[base]
	var box: Array = art.boxes[base]
	return (mark[0] - box[0] - box[2] / 2.0) * wide / mark[2]

# 카메라가 비추는 네모
func view(mon: Rect2, still: bool) -> Rect2:
	var wide := mon.size.x * 0.44
	var top := mon.position.y + 50.0
	var box := Rect2(mon.get_center().x + lens * SPAN * mon.size.x - wide / 2, top, wide, mon.end.y - 3.0 - top)
	return box if frozen < 0.0 or not caught() or still else box.grow(-5.0 * frozen)

func monitor(play, t: int, mon: Rect2, still: bool, end: float) -> void:
	var box := view(mon, still)
	var shade := Color(NIGHT, 0.55)
	if end < Kitchen.TADA:
		# 카메라 밖은 어둡다.
		on.draw_rect(Rect2(mon.position, Vector2(mon.size.x, box.position.y - mon.position.y)), Color(NIGHT, 0.25))
		on.draw_rect(Rect2(mon.position.x, box.position.y, maxf(0.0, box.position.x - mon.position.x), mon.end.y - box.position.y), shade)
		on.draw_rect(Rect2(box.end.x, box.position.y, maxf(0.0, mon.end.x - box.end.x), mon.end.y - box.position.y), shade)
		corners(box, GOLD if caught() else RED)
		if t >= play.intro_ms and not next.is_empty():
			chevrons(play, t, mon)
	on.draw_circle(mon.position + Vector2(16, 19), 5.0, RED, true, -1.0, true)
	on.draw_string_outline(FONT, mon.position + Vector2(26, 25), "REC", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 5, INK)
	on.draw_string(FONT, mon.position + Vector2(26, 25), "REC", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, PAPER)
	if t < play.intro_ms or end >= Kitchen.TADA:
		var tall := maxf(42.0, mon.size.y * 0.26)
		var band := Rect2(mon.position.x + 6, mon.end.y - tall - 3, mon.size.x - 12, tall)
		on.draw_rect(band, Color(NIGHT, 0.85))
		word(band, tr(RULE if end < 0 else DONE), 24, PAPER if end < 0 else GOLD, INK)

# 달아날 쪽을 가리키는 세 화살표. 한 박 전부터 하나씩 켜지므로 동작 줄이기에서도 때를 읽을 수 있다.
func chevrons(play, t: int, mon: Rect2) -> void:
	var due: float = (next.at - t) / play.beat_ms
	if due > 1.0 or due < 0.0:
		return
	var way := Strokes.toward(next)
	var lit := ceili((1.0 - due) * 3.0)
	for i in 3:
		var at := Vector2(mon.get_center().x + way * (i - 1) * 17.0, mon.end.y - 52.0)
		var line := PackedVector2Array([at + Vector2(-way * 6, -12), at + Vector2(way * 6, 0), at + Vector2(-way * 6, 12)])
		on.draw_polyline(line, INK, 10.0, true)
		on.draw_polyline(line, GOLD if i < lit else Color("7b809c"), 5.0, true)

func corners(r: Rect2, color: Color) -> void:
	for corner in [[r.position, 1, 1], [Vector2(r.end.x, r.position.y), -1, 1], [Vector2(r.position.x, r.end.y), 1, -1], [r.end, -1, -1]]:
		var line := PackedVector2Array([corner[0] + Vector2(corner[1] * 18, 0), corner[0], corner[0] + Vector2(0, corner[2] * 18)])
		on.draw_polyline(line, INK, 8.0, true)
		on.draw_polyline(line, color, 4.0, true)

# ---------- 콘솔: 레일 위의 카메라와 미는 손 ----------
func spot(center: Vector2) -> Vector2:
	return center + Vector2(lens * RAIL, 84)

func desk(p: Dictionary, center: Vector2, still: bool) -> void:
	var rail := Rect2(center.x - 160, center.y + 80, 320, 14)
	studio.box(rail, NIGHT, 7, 3)
	for x in [-1, 1]:
		studio.box(Rect2(center.x + x * 156.0 - 7, center.y + 70, 14, 30), NIGHT, 6, 3)
	var base := spot(center)
	var art: Dictionary = LIT if caught() and (frozen >= 0.0 or p.age < 150) else DOWN
	# 맞힌 순간 카메라가 살짝 커졌다 돌아오고, 달리는 동안 가는 쪽으로 기운다.
	var pop: float = 0.0 if still or p.age > 160 else 0.05 * (1.0 - smoothstep(0.0, 160.0, p.age))
	var tilt := 7.0 * chase
	if p.swing > 0:
		# 레일에서 살짝 밀렸다 돌아온다. 초점 판정과 모니터는 움직이지 않는다.
		var way := -1.0 if on.swing_move == "left" else 1.0 if on.swing_move == "right" else -signf(lens)
		base.x = clampf(base.x + 30 * way * p.swing, center.x - 132, center.x + 132)
		tilt += 9 * way * p.swing
		pop -= 0.07 * p.swing
	studio.stamp(art.at, base, ZOOM * (1.0 + pop), tilt, 1.0, sheet)
	var tall: float = (art.at.y - art.top) * ZOOM * (1.0 + pop)
	var tip := base + Vector2(0, 9.0 - tall).rotated(deg_to_rad(tilt))
	studio.stamp(studio.PUSH, tip, HAND, tilt * 1.6)
	on.draw_set_transform(Vector2.ZERO)

func word(cell: Rect2, text: String, px: int, color: Color, edge: Color) -> void:
	px = Cutin.fit(text, cell.size.x - 4, px)
	var from := cell.get_center() + Vector2(-cell.size.x / 2, px * 0.36)
	on.draw_string_outline(FONT, from, text, HORIZONTAL_ALIGNMENT_CENTER, cell.size.x, px, 7, edge)
	on.draw_string(FONT, from, text, HORIZONTAL_ALIGNMENT_CENTER, cell.size.x, px, color)
