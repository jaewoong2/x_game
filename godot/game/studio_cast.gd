extends RefCounted

const I18n = preload("res://game/i18n.gd")
const Catalog = preload("res://game/show_catalog.gd")
const Content = preload("res://game/show_content.gd")
const Track = Catalog.Track

const Palette = preload("res://game/palette.gd")

# 예능 제작실 무대. 위쪽 모니터에는 시즌 1 출연진이, 아래쪽 콘솔에는 방마다 다른 도구와 PD의 손이 나온다.
# 음향실(버튼)의 모니터는 secret_desk.gd, 자막실(키보드)은 caption_desk.gd, 컷인실(레버)은 cutin_desk.gd,
# 편집실(가위)은 edit_desk.gd, 카메라실(카메라)은 camera_desk.gd에서 그린다.
const CaptionDesk = preload("res://game/caption_desk.gd")
const CutinDesk = preload("res://game/cutin_desk.gd")
const SecretDesk = preload("res://game/secret_desk.gd")
const EditDesk = preload("res://game/edit_desk.gd")
const CameraDesk = preload("res://game/camera_desk.gd")
var console: Texture2D
const SCREEN_FRAME := Rect2(56,37,1424,441)   # 가운데가 뚫린 모니터 테두리
const PANEL_FRAME := Rect2(54,548,1428,442)   # 콘솔 판
const Cast = preload("res://game/cast.gd")
const Kitchen = preload("res://game/kitchen.gd")
const FONT = Palette.FONT
const INK := Palette.INK
const NIGHT := Palette.NIGHT
const PAPER := Palette.LIGHT
const CREAM := Palette.PAPER
const GOLD := Palette.GOLD
const RED := Palette.RED
const MINT := Palette.MINT

# 모니터 속 출연진의 가장 큰 폭과, 폭에 대한 가장 큰 키의 비율(타자, 펭귄, 토끼).
const GUESTS := Content.GUESTS
const GUEST_WIDE := [152.0, 132.0, 148.0]
const GUEST_TALL := [1.10, 1.06, 1.12]

# 버튼과 손 원화(3열 2행, 칸마다 512). 버튼은 받침 밑면의 가운데, 손은 집게손가락 끝이 기준점이다.
const CELL := 512.0
const UP := {"at": Vector2(260.5, 451), "top": 104.0}   # 튀어나온 버튼
const DOWN := {"at": Vector2(766, 451), "top": 234.0}   # 끝까지 눌린 버튼
const LIT := {"at": Vector2(1278, 451), "top": 234.0}   # 눌린 채 불이 켜진 버튼
const READY := Vector2(279, 987)   # 내려오는 손
const PUSH := Vector2(772, 988)   # 힘주어 누르는 손
# 말풍선 문구: 준비, 누르는 중, 떼기 반 박 전, 떼는 순간
const HOLD_TALK := {
	Track.BLEEP:["DESK_BLEEP_1","DESK_BLEEP_2","DESK_READY_RELEASE","JUDGE_RELEASE_NOW"],
	Track.CAPTION:["DESK_CAPTION_1","DESK_CAPTION_2","DESK_READY_RELEASE","JUDGE_RELEASE_NOW"],
	Track.CUTIN:["DESK_CUTIN_1","DESK_CUTIN_2","DESK_READY_RELEASE","JUDGE_RELEASE_NOW"],
	Track.EDIT:["DESK_EDIT_1","TAKE_CUTTING","DESK_EDIT_3","DESK_EDIT_4"],
	Track.CAMERA:["DESK_CAMERA_1","DESK_CAMERA_2","DESK_CAMERA_3","DESK_CAMERA_4"]}
const GUEST_TALK := {
	Track.BLEEP:SecretDesk.OPENING,
	Track.CAPTION:["GUEST_CAPTION_BATTER","GUEST_CAPTION_PENGUIN","GUEST_CAPTION_RABBIT"],
	Track.CUTIN:["","",""],   # 컷인실은 CutinDesk.JOKES를 쓴다.
	Track.EDIT:["GUEST_EDIT_BATTER","GUEST_EDIT_PENGUIN","GUEST_EDIT_RABBIT"],
	Track.CAMERA:["GUEST_CAMERA_BATTER","GUEST_CAMERA_PENGUIN","GUEST_CAMERA_RABBIT"]}
