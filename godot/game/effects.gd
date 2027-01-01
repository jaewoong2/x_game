extends Control

# 플레이 중 타격감(파동 링·펀치 줌·햅틱), 황금시간대 피버, 실시간 시청자 댓글,
# 멘붕 컷인과 리믹스 채널 전환 노이즈를 그린다. 입력을 가로채지 않는다.
const Cutin = preload("res://game/cutin.gd")
const Hearts = preload("res://game/arcade/hearts.gd")
const Kind = Cutin.Kind
const Palette = preload("res://game/palette.gd")
const Catalog = preload("res://game/show_catalog.gd")
const Track = Catalog.Track
const FONT = Palette.FONT
const INK := Palette.INK
# 메뉴와 같은 "밤 방송국" 색만 쓴다. 강조는 산호색 하나다.
const NIGHT := Palette.NIGHT
const PAPER := Palette.LIGHT
const GOLD := Palette.GOLD
const RED := Palette.RED
const STAR := Color("eba83a")
# 컷인은 다음 예고까지 빈 때(약 0.47초)에만 나오고 그 안에 사라진다.
const DRAIN := 0.28   # 뒤쪽 배경이 흑백으로 멈춘 듯 보이는 시간
const CUT := 0.35     # 그림과 자막이 보이는 시간
const CHAT_SHOW := [
	["푸딩 탄력 미쳤다ㅋㅋ", "탱글탱글", "숟가락 장인!", "야식 땡긴다", "요리사 표정ㅋㅋ"],
	["월요일 내 모습ㅋㅋ", "커피 수혈 급함", "부장님 오신다!!", "칼퇴 기원!", "눈 번쩍ㅋㅋ"],
	["떡이 달까지!", "토끼 귀 쫑긋", "쫀득하다ㅋㅋ"],
	["박수 짝짝!", "펭귄 센터 누구야", "빙판이 들썩!"],
	["한 줄 포장요!", "칼질 리듬 최고", "김밥 막차 탄다!"],
	["채널 고정!"],
	["음향 감독님 최고", "심의 통과!", "삐 소리 완벽ㅋㅋ"],
	["자막 센스 미쳤다", "자막이 다 했다ㅋㅋ", "캡처했어요!"],
	["해골 또 나왔다ㅋㅋ", "편집 맛집", "까마귀 출연료 줘라"]]
const CHAT_FEVER := ["시청률 폭발!!", "채널 고정!!", "PD님 월급 올려줘", "오늘 방송 레전드", "실시간 1위!"]
const CHAT_OOPS := ["어어?! 방송사고ㅋㅋ", "채팅창 난리남ㅋㅋ", "카메라맨 당황ㅋㅋ", "잠시 후 재개ㅋㅋ"]

var reduced := false
var active := false
var combo := 0
var gauge_fill := 0.0
var gauge_tier := 0
var guide := false
var show_channel: int = Track.PUDDING
var punch_age := 1.0
var shake_age := 1.0
var glitch_age := 1.0
var cut_age := 1.0
var cut_kind := Kind.SKULL
var cut_level := 1
var cut_text := ""
var cut_top := 56.0      # 박자 점을 켜면 그 아래에서 시작한다
var cut_streak := 0      # 이미 컷인으로 알린 연속 실수
var big_combo := 0       # 이번 실수로 끊긴 콤보
var drain := ColorRect.new()
var osd_age := 2.0
var osd_text := ""
var encore_lives := -1   # -1이면 일반 모드, 0~3이면 무한 앙코르 서바이벌
var encore_wave := 1
var encore_bpm := 128
var wave_age := 2.0
var wave_text := ""
var slot_tint := Color(0, 0, 0, 0)
var slot_chats: Array = []
var chats: Array[Dictionary] = []
var next_chat_ms := 0
var miss_streak := 0
var chat_seq := 0
var stage_ref: Control

var pill := StyleBoxFlat.new()

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	var fade := ShaderMaterial.new()
	fade.shader = preload("res://game/drain.gdshader")
	drain.material = fade
	drain.mouse_filter = MOUSE_FILTER_IGNORE
	drain.show_behind_parent = true
	drain.hide()
	add_child(drain)

