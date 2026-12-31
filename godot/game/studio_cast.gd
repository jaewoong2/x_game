extends RefCounted

# 예능 제작실 1호 '음향실 삐— 처리!' 무대.
# 위쪽 모니터에는 시즌 1 출연진과 짧은 자막, 길게 누를 때 빨간 말풍선이 뜨고,
# 아래쪽 음향 콘솔에는 대왕 빨간 버튼(톡/삐— 꾹)과 VU 미터, PD의 손이 박자에 맞춰 움직인다.
const Cast = preload("res://game/cast.gd")
const FONT = preload("res://art/Jua-Regular.ttf")
const INK := Color("492828")
const NIGHT := Color("2b2f4a")
const PAPER := Color("fff8ea")
const CREAM := Color("f7ecd8")
const GOLD := Color("f3c77b")
const RED := Color("e2674e")
const MINT := Color("70f2cf")
const SUBS := ["[충격!]", "[실화?!]", "[대박ㅋㅋ]", "[레전드!]", "[갓PD]", "[시청률↑]"]
const TYPOS := ["[츙격;;]", "[자막누락]", "[진짜최종]"]

# 모니터 속 출연진의 가장 큰 폭과, 폭에 대한 가장 큰 키의 비율(직장인, 펭귄, 토끼).
const GUEST_WIDE := [165.0, 132.0, 148.0]
const GUEST_TALL := [1.04, 1.06, 1.12]

# 장갑의 바깥 윤곽. 원점은 버튼에 닿는 집게손가락 끝이고, 손목에서 엄지, 집게손가락, 접은 세 손가락 순서로 돈다.
const GLOVE := [
	Vector2(3,-77), Vector2(-9,-67), Vector2(-21,-58), Vector2(-28,-48), Vector2(-25,-39), Vector2(-17,-38), Vector2(-11,-44),
	Vector2(-10,-32), Vector2(-10,-14), Vector2(-7,-4), Vector2(0,0), Vector2(7,-4), Vector2(10,-14), Vector2(11,-32),
	Vector2(14,-26), Vector2(20,-24), Vector2(26,-27), Vector2(28,-34),
	Vector2(32,-29), Vector2(38,-31), Vector2(41,-37), Vector2(41,-43),
	Vector2(46,-43), Vector2(49,-50), Vector2(47,-60), Vector2(41,-69), Vector2(35,-77)]
# 손가락 사이의 짧은 접힌 선
const CREASES := [[Vector2(11,-32),Vector2(13,-45)], [Vector2(28,-34),Vector2(28,-46)], [Vector2(41,-43),Vector2(39,-52)], [Vector2(-11,-44),Vector2(-5,-53)]]

var on: Control
var cast: Cast
var glove := PackedVector2Array()
var guide := false   # 본방에서도 위쪽 박자 점이 보이면 켠다. 연습은 따로 켜지 않아도 된다.

func _init(canvas: Control, shared_cast: Cast):
	on = canvas
	cast = shared_cast
	# 점 사이를 부드럽게 이어 손 전체를 한 덩어리로 만든다.
	var n := GLOVE.size()
	for i in n:
		for step in 5:
			glove.append(GLOVE[i].cubic_interpolate(GLOVE[(i + 1) % n], GLOVE[(i + n - 1) % n], GLOVE[(i + 2) % n], step / 5.0))

# 차례 표시와 일시정지 버튼 아래에서 모니터를 시작하고, 콘솔은 하단 판정판 위에 둔다.
func layout(size: Vector2, play, live: bool) -> Dictionary:
	var top := (96.0 if guide or play.practice >= 0 else 64.0) + 8.0
	var line := maxf(top + 132.0, roundf(size.y * 0.42) - 50.0)
	var ground := size.y - (90.0 if live else 16.0)
	# 들어 올린 장갑은 center보다 175쯤 위, 앙코르 배지는 122 아래까지 닿는다.
	var center := Vector2(210.0, roundf(lerpf(line + 186.0, ground - 122.0, 0.6)))
	return {"mon": Rect2(44, top, 332, line - 12.0 - top), "line": line, "center": center}