const LEAKED := {Track.BLEEP:SecretDesk.LEAKED, Track.CAPTION:CaptionDesk.LEAKED, Track.CUTIN:CutinDesk.LEAKED, Track.EDIT:EditDesk.LEAKED, Track.CAMERA:CameraDesk.LEAKED}
const LAST_TALK := {Track.BLEEP:"GUEST_LAST_BLEEP", Track.CAPTION:"GUEST_LAST_CAPTION", Track.CUTIN:"GUEST_LAST_CUTIN", Track.EDIT:"GUEST_LAST_EDIT", Track.CAMERA:"GUEST_LAST_CAMERA"}   # 마지막 음의 한마디
const BUTTON_ZOOM := 0.42
const HAND_ZOOM := 0.30

var on: Control
var cast: Cast
var buzzer: Texture2D
var captions: CaptionDesk
var cutins: CutinDesk
var secrets: SecretDesk
var edits: EditDesk
var cameras: CameraDesk
var slide := Vector2.ZERO   # 아직 세지 않은 손의 움직임. 가위와 카메라가 조금 따라간다.
var let_go := {}   # 일찍 뗀 시각
var guide := false   # 본방에서도 위쪽 박자 점이 보이면 켠다. 연습은 따로 켜지 않아도 된다.

var last_phrase: Array = []
var items: Array = []

var flat_box := StyleBoxFlat.new()

var panel_box := StyleBoxTexture.new()

func _init(canvas: Control, shared_cast: Cast) -> void:
	on = canvas
	cast = shared_cast
	captions = CaptionDesk.new(self)
	cutins = CutinDesk.new(self)
	secrets = SecretDesk.new(self)
	edits = EditDesk.new(self)
	cameras = CameraDesk.new(self)

func prepare() -> void:
	let_go.clear()
	last_phrase = []
	items = []
	var textures := cast.content.textures
	console = textures.get(Content.pose("console"))
	panel_box.texture = console
	buzzer = textures.get(Content.pose("buzzer"))
	captions.sheet = textures.get(Content.pose("keycaps"))
	cutins.sheet = textures.get(Content.pose("lever"))
	edits.sheet = textures.get(Content.pose("scissors"))
	cameras.sheet = textures.get(Content.pose("camera"))

# 조명, 무대, 댓글과 양옆 확장이 같은 좌표를 읽는다. 크기나 안내 영역이 바뀔 때만 계산한다.
var plan_size := Vector2.ZERO
var plan_top := -1.0
var plan_cache := {}

func layout(size: Vector2, play, live: bool) -> Dictionary:
	var top := (104.0 if guide or play.practice>=0 else 72.0) if live else 0.0
	if size!=plan_size or top!=plan_top:
		plan_size = size
		plan_top = top
		plan_cache = measure(size,top)
	return plan_cache

func measure(size: Vector2, top: float) -> Dictionary:
	# 홈 TV에는 출연자와 방송 자막을 확대해 보여 준다.
	if top==0:
		return {"mon":Rect2(32,32,size.x-64,size.y-64),"line":size.y,"center":size/2}
	var line := maxf(top + 137.0, roundf(size.y * 0.42) - 50.0)
	var ground := size.y - 90.0
	# 들어 올린 장갑은 center보다 175쯤 위, 앙코르 배지는 122 아래까지 닿는다.
	var center := Vector2(210.0, roundf(lerpf(line + 186.0, ground - 122.0, 0.6)))
	return {"mon": Rect2(44, top, 332, line - 17.0 - top), "line": line, "center": center}

func hold_prompt(play, t: int, p: Dictionary) -> String:
	var talk: Array = HOLD_TALK[scene_at(play,t)]
	if p.stretch<0.0:
		return tr(talk[0])
	if p.release_in>play.step_ms:
		return tr(talk[1])
	return tr(talk[3] if p.release_in<=play.exact_ms else talk[2])