func reset(stage_node: Control, ch: int, slot := {}) -> void:
	stage_ref = stage_node
	show_channel = ch
	slot_tint = slot.get("tint", Color(0, 0, 0, 0))
	slot_chats = slot.get("chats", [])
	# 심야 편성은 출연자 위에 막을 씌우지 않고 무대 조명만 낮춘다.
	stage_ref.lighting.late = 1.0 if slot_tint.a > 0.001 else 0.0
	active = true
	combo = 0
	gauge_fill = 0.0
	gauge_tier = 0
	punch_age = 1.0
	shake_age = 1.0
	glitch_age = 1.0
	cut_age = 1.0
	cut_streak = 0
	big_combo = 0
	drain.hide()
	osd_age = 2.0
	osd_text = ""
	encore_lives = -1
	encore_wave = 1
	encore_bpm = 128
	wave_age = 2.0
	wave_text = ""
	chats.clear()
	next_chat_ms = 0
	chat_seq = 0
	miss_streak = 0
	reset_stage_transform()
	queue_redraw()

func clear() -> void:
	active = false
	combo = 0
	gauge_fill = 0.0
	gauge_tier = 0
	drain.hide()
	chats.clear()
	reset_stage_transform()
	queue_redraw()

func reset_stage_transform() -> void:
	if stage_ref:
		# 타격 줌 중심이 남으면 방송 선택으로 돌아갈 때 TV 안 무대가 밀린다.
		stage_ref.pivot_offset = Vector2.ZERO
		stage_ref.scale = Vector2.ONE
		stage_ref.position = Vector2.ZERO

func buzz(ms: int) -> void:
	if OS.has_feature("mobile"):
		Input.vibrate_handheld(ms)

# 컷인을 띄웠으면 함께 낼 소리의 이름을 돌려준다. 판정에는 관여하지 않는다.
func on_events(events: Array[Dictionary], watch: bool, quiet: bool) -> String:
	var cue := ""
	if not active or watch:
		return cue
	for ev in events:
		match ev.what:
			"hit":
				miss_streak = 0
				cut_streak = 0
				big_combo = 0
				var exact: bool = ev.why == "exact"
				if exact:
					punch_age = 0.0
					buzz(16)
				else:
					buzz(10)
			"miss", "extra":
				big_combo = maxi(big_combo,combo)
				# 한 번 빗나간 탭이 만든 두 판정은 한 번의 실수로 센다.
				if not ev.has("same"):
					miss_streak += 1
				shake_age = 0.0
				buzz(32)
				var worth := miss_streak >= 2 or big_combo >= 10 or encore_lives >= 0
				if quiet and worth and miss_streak != cut_streak:
					cut_streak = miss_streak
					cue = cut_in(ev.what if ev.what=="extra" else ev.why)
					big_combo = 0
					spawn_chat(true)
	return cue

# 틀린 정도에 맞는 그림과 자막을 고른다. 앙코르에서는 잃은 목숨 수가 해골 수다.
func cut_in(reason: String) -> String:
	cut_level = clampi(3-encore_lives if encore_lives >= 0 else miss_streak-1,1,3)
	cut_kind = Kind.SKULL
	if cut_level == 3:
		cut_text = "PD님 정신차려"
	elif cut_level == 2:
		cut_text = "또 멘붕;;"
	elif big_combo >= 20:
		cut_kind = Kind.SOUL
		cut_text = "영혼 가출"
	elif big_combo >= 10:
		cut_kind = Kind.BOLT
		cut_text = "콤보 증발!"
	elif reason == "extra":
		cut_kind = Kind.CROW
		cut_text = "갑분싸;;"
	elif reason == "early":
		cut_kind = Kind.SOUL
		cut_text = "벌써 가요?"
	else:
		cut_text = "멘붕..."
	cut_age = 0.0
	trigger_glitch()
	queue_redraw()
	return "crow" if cut_kind == Kind.CROW else "thud"