func draw(play, t: int, live: bool, still: bool):
	var size: Vector2 = on.size
	var plan := layout(size, play, live)
	var line: float = plan.line
	var p := Cast.motion(play, t)
	var group: int = maxi(0, play.group_of(t))
	var pingpong: bool = play.is_pingpong(t)
	var hold_bar: bool = group < play.kinds.size() and "down" in play.kinds[group]
	var holding: bool = p.stretch >= 0.0

	# 1. 위쪽: 부조정실 벽 + 레트로 방송 모니터
	on.draw_rect(Rect2(0, 0, size.x, line), NIGHT)
	var mon: Rect2 = plan.mon
	# 홈의 TV처럼 아이보리 몸체 안에 모서리가 둥근 화면을 넣는다.
	box(mon.grow(6), GOLD if pingpong else PAPER, 22, 3)
	box(mon, Color("3c4364") if not holding else Color("4a2832"), 16, 3)

	# 모니터 속 시즌 1 출연진 (직장인 · 펭귄 · 토끼 순환 출연)
	var guest := group % 3
	var guest_pose := 3 if p.age < 180 else (5 if p.miss > 0.2 else (2 if p.due <= 90 else (1 if p.due <= 230 else 0)))
	var g_pos := Vector2(mon.position.x + mon.size.x * 0.34, mon.end.y - 8)
	# 키가 가장 큰 자세도 모니터 위로 넘치지 않는 폭
	var g_wide := minf(GUEST_WIDE[guest], (mon.size.y - 16.0) / GUEST_TALL[guest])
	cast.home()
	match guest:
		0: cast.pose("office", guest_pose, g_pos, g_wide)
		1: cast.pose("penguin", guest_pose, g_pos, g_wide)
		2: cast.pose("mochi", guest_pose, g_pos + Vector2(26, 0), g_wide)
	cast.home()

	# 모니터 우측 말풍선 (홀드 예고/진행 중 빨간 해골 금지 멘트 vs 일반 예능 드립)
	var bubble := Rect2(mon.position.x + mon.size.x * 0.54, mon.position.y + 18, mon.size.x * 0.41, 46)
	# 앞 구간에 꾹이 없어도 다음 구간 첫 박이 꾹이면 미리 알린다.
	var warn_hold: bool = holding or (p.due <= 250 and next_is_down(play, t))
	if warn_hold:
		var swell := 0.0 if still else 3.0 * sin(t * TAU / 120.0)
		var bb := bubble.grow(swell)
		box(bb, RED, 14, 2, PAPER)
		var b_txt := "삐————!!" if holding else "#%@! ☠"
		on.draw_string(FONT, Vector2(bb.position.x, bb.position.y + 30), b_txt, HORIZONTAL_ALIGNMENT_CENTER, bb.size.x, 22, PAPER)
	else:
		box(bubble, PAPER, 14, 2)
		var line_txt := "이거 실화?!" if guest == 0 else ("빙판 찢었다!" if guest == 1 else "떡 하나만!")
		on.draw_string(FONT, Vector2(bubble.position.x, bubble.position.y + 29), line_txt, HORIZONTAL_ALIGNMENT_CENTER, bubble.size.x, 15, INK)

	# 성공과 실패 자막은 출연자의 손이 닿지 않는 모니터 오른쪽 아래에 짧게 띄운다. 길게 누르기 예고와 진행 중에는 쉰다.
	if not warn_hold:
		if p.age < 380:
			var pop := 1.0 if still else (1.0 + 0.14 * sin(PI * clampf(p.age / 160.0, 0.0, 1.0)))
			caption(mon, SUBS[group % SUBS.size()], roundi(22 * pop), GOLD, INK)
		elif p.miss > 0.15:
			caption(mon, "심의 경고!!" if hold_bar else TYPOS[group % TYPOS.size()], 20, RED, PAPER)

	# 2. 아래쪽: 음향감독 콘솔 책상 + VU 미터 + 대왕 빨간 버튼 + PD 손
	on.draw_rect(Rect2(0, line, size.x, 14), Color("c9a982"))
	on.draw_line(Vector2(0, line), Vector2(size.x, line), INK, 3.0)
	on.draw_rect(Rect2(0, line + 14, size.x, size.y - line - 14), CREAM)

	var center: Vector2 = plan.center

	# 콘솔 판넬
	var deck := Rect2(26, center.y - 118, 368, 224)
	box(deck, GOLD if pingpong else PAPER, 28, 4)
	box(deck.grow(-10), Color("e6d5b8"), 19, 2)

	# 양쪽 VU 오디오 레벨 미터 (박자에 맞춰 통통!)
	var beat_lvl := 0.45 if still else (0.25 + 0.65 * pow(1.0 - fposmod(float(t), play.beat_ms) / play.beat_ms, 2.0))
	if holding or p.age < 150:
		beat_lvl = 0.96
	for side in [-1, 1]:
		var vx: float = center.x + side * 142.0 - 14.0
		var vy := center.y - 76.0
		box(Rect2(vx, vy, 28, 132), NIGHT, 9, 2)
		var lit := int(round(beat_lvl * 8.0))
		for seg in 8:
			var sy := vy + 116.0 - seg * 15.0
			var col := (RED if seg >= 6 else (GOLD if seg >= 4 else MINT)) if seg < lit else Color("3b4060")
			box(Rect2(vx + 5, sy, 18, 10), col, 4)

	# 손끝과 버튼 윗면의 거리. 0보다 작으면 닿은 채 그만큼 눌린다. 버튼은 손가락이 닿은 뒤에만 내려간다.
	var press: float = 1.0 if holding else 1.0 - (smoothstep(0.0, 60.0, p.age) if p.up else smoothstep(50.0, 120.0, p.age))
	var reach: float = lerpf(18.0 + 54.0 * p.lift - 25.0 * p.contact, -10.0, press)
	var press_depth: float = clampf(-reach / 0.56, 0.0, 18.0)

	# 대왕 빨간 아케이드 버튼 (누르면 푹 들어감!)
	var btn_r := 76.0
	# 받침대 그림자 + 하우징
	on.draw_set_transform(center + Vector2(0, 26), 0, Vector2(1.0, 0.56))
	on.draw_circle(Vector2.ZERO, btn_r + 16.0, Color(INK, 0.22))
	on.draw_circle(Vector2.ZERO, btn_r + 10.0, NIGHT)
	on.draw_circle(Vector2.ZERO, btn_r + 10.0, INK, false, 4.0)
	# 버튼 옆면 (깊이감)
	var cap_y: float = -18.0 + press_depth
	on.draw_circle(Vector2(0, 4), btn_r, Color("a83f2e"))
	on.draw_circle(Vector2(0, 4), btn_r, INK, false, 4.0)
	on.draw_rect(Rect2(-btn_r, cap_y, btn_r * 2.0, 4.0 - cap_y), Color("a83f2e"))
	# 버튼 윗면
	var top_col := GOLD if (holding and not still and int(t / 90.0) % 2 == 0) else RED
	on.draw_circle(Vector2(0, cap_y), btn_r, top_col)
	on.draw_circle(Vector2(0, cap_y), btn_r, INK, false, 4.0)
	on.draw_circle(Vector2(-20, cap_y - 22), btn_r * 0.24, Color(PAPER, 0.35))
	on.draw_set_transform(Vector2.ZERO)

	var face: float = center.y + 26.0 + 0.56 * cap_y
	# 누르는 동안에는 말풍선이 삐— 소리를 알리므로 버튼 글자는 비운다.
	if not holding:
		var btn_label := "삐— 꾹!" if warn_hold else "쾅!"
		on.draw_string_outline(FONT, Vector2(0, face + 15.0), btn_label, HORIZONTAL_ALIGNMENT_CENTER, size.x, 30, 6, INK)
		on.draw_string(FONT, Vector2(0, face + 15.0), btn_label, HORIZONTAL_ALIGNMENT_CENTER, size.x, 30, PAPER)

	# 위에서 내려온 장갑의 집게손가락 끝이 버튼 윗면에 닿고, 눌린 동안 함께 내려간다.
	on.draw_set_transform(Vector2(center.x, face - 28.0 - maxf(reach, 0.0)), deg_to_rad(7.0 * p.lift * (1.0 - press)))
	on.draw_colored_polygon(glove, PAPER)
	var rim := glove.duplicate()
	rim.append(glove[0])
	rim.append(glove[1])
	on.draw_polyline(rim, INK, 4.0, true)
	for crease in CREASES:
		on.draw_line(crease[0], crease[1], INK, 3.0, true)
	box(Rect2(-2, -92, 42, 19), GOLD, 8, 3)
	on.draw_set_transform(Vector2.ZERO)

	# 2박 핑퐁 앙코르 배지. 예고하는 손을 가리지 않게 콘솔 아래 테두리에 붙인다.
	if pingpong:
		var badge := Rect2(130, deck.end.y - 14, 160, 28)
		box(badge, RED, 14, 3)
		on.draw_string(FONT, Vector2(badge.position.x, badge.position.y + 20), "2박 핑퐁 앙코르!", HORIZONTAL_ALIGNMENT_CENTER, badge.size.x, 15, PAPER)

	# 성공 스파크
	if not still and p.age < 290:
		var u: float = p.age / 290.0
		for j in 6:
			var a := j * PI / 3.0 + 0.25
			Cast.star(on, center + Vector2(cos(a) * (105 + 34 * u), sin(a) * (72 + 28 * u)), sin(PI * u), u)

func box(rect: Rect2, color: Color, radius: int, border := 0, edge := INK):
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.set_border_width_all(border)
	style.border_color = edge
	on.draw_style_box(style, rect)

func caption(mon: Rect2, text: String, px: int, color: Color, edge: Color):
	var at := Vector2(mon.end.x - 130.0, mon.end.y - 20.0)
	on.draw_string_outline(FONT, at, text, HORIZONTAL_ALIGNMENT_CENTER, 124.0, px, 6, edge)
	on.draw_string(FONT, at, text, HORIZONTAL_ALIGNMENT_CENTER, 124.0, px, color)

func next_is_down(play, t: int) -> bool:
	for n in play.notes:
		if n.at >= t - 120 and n.at <= t + 260:
			return n.kind == "down"
	return false