func draw(play, t: int, live: bool, still: bool) -> void:
	var size: Vector2 = on.size
	var plan := layout(size, play, live)
	var line: float = plan.line
	var end: float = on.end_beats() if on.closing() else -1.0
	var tada: bool = end>=Kitchen.TADA
	var demo: Array = on.demo_notes()
	var p := Cast.motion(play, t, still, demo) if end<0 else Cast.closing(play, end, still)
	# 연습·재개 카운트 동안에는 시작할 구간의 도구와 키를 미리 보여 준다.
	var at: int = t if demo.is_empty() else on.count_to
	var group: int = maxi(0, play.group_of(at))
	var pingpong: bool = play.is_pingpong(at)
	var holding: bool = p.stretch >= 0.0
	var scene := scene_at(play, at)
	var notes := beat_notes(play, at)
	if end>=0:
		last_phrase = []
		items = last_words(scene, play, end)
	elif not is_same(notes, last_phrase):
		last_phrase = notes
		match scene:
			Track.CAPTION: items = CaptionDesk.keys(group,notes)
			Track.CUTIN: items = CutinDesk.drops(notes)
			Track.EDIT: items = EditDesk.takes(group,notes)
			Track.CAMERA: items = []
			_: items = SecretDesk.cells(group,notes)

	# 1. 위쪽: 부조정실 벽 + 레트로 방송 모니터
	on.draw_rect(Rect2(0, 0, size.x, line), Cast.WALL)
	var mon: Rect2 = plan.mon
	if p.exact and p.age < 80:
		mon = mon.grow(3.0*(1.0-smoothstep(0,80,p.age)))
	if scene == Track.CAMERA:
		cameras.track(play, t, end, demo, still)
	box(mon.grow(2), Color("4a2832") if holding and scene == Track.BLEEP else Color("3c4364"), 12)

	# 모니터 속 시즌 1 출연진 (타자 · 펭귄 · 토끼 순환 출연)
	var guest := group % 3 if end<0 else 0
	var guest_pose := 3 if p.age < 180 else (5 if p.miss > 0.2 else (2 if p.due <= 90 else (1 if p.due <= 230 else 0)))
	if end>=0:
		# 끝나는 네 음: 세 번 움찔하고 마지막에 활짝 웃는다.
		guest_pose = 3 if p.age < 120 and not still else 0
		if tada:
			guest_pose = 4
		elif scene == Track.CUTIN and end >= Kitchen.KNOCKS[2]:
			guest_pose = 1
	var g_pos := Vector2(mon.position.x + mon.size.x * 0.34, mon.end.y - 8)
	# 키가 가장 큰 자세도 모니터 위로 넘치지 않는 폭
	var g_wide := minf(GUEST_WIDE[guest], (mon.size.y - 16.0) / GUEST_TALL[guest])
	if guest == 2:
		g_pos.x += 26
	if tada and not still:
		g_pos.y -= 9*absf(sin(PI*(end-Kitchen.TADA)))
	# 흑백 정지 컷(0~1). 컷인실에서만 쓴다.
	var grey: float = cutins.grey(notes, t, p) if scene == Track.CUTIN else 0.0
	if end>=0 and scene == Track.CUTIN:
		grey = float(end>=Kitchen.KNOCKS[2] and not tada)
	cast.home()
	if scene == Track.CAMERA:
		# 좌우에 설 수 있게 작게 그린다. 얼어붙은 동안에는 카메라와 눈이 마주친다.
		g_wide = minf(g_wide, (mon.size.y - 62.0) / GUEST_TALL[guest])
		if cameras.frozen >= 0.0:
			guest_pose = CameraDesk.STARE
		cast.pose(GUESTS[guest], guest_pose, cameras.foot(mon, still) + Vector2(cameras.balance(GUESTS[guest], guest_pose, g_wide), 0), g_wide)
	elif grey < 1.0:
		cast.pose(GUESTS[guest], guest_pose, g_pos, g_wide)
	if grey > 0.0:
		cast.home()
		box(mon.grow(2), Color(cutins.WALL, grey), 12)
		cutins.still(GUESTS[guest], cutins.STARE[guest], g_pos, g_wide, grey)
	cast.home()

	# 모니터 우측 말풍선 (홀드 예고/진행 중 빨간 경고 vs 일반 예능 드립)
	var bubble := Rect2(mon.position.x + mon.size.x * 0.54, mon.position.y + 14, mon.size.x * 0.41, 46)
	if scene == Track.CAMERA:
		cameras.monitor(play, t, mon, still, end)
		bubble = Rect2(mon.get_center().x - 74, mon.position.y + 7, 148, 42)
	# 앞 구간에 꾹이 없어도 다음 구간 첫 박이 꾹이면 미리 알린다.
	var warn_hold: bool = holding or (p.due <= 250 and next_is_down(play, t))
	if warn_hold:
		var release_soon: bool = holding and p.release_in <= play.step_ms
		var swell := 0.0 if still or release_soon else 3.0 * sin(t * TAU / 120.0)
		var bb := bubble.grow(swell)
		box(bb, MINT if release_soon else RED, 14, 2, PAPER)
		var b_txt := hold_prompt(play,t,p)
		if holding:
			# 실제로 누른 시점부터 악보의 떼는 박까지 남은 길이. 동작 줄이기에서도 유지한다.
			var bar := Rect2(bb.position.x + 14, bb.end.y - 10, bb.size.x - 28, 5)
			box(bar, NIGHT, 2)
			bar.size.x *= 1.0 - p.stretch
			if bar.size.x > 0:
				box(bar, PAPER, 2)
		on.draw_string(FONT, Vector2(bb.position.x, bb.position.y + (26 if holding else 30)), b_txt, HORIZONTAL_ALIGNMENT_CENTER, bb.size.x, CutinDesk.Cutin.fit(b_txt, bb.size.x - 16, 21), INK if release_soon else PAPER)
	else:
		var leaked: bool = end<0 and just_lost(play, t)
		if scene == Track.CUTIN and not tada:
			bubble.size.y = 54
		box(bubble, PAPER, 14, 2, RED if leaked else INK)
		if scene == Track.CUTIN and not leaked and not tada:
			var joke := I18n.chunks(CutinDesk.JOKES[group % CutinDesk.JOKES.size()] if end<0 else CutinDesk.LAST_JOKE, 2)
			for i in 2:
				on.draw_string(FONT, bubble.position + Vector2(0, 22 + 23 * i), joke[i], HORIZONTAL_ALIGNMENT_CENTER, bubble.size.x, CutinDesk.Cutin.fit(joke[i], bubble.size.x - 14, [15, 21][i]), INK)
		var line_txt: String = tr(LEAKED[scene] if leaked else GUEST_TALK[scene][guest])
		if tada:
			line_txt = tr(LAST_TALK[scene])
		on.draw_string(FONT, Vector2(bubble.position.x, bubble.position.y + 30), line_txt, HORIZONTAL_ALIGNMENT_CENTER, bubble.size.x, CutinDesk.Cutin.fit(line_txt, bubble.size.x - 16, 19), RED if leaked else INK)

	if scene == Track.CAPTION:
		captions.monitor(play, t, mon, still, items)
	elif scene == Track.CUTIN:
		cutins.monitor(play, t, mon, still, items)
	elif scene == Track.EDIT:
		edits.monitor(play, t, mon, still, items, end)
	elif scene == Track.BLEEP:
		if end>=0:
			secrets.confess(mon, end, still)
		else:
			secrets.monitor(play, t, mon, still, items)

	frame(mon.grow(15), SCREEN_FRAME, 0.22, pingpong)
	if scene == Track.BLEEP and tada and not still:
		secrets.peel(mon, end)
	if not live:
		return

	# 2. 아래쪽: 콘솔 책상 + VU 미터 + 방마다 다른 도구 + PD 손
	on.draw_rect(Rect2(0, line, size.x, 14), Color("c9a982"))
	on.draw_line(Vector2(0, line), Vector2(size.x, line), INK, 3.0)
	draw_desk(on, size, line)
	on.fling()

	var center: Vector2 = plan.center

	# 콘솔 판넬
	var deck := Rect2(26, center.y - 118, 368, 224)
	frame(deck, PANEL_FRAME, 0.27, pingpong)

	# 양쪽 VU 오디오 레벨 미터 (박자에 맞춰 통통!)
	var beat_lvl := 0.45 if still else (0.25 + 0.65 * pow(1.0 - fposmod(float(t), play.beat_ms) / play.beat_ms, 2.0))
	if holding or p.age < 150:
		beat_lvl = 0.96 if holding or p.exact else 0.68
	if tada:
		beat_lvl = 1.0 if still else 1.0-0.35*fposmod(end,1.0)
	for side in ([-1, 1] if scene not in [Track.CAPTION, Track.EDIT, Track.CAMERA] else []):   # 키보드, 필름과 카메라 레일은 판을 다 쓴다.
		var vx: float = center.x + side * 142.0 - 14.0
		var vy := center.y - 76.0
		box(Rect2(vx, vy, 28, 132), NIGHT, 9, 2)
		var lit := int(round(beat_lvl * 8.0))
		for seg in 8:
			var sy := vy + 116.0 - seg * 15.0
			var col := (RED if seg >= 6 else (GOLD if seg >= 4 else MINT)) if seg < lit else Color("3b4060")
			box(Rect2(vx + 5, sy, 18, 10), col, 4)

	# 책상 위의 도구만 움직이고 모니터, 자막과 별은 실제 판정을 따른다.
	p.swing = on.swing_depth()
	match scene:
		Track.CAPTION:
			# 마지막 시범 키가 올라오면 첫 실제 글자를 미리 보여 준다.
			var keys := items
			if not demo.is_empty() and t < at-play.step_ms:
				keys = [{"note":demo[0],"text":"3"},{"note":demo[1],"text":"2"},{"note":demo[2],"text":"1"}]
			captions.desk(play, t, p, center, line, still, keys)
		Track.CUTIN: cutins.desk(p, center)
		Track.EDIT: edits.desk(play, t, p, center, line, still)
		Track.CAMERA: cameras.desk(p, center, still)
		_: buzzer_desk(t, p, center, line, still, warn_hold)
	on.draw_set_transform(Vector2.ZERO)

	# 자막실은 키 아래 불빛과 날아가는 글자로 대신한다. 별이 키캡 글자를 가리지 않게 한다.
	if p.exact and p.age < 140 and scene != Track.CAPTION:
		var u: float = p.age/140.0
		var spot := center + Vector2(0, 54)
		if scene == Track.CUTIN:
			spot = center + Vector2(-24, 82) + (CutinDesk.DOWN.ball - CutinDesk.DOWN.foot) * CutinDesk.ZOOM
		elif scene == Track.EDIT:
			spot = center + Vector2(0, 42)
		elif scene == Track.CAMERA:
			spot = cameras.spot(center)
		on.draw_set_transform(spot,0,Vector2(1.0,0.44))
		on.draw_arc(Vector2.ZERO, (86 if scene in [Track.BLEEP, Track.CAMERA] else 46)+24*u,0,TAU,48,Color(GOLD,1-u*u),8,true)
		on.draw_set_transform(Vector2.ZERO)

	# 2박 핑퐁 앙코르 배지. 예고하는 손을 가리지 않게 콘솔 아래 테두리에 붙인다.
	if pingpong and not play.continuous:
		var badge := Rect2(130, deck.end.y - 14, 160, 28)
		box(badge, RED, 14, 3)
		on.draw_string(FONT, Vector2(badge.position.x, badge.position.y + 20), tr("STUDIO_PING_PONG"), HORIZONTAL_ALIGNMENT_CENTER, badge.size.x, CutinDesk.Cutin.fit(tr("STUDIO_PING_PONG"), badge.size.x - 16, 15), PAPER)

	# 성공 스파크
	if not still and p.age < 290 and scene != Track.CAPTION:
		var u: float = p.age / 290.0
		for j in 6:
			var a := j * PI / 3.0 + 0.25
			Cast.star(on, center + Vector2(cos(a) * (105 + 34 * u), sin(a) * (72 + 28 * u)), sin(PI * u))

