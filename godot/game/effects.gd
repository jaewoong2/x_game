extends Control

# 플레이 중 타격감(파동 링·펀치 줌·햅틱), 황금시간대 피버, 실시간 시청자 댓글,
# 방송사고 컬러바와 리믹스 채널 전환 노이즈를 그린다. 입력을 가로채지 않는다.
const FONT = preload("res://art/Jua-Regular.ttf")
const INK := Color("492828")
# 메뉴와 같은 "밤 방송국" 색만 쓴다. 강조는 산호색 하나다.
const NIGHT := Color("2b2f4a")
const PAPER := Color("fff8ea")
const GOLD := Color("f3c77b")
const RED := Color("e2674e")
# 방송사고 화면의 컬러바. 방송 신호로 알아볼 만큼만 색을 남긴다.
const BARS := [
	Color("ece4d2"), Color("e3c878"), Color("8fbfc4"), Color("93b98a"),
	Color("b58fb4"), Color("d0705c"), Color("5a6796")]
const CHAT_SHOW := [
	["푸딩 탄력 미쳤다ㅋㅋ", "탱글탱글", "숟가락 장인!", "야식 땡긴다", "요리사 표정ㅋㅋ"],
	["월요일 내 모습ㅋㅋ", "커피 수혈 급함", "부장님 오신다!!", "칼퇴 기원!", "눈 번쩍ㅋㅋ"]]
const CHAT_FEVER := ["시청률 폭발!!", "채널 고정!!", "PD님 월급 올려줘", "오늘 방송 레전드", "실시간 1위!"]
const CHAT_OOPS := ["어어?! 방송사고ㅋㅋ", "PD님 정신차려!!", "카메라맨 당황ㅋㅋ", "잠시 후 재개ㅋㅋ"]

var reduced := false
var active := false
var now_ms := 0
var beat_ms := 500.0
var combo := 0
var show_channel := 0
var punch_age := 1.0
var shake_age := 1.0
var glitch_age := 1.0
var zap_age := 1.0
var osd_age := 2.0
var osd_text := ""
var encore_lives := -1   # -1이면 일반 모드, 0~3이면 무한 앙코르 서바이벌
var encore_wave := 1
var encore_bpm := 128
var wave_age := 2.0
var wave_text := ""
var slot_tint := Color(0, 0, 0, 0)
var slot_chats: Array = []
var rings: Array[Dictionary] = []
var chats: Array[Dictionary] = []
var next_chat_ms := 0
var miss_streak := 0
var chat_seq := 0
var stage_ref: Control

func _ready():
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true

func reset(stage_node: Control, ch: int, beat := 500.0, slot := {}):
	stage_ref = stage_node
	show_channel = ch
	beat_ms = beat
	slot_tint = slot.get("tint", Color(0, 0, 0, 0))
	slot_chats = slot.get("chats", [])
	active = true
	now_ms = 0
	combo = 0
	punch_age = 1.0
	shake_age = 1.0
	glitch_age = 1.0
	zap_age = 1.0
	osd_age = 2.0
	osd_text = ""
	encore_lives = -1
	encore_wave = 1
	encore_bpm = 128
	wave_age = 2.0
	wave_text = ""
	rings.clear()
	chats.clear()
	next_chat_ms = 0
	miss_streak = 0
	reset_stage_transform()
	queue_redraw()

func clear():
	active = false
	rings.clear()
	chats.clear()
	reset_stage_transform()
	queue_redraw()

func reset_stage_transform():
	if stage_ref:
		# 타격 줌 중심이 남으면 방송 선택으로 돌아갈 때 TV 안 무대가 밀린다.
		stage_ref.pivot_offset = Vector2.ZERO
		stage_ref.scale = Vector2.ONE
		stage_ref.position = Vector2.ZERO

func buzz(ms: int):
	if OS.has_feature("mobile"):
		Input.vibrate_handheld(ms)