func trigger_glitch() -> void:
	if reduced:
		return
	glitch_age = 0.0

# 뒤쪽 출연자의 얼굴과 앞쪽 접점을 비켜난 자리. 방송마다 빈 벽이 다르다.
func cut_zone() -> Rect2:
	var floor_y := size.y*0.30
	match show_channel:
		Track.PUDDING: return Rect2(200,cut_top,212,floor_y-cut_top-22)
		Track.OFFICE: return Rect2(204,cut_top,208,floor_y-cut_top-22)
		Track.MOCHI: return Rect2(66,cut_top,288,size.y*0.205-cut_top)
		Track.PENGUIN: return Rect2(66,cut_top,288,size.y*0.178-cut_top)
		Track.GIMBAP: return Rect2(262,cut_top,152,size.y*0.232-cut_top)
	return Rect2()

func trigger_zap(ch: int, short_name: String) -> void:
	if ch != show_channel:
		chats.clear()
	show_channel = ch
	osd_text = "CH.0%d  %s" % [ch + 1, short_name]
	osd_age = 0.0

func set_encore(lives: int, wave: int, bpm_now: int) -> void:
	encore_lives = lives
	encore_wave = wave
	encore_bpm = bpm_now
	queue_redraw()

func trigger_wave(wave: int, bpm_now: int, rule := "") -> void:
	encore_wave = wave
	encore_bpm = bpm_now
	wave_text = "WAVE %d"%wave
	if wave<=5:
		wave_text += " · %d BPM"%bpm_now
	if not rule.is_empty():
		wave_text += " · "+rule+"!"
	wave_age = 0.0
	queue_redraw()

func spawn_chat(oops := false) -> void:
	if reduced or not chats.is_empty() or show_channel < 0 or show_channel >= CHAT_SHOW.size():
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
	chats.append({"text": text, "x": 190.0, "y": size.y - 97.0, "speed": 42.0, "oops": oops})

func sync(ms: int, current_combo: int, ch: int) -> void:
	if ch != show_channel:
		chats.clear()
	show_channel = ch
	if current_combo >= 15 and not reduced:
		queue_redraw()
	if combo != current_combo:
		var next_tier := 2 if current_combo >= 25 else (1 if current_combo >= 15 else 0)
		if next_tier > gauge_tier:
			gauge_fill = 0.0 if next_tier == 1 else 1.0
		elif current_combo == 0:
			gauge_fill = 0.0
		gauge_tier = next_tier
		combo = current_combo
		if reduced:
			gauge_fill = fever_target(combo)
		queue_redraw()
	if active and not reduced and combo >= 10 and ms >= next_chat_ms:
		spawn_chat(false)
		next_chat_ms = ms + 6500

func fever_target(c: int) -> float:
	if c <= 0:
		return 0.0
	if c < 15:
		return clampf(float(c) / 15.0, 0.0, 1.0)
	if c < 25:
		return clampf(float(c - 15) / 10.0, 0.0, 1.0)
	return 1.0

func _process(delta: float) -> void:
	if not active:
		return
	var dirty := false
	var target := fever_target(combo)
	if reduced:
		if not is_equal_approx(gauge_fill, target):
			gauge_fill = target
			dirty = true
	elif absf(gauge_fill - target) > 0.002:
		gauge_fill = lerpf(gauge_fill, target, 1.0 - exp(-15.0 * delta))
		dirty = true
	elif gauge_fill != target:
		gauge_fill = target
		dirty = true
	if combo >= 15 and not reduced:
		dirty = true
	if punch_age < 0.14:
		punch_age += delta
		dirty = true
	if shake_age < 0.18:
		shake_age += delta
		dirty = true
	if glitch_age < DRAIN:
		glitch_age += delta
		dirty = true
	drain.visible = glitch_age < DRAIN and show_channel < Catalog.CHANNELS
	if drain.visible:
		drain.position = Vector2.ZERO
		drain.size = Vector2(size.x,size.y*0.32)
		drain.material.set_shader_parameter("amount",1.0-smoothstep(DRAIN-0.08,DRAIN,glitch_age))
	if cut_age < CUT:
		cut_age += delta
		dirty = true
	if osd_age < 1.1:
		osd_age += delta
		dirty = true
	if wave_age < 1.3:
		wave_age += delta
		dirty = true
	for i in range(chats.size() - 1, -1, -1):
		chats[i].x -= chats[i].speed * delta
		dirty = true
		if chats[i].x < 70.0:
			chats.remove_at(i)
	if stage_ref and not reduced:
		stage_ref.pivot_offset = stage_ref.size * 0.5
		var s := 1.0 + (0.032 * sin(PI * clampf(punch_age / 0.11, 0.0, 1.0)) if punch_age < 0.11 else 0.0)
		stage_ref.scale = Vector2.ONE * s
		var sx := 5.5 * sin(shake_age * 70.0) * (1.0 - shake_age / 0.16) if shake_age < 0.16 else 0.0
		stage_ref.position = Vector2(sx, 0.0)
	elif stage_ref:
		reset_stage_transform()
	if dirty:
		queue_redraw()