# 방송이 끝나는 네 음에 칠 것들. 이미 맞힌 동작처럼 만들어 방마다 쓰던 그림을 그대로 쓴다.
func last_words(scene: int, play, end: float) -> Array:
	if scene == Track.BLEEP:
		return []
	var out := []
	var count := 4 if scene == Track.CAPTION else 3
	var last := I18n.chunks(CaptionDesk.LAST, 4) if scene == Track.CAPTION else I18n.chunks(EditDesk.LAST, 3)
	for i in count:
		# 컷인실의 해골 셋은 마지막 음부터 박자마다 웃음소리와 함께 튄다.
		var knock: float = floorf(end) if scene == Track.CUTIN and end>=Kitchen.TADA else Kitchen.KNOCKS[i]
		var at: int = play.ending_ms+roundi(knock*play.beat_ms)
		if on.reduced:
			at = play.ending_ms
		out.append({"note":{"at":at, "hit":at, "kind":"tap", "demo":true, "exact":true, "order":i}, "text":last[i]})
	return out

# 책상보는 푸딩 편과 같은 원화다. 색은 조명 셰이더가 바꾼다.
static func draw_desk(canvas: Control, size: Vector2, line: float) -> void:
	canvas.draw_texture_rect_region(preload("res://art/set.png"), Rect2(0, line + 14, size.x, size.y - line - 14), Rect2(0, 628, 941, 1044), Cast.FLOOR)