func on_events(events: Array[Dictionary], watch: bool, quiet: bool):
	if not active or watch:
		return
	for ev in events:
		match ev.what:
			"hit":
				miss_streak = 0
				var exact: bool = ev.why == "exact"
				if exact:
					punch_age = 0.0
					rings.append({"age": 0.0, "color": GOLD})
					buzz(16)
				else:
					buzz(10)
			"miss", "extra":
				var broke_big := combo >= 10
				miss_streak += 1
				shake_age = 0.0
				buzz(32)
				if quiet and (miss_streak >= 2 or broke_big):
					trigger_glitch()
					spawn_chat(true)

func trigger_glitch():
	if reduced:
		return
	glitch_age = 0.0

func trigger_zap(ch: int, short_name: String):
	show_channel = ch
	osd_text = "CH.0%d  %s" % [ch + 1, short_name]
	osd_age = 0.0
	if not reduced:
		zap_age = 0.0

func set_encore(lives: int, wave: int, bpm_now: int):
	encore_lives = lives
	encore_wave = wave
	encore_bpm = bpm_now
	queue_redraw()

func trigger_wave(wave: int, bpm_now: int):
	encore_wave = wave
	encore_bpm = bpm_now
	wave_text = "WAVE %d · %d BPM!" % [wave, bpm_now]
	wave_age = 0.0
	queue_redraw()

func spawn_chat(oops := false):
	if reduced or not chats.is_empty() or show_channel not in [0,1]:
		return
	var pool: Array = CHAT_SHOW[show_channel]
	if oops:
		pool = CHAT_OOPS
	elif not slot_chats.is_empty() and chat_seq % 3 == 2:
		pool = slot_chats
	elif combo >= 20 and chat_seq % 2 == 0:
		pool = CHAT_FEVER
	var text: String = pool[chat_seq % pool.size()]
	chat_seq += 1
	chats.append({"text": text, "x": size.x + 12.0, "y": size.y * 0.335, "speed": 135.0, "oops": oops})

func sync(ms: int, current_combo: int, ch: int):
	now_ms = ms
	combo = current_combo
	show_channel = ch
	if ch not in [0,1]:
		chats.clear()
		return
	if active and not reduced and combo >= 10 and ms >= next_chat_ms:
		spawn_chat(false)
		next_chat_ms = ms + 6500

func _process(delta: float):
	if not active:
		return
	var dirty := false
	if punch_age < 0.14:
		punch_age += delta
		dirty = true
	if shake_age < 0.18:
		shake_age += delta
		dirty = true
	if glitch_age < 0.24:
		glitch_age += delta
		dirty = true
	if zap_age < 0.22:
		zap_age += delta
		dirty = true
	if osd_age < 1.1:
		osd_age += delta
		dirty = true
	if wave_age < 1.3:
		wave_age += delta
		dirty = true
	for i in range(rings.size() - 1, -1, -1):
		rings[i].age += delta
		dirty = true
		if rings[i].age >= 0.28:
			rings.remove_at(i)
	for i in range(chats.size() - 1, -1, -1):
		chats[i].x -= chats[i].speed * delta
		dirty = true
		if chats[i].x < -220.0:
			chats.remove_at(i)
	if stage_ref and not reduced:
		stage_ref.pivot_offset = stage_ref.size * 0.5
		var s := 1.0 + (0.032 * sin(PI * clampf(punch_age / 0.11, 0.0, 1.0)) if punch_age < 0.11 else 0.0)
		stage_ref.scale = Vector2.ONE * s
		var sx := 5.5 * sin(shake_age * 70.0) * (1.0 - shake_age / 0.16) if shake_age < 0.16 else 0.0
		stage_ref.position = Vector2(sx, 0.0)
	elif stage_ref:
		reset_stage_transform()
	if combo >= 15 and not reduced:
		dirty = true
	if dirty:
		queue_redraw()