func pill_box(bg: Color, radius: float, border := 0, border_color := Color.TRANSPARENT, lip := 0, lip_color := Color.TRANSPARENT) -> StyleBoxFlat:
	var style := pill
	style.bg_color = bg
	style.set_corner_radius_all(roundi(radius))
	style.set_border_width_all(border)
	style.border_color = border_color
	if lip > 0:
		style.border_width_bottom = maxi(border, lip)
		if border == 0:
			style.border_color = lip_color
	style.anti_aliasing = true
	style.anti_aliasing_size = 1.0
	return style

# 5콤보부터 숫자 아래에 피버까지 남은 길이를 보여 준다. 피버에서는 산호색 위에 금색이 25콤보까지 찬다.
func fever_rect() -> Rect2:
	return Rect2(36,size.y-27,64,6)

func draw_fever_gauge() -> void:
	var bar := fever_rect()
	var pulse: float = 0.0 if reduced or not stage_ref else stage_ref.beat_pulse()
	draw_style_box(pill_box(PAPER,5),bar.grow(2))
	if combo >= 15:
		draw_style_box(pill_box(RED.lightened(0.2*pulse),3),bar)
	var wide := bar.size.x*clampf(gauge_fill,0,1)
	if wide >= 6:
		draw_style_box(pill_box(STAR.lightened(0.25*pulse if combo>=25 else 0.0),3),Rect2(bar.position,Vector2(wide,bar.size.y)))

func _draw() -> void:
	if not active:
		return
	var cx := size.x * 0.5

	if combo >= 5:
		draw_fever_gauge()
	for c in chats:
		# 댓글을 하단 가운데로 한정해 동물과 판정 글자를 가리지 않는다.
		var alpha := smoothstep(70,105,c.x)*(1.0-smoothstep(160,190,c.x))
		if alpha>0:
			var pos := Vector2(c.x,c.y+16)
			var px := 15
			if show_channel>=Catalog.CHANNELS and stage_ref:
				# 제작실 댓글은 모니터 아래, 손목 왼쪽에 둔다. 이동하는 것은 투명도뿐이다.
				var plan: Dictionary = stage_ref.studio_cast.layout(size,stage_ref.play,true)
				pos = Vector2(22,plan.line+42)
				px = Cutin.fit(c.text,130,px)
			subtitle(pos,c.text,px,INK if c.oops else NIGHT,0.92*alpha,HORIZONTAL_ALIGNMENT_LEFT,stage_ref.lighting.dark())

	# 리믹스에서 방송이 바뀌면 빛의 고리는 lighting.gd가 퍼뜨리고 여기서는 이름만 적는다.
	if osd_age < 1.1 and not osd_text.is_empty() and cut_age >= CUT:
		var oa := 1.0 - smoothstep(0.75, 1.1, osd_age)
		if show_channel >= Catalog.CHANNELS:
			# 연속 제작실에서는 박자 원을 비우고 차례 표시가 있던 자리를 쓴다.
			if stage_ref and stage_ref.play.continuous:
				if stage_ref.play.watch:
					subtitle(Vector2(24,size.y-76),osd_text,16,NIGHT,oa)
				else:
					subtitle(Vector2(cx,36),osd_text,16,NIGHT,oa,HORIZONTAL_ALIGNMENT_CENTER,true)
			else:
				subtitle(Vector2(cx,size.y-76),osd_text,16,NIGHT,oa,HORIZONTAL_ALIGNMENT_CENTER)
		else:
			subtitle(Vector2(size.x-20,77),osd_text,16,NIGHT,oa,HORIZONTAL_ALIGNMENT_RIGHT,stage_ref.lighting.dark())

	if encore_lives >= 0:
		for j in 3:
			Hearts.stamp(self,Rect2(18+j*20,59,24,24),j<encore_lives)
		subtitle(Vector2(88,77),"W%d"%encore_wave,16,NIGHT)
	if wave_age < 1.3 and not wave_text.is_empty():
		var wa := 1.0 - smoothstep(0.85,1.3,wave_age)
		subtitle(Vector2(cx,108),wave_text,Cutin.fit(wave_text,380,20),INK,wa,HORIZONTAL_ALIGNMENT_CENTER,stage_ref.lighting.dark())

	if cut_age < CUT:
		draw_cut(cut_zone())