# 손가락이 닿고 떨어진 때. 자막실의 키는 손을 뗄 때 올라온다. 마지막에 누른 손가락이 떨어지면 참.
func touch(ms: int, id: int, up: bool) -> bool:
	return captions.touch(ms, id, up)

# 지금 어느 방인지. 제작실 리믹스는 구간마다 바뀐다.
func scene_at(play, t: int) -> int:
	return play.channel_of(t, on.channel) if play.is_remix or on.channel in [Track.CAPTION, Track.CUTIN, Track.EDIT, Track.CAMERA] else Track.BLEEP

# 누르는 중이면 1, 뗀 뒤나 친 뒤에는 0으로 돌아온다.
static func press_of(p: Dictionary) -> float:
	var depth := 1.0 - (smoothstep(0.0, 60.0, p.age) if p.up else smoothstep(50.0, 120.0, p.age))
	return 1.0 if p.stretch >= 0.0 else maxf(depth, p.get("swing", 0.0))

# 지금 모니터에 보여 줄 동작들. 다음 묶음을 반 박 전에 미리 보여 준다.
static func beat_notes(play, t: int) -> Array:
	return play.frame_at(t).phrase

# 꾹을 어디까지 눌렀는지. 일찍 떼면 그 시각에서 멈춘다.
func held_until(_play, up: Dictionary, t: int) -> int:
	if up.get("release_miss","") == "early":
		return mini(t, let_go.get_or_add(up.at, t))
	let_go.erase(up.at)
	return t