func _draw():
	if not active:
		return
	var cx := size.x * 0.5

	# 0. 심야 편성 배경 밤하늘 톤 (앞쪽 동작은 가리지 않고 배경 32%만 은은하게)
	if slot_tint.a > 0.001:
		draw_rect(Rect2(0, 0, size.x, size.y * 0.32), slot_tint)

	# 1. 황금시간대 피버 테두리 (15콤보~)
	if combo >= 15:
		var prime := combo >= 25
		var phase := fposmod(float(now_ms), beat_ms) / beat_ms
		var pulse := 0.5 if reduced else pow(1.0 - phase, 2.0)
		var border_col := (GOLD if prime else RED)
		var alpha := 0.24 + 0.36 * pulse
		var w := 6.0 if prime else 4.0
		draw_rect(Rect2(w * 0.5, w * 0.5, size.x - w, size.y - w), Color(border_col, alpha), false, w)

	# 2. 실시간 시청자 댓글 티커
	for c in chats:
		var tw := FONT.get_string_size(c.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		var rect := Rect2(c.x, c.y, tw + 20.0, 22.0)
		plate(rect, Color(RED, 0.9) if c.oops else Color(NIGHT, 0.7))
		draw_string(FONT, Vector2(c.x + 10.0, c.y + 16.0), c.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, PAPER)

	# 3. 정확 타격 황금 파동 링
	if not reduced:
		for ring in rings:
			var u: float = clampf(ring.age / 0.28, 0.0, 1.0)
			var r := lerpf(28.0, 112.0, 1.0 - pow(1.0 - u, 2.0))
			draw_arc(Vector2(cx, size.y * 0.5), r, 0.0, TAU, 36, Color(ring.color, (1.0 - u) * 0.78), 5.0 * (1.0 - u) + 1.5, true)

	# 5. 리믹스 채널 전환 TV 노이즈 + 채널 OSD
	if zap_age < 0.22 and not reduced:
		var zu := 1.0 - zap_age / 0.22
		for row in 4:
			var ry := size.y-112.0+row*28.0
			var bright := 0.25 + 0.55 * fposmod(sin(row * 17.3 + zap_age * 120.0) * 437.5, 1.0)
			draw_rect(Rect2(0, ry, size.x, 28.0), Color(bright, bright, bright, zu * 0.55))
	if osd_age < 1.1 and not osd_text.is_empty():
		var oa := 1.0 - smoothstep(0.75, 1.1, osd_age)
		var box := Rect2(size.x - 122.0, 64.0, 110.0, 26.0)
		plate(box, Color(NIGHT, 0.9 * oa))
		draw_string(FONT, Vector2(box.position.x + 8.0, box.position.y + 18.0), osd_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(GOLD, oa))

	# 5-3. 무한 앙코르 생명(방송 송출 3칸) & 웨이브 상승 배너
	if encore_lives >= 0:
		var lbox := Rect2(12.0, 62.0, 108.0, 26.0)
		plate(lbox, Color(NIGHT, 0.9))
		for j in 3:
			var alive := j < encore_lives
			draw_circle(Vector2(lbox.position.x + 16.0 + j * 16.0, lbox.position.y + 13.0), 5.0, RED if alive else Color("545873"), true, -1, true)
		draw_string(FONT, Vector2(lbox.position.x + 60.0, lbox.position.y + 18.0), "W%d"%encore_wave, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, GOLD)
	if wave_age < 1.3 and not wave_text.is_empty():
		var wa := 1.0 - smoothstep(0.85, 1.3, wave_age)
		var wbox := Rect2(cx - 98.0, size.y * 0.33, 196.0, 34.0)
		plate(wbox, Color(RED, 0.95 * wa))
		draw_string(FONT, Vector2(0.0, wbox.position.y + 24.0), wave_text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 18, Color(PAPER, wa))

	# 6. 방송사고 TV 컬러바 (초단기 0.24초)
	if glitch_age < 0.24 and not reduced and show_channel!=6:
		var gu := 1.0 - glitch_age / 0.24
		var bw := size.x / BARS.size()
		for i in BARS.size():
			draw_rect(Rect2(i * bw, 0, bw + 1.0, size.y * 0.32), Color(BARS[i], gu * 0.72))
		var banner := Rect2(cx - 88.0, size.y * 0.14, 176.0, 38.0)
		plate(banner, Color(RED, 0.95 * gu))
		draw_string(FONT, Vector2(0, banner.position.y + 27.0), "방송사고!!", HORIZONTAL_ALIGNMENT_CENTER, size.x, 22, Color(PAPER, gu))

# 테두리 없이 모서리만 둥근 바탕
func plate(rect: Rect2, color: Color):
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(roundi(minf(rect.size.y * 0.5, 12.0)))
	draw_style_box(style, rect)