# 도장처럼 크게 나타나 제자리에 찍힌다. 동작 줄이기에서는 크기를 바꾸지 않고 밝기만 바꾼다.
func draw_cut(zone: Rect2) -> void:
	if zone.size.y < 40:
		return
	var alpha := 1.0-smoothstep(CUT-0.07,CUT,cut_age)
	var slam := 0.0
	if reduced:
		alpha *= smoothstep(0.0,0.07,cut_age)
	else:
		slam = 1.0-smoothstep(0.0,0.06,cut_age)
	var tilt := 0.0 if reduced else -3.0
	# 낮고 넓은 벽에서는 그림과 자막을 옆으로, 나머지에서는 위아래로 놓는다.
	var wide := zone.size.x > zone.size.y*2.0
	var ribbon := minf(zone.size.x*(0.54 if wide else 0.96),176.0)
	var strip := ribbon*Cutin.RIBBON.size.y/Cutin.RIBBON.size.x
	var tall := minf(zone.size.y if wide else zone.size.y-strip*0.72,96.0)
	if cut_level >= 3 or (wide and cut_level >= 2):
		tall = minf(tall,(zone.size.x*(0.46 if wide else 0.94))/2.05)
	var art := zone.position+Vector2(zone.size.x*0.5,tall*0.5)
	var words := zone.position+Vector2(zone.size.x*0.5,tall+strip*0.22)
	if wide:
		art = zone.position+Vector2(zone.size.x*0.23,zone.size.y*0.5)
		words = zone.position+Vector2(zone.size.x-ribbon*0.5,zone.size.y*0.56)
	if cut_kind == Kind.SKULL:
		Cutin.pile(self,art,tall*(1.0+0.35*slam),cut_level,alpha)
	else:
		Cutin.draw(self,cut_kind,art,tall*(1.0+0.35*slam),tilt,alpha)
	Cutin.ribbon(self,cut_text,words,ribbon*(1.0+0.18*slam),21,tilt,alpha)
	if cut_level >= 2:
		# 자막 글자와 겹치지 않게 리본 오른쪽 위 모서리에 붙인다.
		Cutin.badge(self,cut_level,Vector2(minf(words.x+ribbon*0.38,size.x-34),words.y-strip*0.62),24,alpha)

func subtitle(at: Vector2, text: String, px: int, color: Color, alpha := 1.0, align := HORIZONTAL_ALIGNMENT_LEFT, dark := false) -> void:
	if align!=HORIZONTAL_ALIGNMENT_LEFT:
		var width := FONT.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
		at.x -= width if align==HORIZONTAL_ALIGNMENT_RIGHT else width*0.5
	draw_string_outline(FONT,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,4,Color(NIGHT if dark else PAPER,alpha))
	draw_string(FONT,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,Color(PAPER if dark else color,alpha))