# 방금 놓쳤는지. 말풍선에 1초쯤 알린다.
static func just_lost(play, t: int) -> bool:
	for i in range(play.window_start(t),play.notes.size()):
		var n: Dictionary = play.notes[i]
		if n.at >= t+1000:
			break
		if not n.demo and n.at > t-1000 and lost(play,n,t):
			return true
	return false

# 판정 시간이 지났거나 일찍 떼어 놓친 동작
static func lost(play, n: Dictionary, t: int) -> bool:
	return n.hit < 0 and (t > n.at + n.window_ms or n.has("release_miss"))

# 손그림 테두리의 모서리는 그대로 두고 변만 늘린다.
func frame(rect: Rect2, art: Rect2, zoom: float, gold: bool) -> void:
	var style := panel_box
	style.region_rect = art
	style.set_texture_margin_all(128)
	style.modulate_color = GOLD.lightened(0.15) if gold else Color.WHITE
	on.draw_set_transform(rect.position, 0, Vector2.ONE * zoom)
	on.draw_style_box(style, Rect2(Vector2.ZERO, rect.size / zoom))
	on.draw_set_transform(Vector2.ZERO)

func buzzer_desk(t: int, p: Dictionary, center: Vector2, line: float, still: bool, warn_hold: bool) -> void:
	var holding: bool = p.stretch >= 0.0
	# 손끝과 버튼 윗면의 거리. 버튼은 손가락이 닿은 뒤에만 내려간다.
	var press := press_of(p)
	var reach: float = 0.0 if press > 0.0 else 18.0 + 54.0 * p.lift - 18.0 * p.contact

	# 버튼: 반 넘게 눌리면 납작한 그림으로 바꾸고, 꾹 누르는 동안에는 속에서 불이 켜진다.
	var foot := center + Vector2(0, 80)
	var art: Dictionary = (LIT if holding else DOWN) if press > 0.5 else UP
	# 두 그림 사이는 윗면 높이를 이어 튀는 느낌 없이 눌리게 한다.
	var tall: float = lerpf(UP.at.y - UP.top, DOWN.at.y - DOWN.top, press)
	var squash: float = clampf(tall / (art.at.y - art.top), 0.88, 1.1)
	# 꾹 누르는 동안 살짝 떨려 힘이 들어간 것처럼 보인다.
	var shake: float = 0.0 if still or not holding else 0.9 * sin(t * TAU / 70.0)
	on.draw_set_transform(foot, 0, Vector2(1.0, 0.16))
	on.draw_circle(Vector2(0, -14), 94.0, Color(INK, 0.14), true, -1.0, true)
	stamp(art.at, foot, BUTTON_ZOOM, 0.0, squash)
	on.draw_set_transform(Vector2.ZERO)
	var face: float = foot.y - tall * BUTTON_ZOOM

	# 누르는 동안에는 말풍선이 삐— 소리를 알리므로 버튼 글자는 비운다.
	if press <= 0.5:
		var btn_label := tr("DESK_BLEEP_BUTTON_HOLD") if warn_hold else tr("SECRET_BLEEP")
		var px := CutinDesk.Cutin.fit(btn_label, 128, 30)
		on.draw_string_outline(FONT, Vector2(0, face + 58.0), btn_label, HORIZONTAL_ALIGNMENT_CENTER, on.size.x, px, 6, INK)
		on.draw_string(FONT, Vector2(0, face + 58.0), btn_label, HORIZONTAL_ALIGNMENT_CENTER, on.size.x, px, PAPER)

	# 손끝이 버튼 윗면 조금 안쪽에 닿고, 눌린 동안 함께 내려간다.
	# 낮은 화면에서도 들어 올린 소매가 모니터 받침 선을 넘지 않게 한다.
	var tip := Vector2(center.x + shake, maxf(face + 12.0 - reach, line + 146.0))
	stamp(PUSH if press > 0.5 else READY, tip, HAND_ZOOM, 7.0 * p.lift * (1.0 - press))
	on.draw_set_transform(Vector2.ZERO)

# 원화 한 칸을 기준점에 맞춰 그린다. squash는 기준점을 둔 채 높이만 바꾼다.
func stamp(at: Vector2, to: Vector2, zoom: float, angle := 0.0, squash := 1.0, sheet: Texture2D = buzzer) -> void:
	var cell := (at / CELL).floor() * CELL
	on.draw_set_transform(to, deg_to_rad(angle), Vector2(zoom, zoom * squash))
	on.draw_texture_rect_region(sheet, Rect2(cell - at, Vector2(CELL, CELL)), Rect2(cell, Vector2(CELL, CELL)))

func box(rect: Rect2, color: Color, radius: int, border := 0, edge := INK) -> void:
	var style := flat_box
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.set_border_width_all(border)
	style.border_color = edge
	on.draw_style_box(style, rect)

func caption(mon: Rect2, text: String, px: int, color: Color, edge: Color) -> void:
	px = CutinDesk.Cutin.fit(text, 120, px)
	var at := Vector2(mon.end.x - 130.0, mon.end.y - 20.0)
	on.draw_string_outline(FONT, at, text, HORIZONTAL_ALIGNMENT_CENTER, 124.0, px, 6, edge)
	on.draw_string(FONT, at, text, HORIZONTAL_ALIGNMENT_CENTER, 124.0, px, color)

func next_is_down(play, t: int) -> bool:
	for i in range(play.window_start(t),play.notes.size()):
		var n: Dictionary = play.notes[i]
		if n.at > t+play.step_ms:
			break
		if n.at >= t - play.window_ms and n.at <= t + play.step_ms:
			return n.kind == "down"
	return false
