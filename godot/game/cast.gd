extends RefCounted

const Content = preload("res://game/show_content.gd")
const Track = preload("res://game/show_catalog.gd").Track

# 야구, 찹쌀떡, 펭귄, 김밥 편을 자세별 원화로 그린다. 좌표는 웹 시안의 420×468 화면을 따른다.
const Kitchen = preload("res://game/kitchen.gd")
const LINE := Color("4b2928")
const SWEAT = preload("res://art/chef.png")
var ears: Texture2D
var content := Content.new()

class Sheet:
	var path: String
	var boxes: Array
	var feet: Array
	var tex: Texture2D:
		get:
			if not tex:
				tex = load(path)
			return tex

	func _init(name: String, regions: Array, pivots: Array) -> void:
		path = Content.pose(name)
		boxes = regions
		feet = pivots

const ICONS = preload("res://art/tv/icons.png")
# 조명을 받는 배경의 표시색. lighting.gdshader가 읽고 화면에는 원화 색으로 나온다.
const WALL := Color(0,0,1)
const FLOOR := Color(0,1,0)
const LEDGE := Color(0,1,1)
enum Cue { REST, READY, BEAT, HOLD_READY, HOLD, RELEASE_READY, RELEASE }
# 방송별 배경과 벽, 앞턱이 끝나는 y.
var scenery: Texture2D
var marks := [530,628]
var lines := {}
var poses := {}
var on: Control
var frame := Transform2D.IDENTITY

func _init(canvas: Control) -> void:
	on = canvas
	lines = read("res://art/sets/lines.json")
	var boxes := read("res://art/poses/boxes.json")
	var feet := read("res://art/poses/feet.json")
	for name in feet:
		poses[name] = Sheet.new(name, boxes[name], feet[name])

static func read(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))

func prepare(track: int, live: bool, rotating: bool) -> void:
	content.prepare(track,live,rotating)
	scenery = null
	ears = content.textures.get(Content.EARS)
	for sheet in poses.values():
		sheet.tex = content.textures.get(sheet.path)

func use(channel: int) -> void:
	var path := Content.room(channel)
	if channel != Track.PUDDING and not content.textures.has(path):
		prepare(channel,false,false)
	scenery = content.textures.get(path)
	marks = lines.get(str(channel),marks)

func place(at: Vector2, angle := 0.0, zoom := Vector2.ONE) -> void:
	on.draw_set_transform_matrix(frame*Transform2D(deg_to_rad(angle),zoom,0,at))

# 바닥과 관객은 화면 좌표로 그리므로 소품에 쓴 위치와 회전을 되돌린다.
func home() -> void:
	frame = Transform2D.IDENTITY
	place(Vector2.ZERO)

func shadow(at: Vector2, half: Vector2, alpha := 0.16) -> void:
	place(at,0,Vector2(1,half.y/half.x))
	on.draw_circle(Vector2.ZERO,half.x,Color(LINE,alpha),true,-1,true)

# 자세별 원화를 발(또는 책상·도마) 중심에 맞춰 그린다. 밑변 폭이 같아지도록 크기를 맞춘다.
func pose(name: String, i: int, at: Vector2, width: float, angle := 0.0, squash := Vector2.ONE, alpha := 1.0, grey := false) -> void:
	var box: Array = poses[name].boxes[i]
	var foot: Array = poses[name].feet[i]
	var k: float = width/foot[2]
	place(at,angle,squash)
	on.draw_texture_rect_region(poses[name].tex,Rect2((box[0]-foot[0])*k,(box[1]-foot[1])*k,box[2]*k,box[3]*k),
		Rect2(box[0],box[1],box[2],box[3]),Color(1,0 if grey else 1,1,alpha))

# 원화의 가운데를 기준으로 돌리며 그린다.
func sprite(name: String, i: int, at: Vector2, width: float, angle := 0.0, alpha := 1.0) -> void:
	var box: Array = poses[name].boxes[i]
	var dim := Vector2(width,width*box[3]/box[2])
	place(at,angle)
	on.draw_texture_rect_region(poses[name].tex,Rect2(-dim/2,dim),Rect2(box[0],box[1],box[2],box[3]),Color(1,1,1,alpha))

# 벨트와 산더미에 쓰는 작은 김밥. 입체로 그린 조각이라 돌리지 않고 까딱인다.
func bite(at: Vector2, angle: float, zoom: float, alpha := 1.0) -> void:
	sprite("gimbap",3,at,120*zoom,7*sin(deg_to_rad(angle)*2),alpha)

# 맞히면 3(성공)에서 4(여운)로, 다음 음이 다가오면 1(예고)에서 2(접점)로, 놓치면 5(실패)로 바뀐다.
static func pose_at(p: Dictionary) -> int:
	if p.age < 120:
		return 3
	if p.miss > 0.25:
		return 5
	if p.due <= 80:
		return 2
	if p.due <= 235:
		return 1
	return 4 if p.age < 400 else 0

static func ease_to(x: float) -> float:
	return (1-cos(PI*clampf(x,0,1)))/2

# 맞힌 직후 눌렸다가 반대로 튀고 0.39초 안에 멈춘다.
const BOUNCE_KEYS := [[0,0],[70,1],[160,-0.48],[240,0.19],[320,-0.07],[390,0]]

static func bounce(age: float) -> float:
	if age < 0 or age > 390:
		return 0
	var keys := BOUNCE_KEYS
	for i in range(1,keys.size()):
		if age <= keys[i][0]:
			return lerpf(keys[i-1][1],keys[i][1],ease_to((age-keys[i-1][0])/float(keys[i][0]-keys[i-1][0])))
	return 0

# 판정 범위가 끝난 뒤 0.25초 동안만 실패 자세를 보여 준다.
static func miss_at(late: int) -> float:
	return smoothstep(120,165,late)*(1-smoothstep(290,370,late))

# 뒤쪽 출연자는 입력 성공과 무관하게 예정 시각을 짚는다. 연타는 직전 접촉부터 보여 준다.
static func cue_at(play, t: int, background := false, demo := []) -> int:
	# 뒤쪽 출연자가 먼저 일어서고, 주인공은 반 박 뒤부터 움직인다.
	var lead: float = play.beat_ms if background and play.continuous else play.step_ms
	var channel: int = play.channel_of(t)
	var notes: Array = play.notes if demo.is_empty() else demo
	for i in range(play.window_start(t) if demo.is_empty() else 0, notes.size()):
		var n: Dictionary = notes[i]
		var left: int = n.at-t
		if left > roundi(lead) and n.kind != "up":
			break
		if left <= -play.step_ms*0.44 or n.get("ch",channel) != channel:
			continue
		if n.kind == "up":
			if left <= 0:
				return Cue.RELEASE
			return Cue.RELEASE_READY if left <= play.step_ms else Cue.HOLD
		if left <= 0:
			return Cue.HOLD if n.kind == "down" else Cue.BEAT
		return Cue.HOLD_READY if n.kind=="down" else Cue.READY
	return Cue.REST

# 양옆 출연자는 준비 동작을 따라 하지 않고, 누르고 떼는 순간에만 가운데 출연자와 함께 움직인다.
static func aside(cue: int) -> int:
	match cue:
		Cue.READY, Cue.HOLD_READY: return Cue.REST
		Cue.RELEASE_READY: return Cue.HOLD
	return cue

# 칼박은 누른 순간부터 42ms 동안 접점 자세를 고정한다. 110ms에 원래 반동과 합류한다.
# 다음 예고, 홀드 길이, 배경 출연자, 효과의 수명은 항상 실제 시각을 쓴다.
const HOLD_MS := 42

static func pose_age(age: int, exact: bool) -> int:
	if not exact or age >= 110:
		return age
	return roundi(lerpf(60,110,clampf((age-HOLD_MS)/float(110-HOLD_MS),0,1)))

# 다음 입력의 예고(lift, contact)와 이미 맞힌 동작의 반동(w)을 따로 계산한다.
static func motion(play, t: int, still := false, demo := []) -> Dictionary:
	var lift := 0.0
	var contact := 0.0
	var miss := 0.0
	var stretch := -1.0
	var release_in := 9999
	var last := -10000
	var index := -1
	var due := 999
	var channel: int = play.channel_of(t)
	var notes: Array = play.notes if demo.is_empty() else demo
	for i in range(play.window_start(t) if demo.is_empty() else 0, notes.size()):
		var n = notes[i]
		var dt: int = t-n.at
		if dt < -play.step_ms:
			break
		if n.get("ch",channel) != channel:
			continue
		if n.hit >= 0 and n.hit <= t:
			last = n.hit
			index = i
			if n.kind == "down" and (n.demo or play.watch or play.active == i):
				var end = notes[i+1]
				if t < (end.hit if end.hit >= 0 else end.at+maxi(120,end.get("window_ms",120))):
					release_in = end.at - t
					stretch = clampf(float(t-n.hit)/(end.at-n.hit),0,1)
			continue
		# 떼기는 범위가 넓으므로 그만큼 늦게 실패 자세를 보인다.
		miss = maxf(miss,miss_at(dt-maxi(0,n.get("window_ms",120)-120)))
		if n.kind == "up":
			continue
		if dt <= 120:
			due = mini(due,-dt)
		if dt < 0:
			var phase: float = 1.0+dt/play.step_ms
			lift = sin(PI*phase)
			contact = maxf(contact,ease_to((phase-0.45)/0.55))
		elif dt < 175:
			contact = maxf(contact,1-ease_to(dt/175.0))
	var age := t-last
	var exact: bool = not still and index >= 0 and notes[index].get("exact",false)
	var held := pose_age(age,exact)
	var w := 0.0
	var tight := false
	if index >= 0:
		if notes[index].kind != "up":
			contact = maxf(contact,1-ease_to(age/175.0))
		# 반 박 뒤에 다음 동작이 이어지면 반동을 줄여 예고와 섞이지 않게 한다.
		tight = index+1 < notes.size() and notes[index+1].at-notes[index].at <= 250
		w = bounce(held)*(0.61 if tight else 1.0)
	return {"age":age,"held":held,"exact":exact,"w":w,"lift":lift,"contact":contact,"miss":miss,"stretch":stretch,"release_in":release_in,"due":due,"tight":tight,"end":-1.0,
		"up":index >= 0 and notes[index].kind == "up","pressed":age < 145}

# 방송이 끝나는 네 음에 출연자가 치던 동작을 그대로 한 번씩 더 한다. 판정과는 관계가 없다.
# 마지막 음은 한 박을 쉬는 동안 더 크게 준비한다. end는 끝나기 시작한 뒤의 박자다.
static func closing(play, beats: float, still: bool) -> Dictionary:
	var knocks: Array = Kitchen.KNOCKS
	var last := 0
	while last+1<knocks.size() and knocks[last+1]<=beats:
		last += 1
	var age := roundi((beats-knocks[last])*play.beat_ms)
	var due := 999
	var lift := 0.0
	var contact := 0.0 if still else 1-ease_to(age/175.0)
	var cue := Cue.BEAT if age<play.step_ms*0.44 else Cue.REST
	if last+1<knocks.size():
		due = roundi((knocks[last+1]-beats)*play.beat_ms)
		var ready: float = play.step_ms*(1.6 if last==2 else 1.0)
		if due<=ready:
			var phase := 1-due/ready
			lift = sin(PI*phase)
			contact = maxf(contact,ease_to((phase-0.45)/0.55))
			if cue==Cue.REST:
				cue = Cue.READY
	var exact := last==3 and not still
	var held := pose_age(age,exact)
	return {"age":age,"held":held,"exact":exact,"w":bounce(held),"lift":lift,"contact":contact,"miss":0.0,"stretch":-1.0,"release_in":9999,
		"due":due,"tight":false,"up":false,"pressed":age<145,"end":beats,"cue":cue}

# 2막 변주는 박자표의 쉼과 접촉만 읽는다. 시범과 내 차례 모두 같은 동작이다.
static func twist(play, t: int, channel: int, still: bool) -> float:
	var g: int = play.group_of(t)
	if play.is_remix or g<4 or g>=12:
		return 0.0
	var slot: float = play.local_ms(t)/play.step_ms
	var pattern: String = play.patterns[g]
	match channel:
		Track.OFFICE:
			# 고개를 들고 버티는 가짜 졸음. 첫 박과 다음 준비 사이에 눈만 감는다.
			if not still and pattern.begins_with("04") and slot>=1.45 and slot<2.55:
				return 1.0
		Track.GIMBAP:
			# 칼을 눕히는 동안에도 마지막 반 박은 다음 칼질을 위해 비운다.
			if pattern=="0126":
				if still:
					return float(slot>=3.15 and slot<4.95)
				return smoothstep(3.15,3.6,slot)*(1.0-smoothstep(4.5,4.95,slot))
	return 0.0

# 왼쪽 두 마리는 미리, 오른쪽 두 마리는 뒤따라 박수 친다.
static func relay(play, t: int) -> Array[float]:
	var hops: Array[float] = []
	for i in 5:
		var shifted: float = t-(i-2)*play.step_ms*0.32
		var hop := 0.0
		for j in range(play.window_start(t), play.notes.size()):
			var n: Dictionary = play.notes[j]
			if n.at>shifted+75:
				break
			hop = maxf(hop,1.0-smoothstep(15,75,absf(shifted-n.at)))
		hops.append(hop)
	return hops

func draw(channel: int, play, t: int, live: bool, still: bool) -> void:
	var size: Vector2 = on.size
	var line := size.y*0.32
	room_art(on,scenery,line,marks)
	var demo: Array = on.demo_notes()
	var cue := cue_at(play,t,false,demo)
	var p := motion(play,t,still,demo)
	var group: int = play.group_of(t)
	var until_end: float = play.bar_starts[group]+play.bar_spans[group]-t if group>=0 else INF
	var cheer := 0.0
	if not still and group>=0 and until_end<play.step_ms and cue==Cue.REST:
		cheer = 1-until_end/play.step_ms
	if on.closing():
		p = closing(play,on.end_beats(),still)
		cue = p.cue
		if p.end>=Kitchen.TADA:
			# 뒤쪽 출연자도 박자마다 함께 뛴다.
			cue = Cue.REST
			cheer = 0.0 if still else fposmod(p.end-Kitchen.TADA,1.0)
	var guiding: bool = live and play.continuous and t < play.ending_ms
	var wave: bool = not guiding and live and channel==Track.PENGUIN and not play.is_remix and not still and group>=4 and group<12
	var back_cue := cue_at(play,t,true,demo) if guiding else cue
	var pulse: float = on.beat_pulse() if guiding and not still else 0.0
	backdrop(channel,0.0 if still else t/1000.0,line,back_cue,0.0 if guiding else cheer,
		0 if guiding else on.reaction(cue),relay(play,t) if wave else [],guiding,pulse,t/1000.0)
	if guiding:
		var amount: float = on.guide_cover()
		if amount>0:
			frame = backdrop_frame(line)
			cover_guide(channel,amount)
			home()
	p.twist = twist(play,t,channel,still) if live else 0.0
	# 긴 보고서처럼 바닥선을 넘는 배경 소품은 앞턱과 바닥 뒤로 보낸다.
	room_front(on,scenery,line,marks)
	on.fling()
	frame = stage_frame(size,channel,live)
	p.cue = cue
	p.swing_age = on.swing_age()
	if not still and p.age < 340:
		sparks(p.age/340.0,p.exact)
	match channel:
		Track.OFFICE: baseball(p,play,t,still)
		Track.MOCHI: rice(p,0 if still else t)
		Track.PENGUIN: gym(p,0 if still else t)
		Track.GIMBAP: factory(p,play,t,still)
	home()

# 앞쪽 주인공이 서는 자리. 조명과 출렁임도 같은 자리를 쓴다.
static func stage_frame(size: Vector2, _channel: int, live: bool) -> Transform2D:
	var line := size.y*0.32
	var room := size.y-line-(90 if live else 14)
	var k := minf(468,room*1.25)/468
	var middle := 468*0.57
	return Transform2D(0,Vector2(k,k),0,Vector2(210-210*k,line+room*0.5-middle*k))

# 벽의 아래 끝을 바닥선에 맞춘다. 벽 위가 모자라면 맨 윗줄의 색을 이어 채우고, 남은 아래쪽은 바닥으로 채운다.
# marks는 그림 원본에서 벽이 끝나는 y와 앞턱이 끝나는 y다. 앞턱은 원본 비율을 지킨다.
static func room_art(canvas: Control, tex: Texture2D, line: float, marks: Array) -> void:
	var wide := float(tex.get_width())
	var wall := minf(1,line/145)
	var tall: float = marks[0]*420/wide*wall
	var spare := line-tall
	if spare > 0:
		canvas.draw_texture_rect_region(tex,Rect2(0,0,420,spare+1),Rect2(0,1,wide,2),WALL)
	canvas.draw_texture_rect_region(tex,Rect2(0,spare,420,tall),Rect2(0,0,wide,marks[0]),WALL)

static func room_front(canvas: Control, tex: Texture2D, line: float, marks: Array) -> void:
	var wide := float(tex.get_width())
	var table: float = line+(marks[1]-marks[0])*420/wide*minf(1,line/145)
	canvas.draw_texture_rect_region(tex,Rect2(0,line,420,table-line),Rect2(0,marks[0],wide,marks[1]-marks[0]),LEDGE)
	canvas.draw_texture_rect_region(tex,Rect2(0,table-1,420,canvas.size.y-table+1),Rect2(0,marks[1],wide,tex.get_height()-marks[1]),FLOOR)

static func backdrop_frame(line: float) -> Transform2D:
	var k := clampf(line/208,0.72,1.0)
	return Transform2D(0,Vector2(k,k),0,Vector2(210-210*k,line-208*k))

# 무대와 양옆에서 같은 무늬를 같은 방향으로 흘린다. 김밥과 집게는 무대에서만 그린다.
func draw_belt(canvas: Control, seconds: float, left := -INF, right := INF) -> void:
	var tex: Texture2D = poses["props"].tex
	for j in 9:
		var x := fposmod(j*88+seconds*40,792)-190
		var start := maxf(x,left)
		var end := minf(x+88.5,right)
		if end<=start:
			continue
		var source := Rect2(1167+(start-x)*204/88.5,707,(end-start)*204/88.5,144)
		canvas.draw_texture_rect_region(tex,Rect2(start,146,end-start,63),source)

# 배경 소품과 달리 박자를 알리는 출연자는 동작 줄이기에서도 자세를 바꾼다.
func backdrop(channel: int, s: float, line: float, cue := Cue.REST, cheer := 0.0, mood := 0, wave := [], guiding := false, pulse := 0.0, clock_s := -1.0) -> void:
	frame = backdrop_frame(line)
	var sway := sin(s*PI)
	var progress_s := s if clock_s < 0.0 else clock_s
	match channel:
		Track.OFFICE:
			# 마운드 위 곰 투수가 와인드업과 투구로 박자를 예고하고, 오른쪽 전광판에 이닝 불이 켜진다.
			var p_cell := 1 if cue==Cue.READY else (2 if cue==Cue.BEAT else 0)
			var hop := sin(PI*cheer) if cheer > 0.0 else 0.0
			var p_y := 199.0 - 10.0*hop + (4.0*pulse if guiding and p_cell==0 and s>0 else 0.0)
			var tilt := -4.0 if p_cell==1 else (5.0 if p_cell==2 else (8.0 if mood<0 else sway*2.0))
			shadow(Vector2(210,196),Vector2(31,5.0),0.2)
			pose("baseball_props",p_cell,Vector2(210,p_y),104,tilt)
			# 전광판은 외야 잔디 위에 안정적으로 배치해 홈 TV 미리보기에서도 잘리지 않게 한다.
			var sb_at := Vector2(342,150)
			var sb_tilt := sway*1.6
			sprite("baseball_props",5,sb_at,92,sb_tilt)
			# 전광판 화면 안에 이닝 불빛과 타격 점멸을 그린다.
			var lit := clampi(int(progress_s/9.0)+1,1,6)
			var flash := cue==Cue.BEAT
			place(sb_at,sb_tilt)
			for j in 6:
				var col := j%3
				var row := j/3
				var dot := Vector2(-22+col*22, -6+row*17)
				var on_dot := j < lit
				var tint := Color("fff5c4") if flash and on_dot else (Color("f3c77b") if on_dot else Color("0b3318"))
				on.draw_circle(dot,5.6 if flash and on_dot else 4.6,tint,true,-1,true)
			var storm := 0.0 if guiding else clampf((s-40)*2,0,1)
			if storm > 0:
				for j in 6:
					var fall := fposmod(s*24+j*31,150)
					var seen := storm*minf(1,minf(fall,150-fall)/20)
					var at := Vector2(46+j*66+10*sin(s*1.8+j),188-fall)
					star(on,at,0.48*seen)
		Track.MOCHI:
			for j in 3:
				# 가운데 토끼가 크게 예고하고, 양옆은 작게 앉아 귀를 내린 채 기다린다.
				var lead := j == 1
				var act: int = cue if lead else aside(cue)
				var at := Vector2([78,210,342][j],193+7*pulse if guiding and not lead and s>0 else 200)
				shadow(at,Vector2(30 if lead else 21,5),0.2)
				if not lead and mood != 0:
					# 양옆의 토끼만 고개를 기울인다. 가운데 귀 모양은 박자 예고 전용이다.
					if mood < 0:
						place(at,signf(1-j)*10,Vector2.ONE*0.13)
						on.draw_texture_rect_region(ears,Rect2(-362,-674,724,724),Rect2(724,0,724,724))
						place(at+Vector2(-34,-62))
						# 두 번째 방울 바로 오른쪽은 요리사의 머리카락이다.
						on.draw_texture_rect_region(SWEAT,Rect2(-8,-11,16,10),Rect2(45,738,54,34))
						on.draw_texture_rect_region(SWEAT,Rect2(-8,0,11,10),Rect2(45,773,37,35))
					else:
						sprite("rice",5,at-Vector2(0,40),58)
				elif act in [Cue.READY,Cue.RELEASE_READY]:
					# 떼기 반 박 전에는 모았던 귀와 팔을 살짝 열어 둔다.
					sprite("rice",5,at-Vector2(0,54),80,-12 if act==Cue.RELEASE_READY else 0)
				else:
					# 귀를 내리고 쉬다가 길게 누르면 두 귀를 모으고, 떼는 순간 양옆으로 편다.
					var cell := 0 if act in [Cue.HOLD_READY,Cue.HOLD] else (2 if act==Cue.RELEASE else 1)
					var hop := 8*sin(PI*cheer)
					var k_ear := (0.18 if lead else 0.13)*(0.875 if act==Cue.BEAT else 1.0)
					place(at-Vector2(0,hop),0,Vector2.ONE*k_ear)
					on.draw_texture_rect_region(ears,Rect2(-362,-674,724,724),Rect2(cell*724,0,724,724))
			for j in 7:
				var fall := fposmod(s*13+j*37,190)
				place(Vector2(fposmod(j*83+s*9+12*sin(s*0.9+j),460)-20,fall),sin(s*1.3+j)*50+j*40,Vector2(1,0.55))
				on.draw_circle(Vector2.ZERO,3.6,Color("ffd3dc",minf(1,minf(fall,190-fall)/25)),true,-1,true)
		Track.PENGUIN:
			for j in 5:
				# 가운데 펭귄만 예고한다. 양옆은 작게 서서 가운데 쪽으로 몸을 기울인다.
				var lead := j == 2
				var x: float = [44,122,210,298,376][j]
				shadow(Vector2(x,196),Vector2(33 if lead else 23,5),0.17)
				var hop := sin(PI*clampf((cheer-j*0.09)/0.64,0,1))
				var cell := 3 if hop>0.05 else 0
				if guiding and not lead:
					hop = (1.0-pulse)*0.56 if s>0 else 0.0
				if not lead and not wave.is_empty():
					hop = wave[j]
					cell = 2 if hop>0.25 else 0
				if not lead and mood != 0:
					cell = 5 if mood < 0 else 3
				if lead:
					cell = 1 if cue==Cue.READY else (2 if cue==Cue.BEAT else 0)
				pose("penguin",cell,Vector2(x,200-12*hop),96 if lead else 60,signf(2-j)*5*(1-hop))
			place(Vector2.ZERO)
			for j in 18:
				on.draw_circle(Vector2(j*32-70+6*sin(s+j),fposmod(s*19+j*51,196)),4,Color.WHITE,true,-1,true)
		Track.GIMBAP:
			place(Vector2.ZERO)
			draw_belt(on,s+0.12*pulse)
			var tex: Texture2D = poses["props"].tex
			# 벨트에는 세 조각만 띄엄띄엄 올린다. 내려온 집게와 겹치지 않게 조금 작게 그린다.
			for j in 3:
				bite(Vector2(fposmod(j*231+s*40,693)-135,146),s*100+j*50,0.34)
			var old := frame
			var grip := Vector2(201,6 if cue==Cue.BEAT else (-19 if cue==Cue.READY else -10))
			if guiding:
				grip.y = 18 if cue==Cue.BEAT else (-34 if cue==Cue.READY else -10)
			place(grip)
			on.draw_texture_rect_region(tex,Rect2(-9.5,-240,19,242),Rect2(735,531,66,6))
			on.draw_texture_rect_region(tex,Rect2(-50,0,100,78),Rect2(595,529,345,269))
			# 집게의 축은 고정하고 아래 두 조각만 벌린다.
			for side in [-1,1]:
				place(grip+Vector2(side*24,78),side*(12 if cue==Cue.BEAT else -14))
				on.draw_texture_rect_region(tex,Rect2(-25+side, -1,50,51),Rect2(595+(173 if side>0 else 0),795,172,174))
			frame = frame*Transform2D(0,grip)
			if cue==Cue.BEAT:
				bite(Vector2(0,110),0,0.33)
			frame = old
	home()

# 뒤쪽 420×208 안에서만 그린다. 바닥과 앞쪽 동작은 이 위에 다시 그린다.
func cover_guide(channel: int, amount: float) -> void:
	match channel:
		Track.OFFICE:
			# 마운드 앞에서 흙먼지가 피어올라 투수의 예비 동작을 가린다.
			place(Vector2(210,204-64*amount),0,Vector2(sqrt(amount),amount))
			for puff in [Vector3(-42,14,36),Vector3(40,16,38),Vector3(0,-20,46),Vector3(0,20,46)]:
				on.draw_circle(Vector2(puff.x,puff.y),puff.z,Color("f5e0c3"),true,-1,true)
			on.draw_arc(Vector2(-14,-18),16,-2.8,-0.4,16,Color("d8b78e"),3,true)
			on.draw_arc(Vector2(22,10),18,-0.8,1.5,16,Color("d8b78e"),3,true)
		Track.MOCHI:
			# 가운데 토끼의 발끝에서 올라오는 떡가루.
			place(Vector2(210,204-64*amount),0,Vector2(sqrt(amount),amount))
			for puff in [Vector3(-39,12,38),Vector3(36,15,40),Vector3(2,-24,46),Vector3(0,18,47)]:
				on.draw_circle(Vector2(puff.x,puff.y),puff.z,Color("fffaf1"),true,-1,true)
			on.draw_arc(Vector2(-13,-21),16,-2.8,-0.4,16,Color("ebd3c6"),3,true)
			on.draw_arc(Vector2(24,9),19,-0.8,1.5,16,Color("ebd3c6"),3,true)
		Track.PENGUIN:
			# 빙판 아래에서 응원 깃발을 올린다.
			var pole := Vector2(210,276-138*amount)
			place(pole,-5)
			on.draw_line(Vector2(-64,-61),Vector2(-64,95),LINE,8,true)
			on.draw_line(Vector2(-64,-61),Vector2(-64,95),Color("ffcd63"),4,true)
			var flag := PackedVector2Array([Vector2(-61,-49),Vector2(-5,-56),Vector2(68,-45),Vector2(68,48),Vector2(-4,39),Vector2(-61,48),Vector2(-61,-49)])
			on.draw_colored_polygon(flag,Color("ee624e"))
			on.draw_polyline(flag,LINE,4,true)
			sprite("penguin",3,pole+Vector2(1,-5),76,-5)
		Track.GIMBAP:
			# 벨트 위에 올라온 포장 상자. 박자 점이 있는 오른쪽 위는 비운다.
			var center := Vector2(201,282-200*amount)
			place(center)
			on.draw_rect(Rect2(-67,-65,134,130),Color("e99c4e"))
			on.draw_rect(Rect2(-67,-65,134,130),LINE,false,4)
			on.draw_rect(Rect2(-65,-37,130,11),Color("cd7339"))
			on.draw_rect(Rect2(-70,-65,140,29),Color("ffca73"))
			on.draw_rect(Rect2(-70,-65,140,29),LINE,false,4)
			on.draw_rect(Rect2(-12,-63,24,37),Color("fff0c2"))
			for j in 3:
				on.draw_line(Vector2(42+j*6,40),Vector2(42+j*6,54),LINE,2+j,true)
			on.draw_circle(Vector2(0,14),37,Color("fff2cb"),true,-1,true)
			bite(center+Vector2(0,14),0,0.48)

# 야구 생중계 무대. 타자가 박자에 맞춰 배트를 휘두르고, 투수가 던진 공이 홈플레이트 위로 날아와 홈런으로 뻗어 나간다.
func baseball(p: Dictionary, play, ms: int, still: bool) -> void:
	var t := 0 if still else ms
	var i := pose_at(p)
	if p.age < 75:
		i = 2
	elif p.age < 220:
		i = 3
	elif p.miss > 0.25:
		i = 5
	elif p.cue==Cue.BEAT or p.due <= 80:
		i = 2
	elif p.cue==Cue.READY or p.due <= 235:
		i = 1
	elif p.age < 400:
		i = 4
	else:
		i = 0
	if p.twist>0 and p.cue==Cue.REST and p.miss==0 and p.age>=220:
		i = 0
	if p.end>=Kitchen.TADA:
		i = 3 if p.end<Kitchen.TADA+0.7 else 4
	if p.swing_age >= 0:
		i = 2 if still or p.swing_age < 52 else 5
	# 홈플레이트와 그림자 (타자 발과 겹치지 않게 오른쪽 타석 앞에 둔다)
	shadow(Vector2(348,460),Vector2(60,8),0.15)
	sprite("baseball_props",4,Vector2(348,449),112)
	shadow(Vector2(160,436),Vector2(112,13),0.2)
	var breath := 0.01*sin(t*TAU/1800.0)
	var check_swing: float = 0.04*p.twist if i==0 else 0.0
	var tall: float = 1+breath+0.045*p.lift-0.05*p.contact*float(i == 2)-0.07*p.w-0.03*p.miss-check_swing
	var lean: float = 4.0*p.twist*float(i==0) + 5.0*p.miss*sin(t*TAU/480.0)
	if p.exact and p.age < HOLD_MS:
		tall = 0.93
	# 헛스윙은 몸이 기준점 왼쪽으로 쏠려 있어 휘청여도 헬멧이 화면 안에 남게 옮긴다.
	pose("baseball",i,Vector2(194 if i==5 else 160,434),312,lean,Vector2(1+(1-tall)*0.55,tall))
	# 공이 방망이에 맞는 접점과 투구·홈런 궤적
	var sweet := Vector2(312,297)
	var mound := Vector2(210,82)
	var demo: Array = on.demo_notes()
	var notes: Array = play.notes if demo.is_empty() else demo
	for idx in range(play.window_start(ms) if demo.is_empty() else 0, notes.size()):
		var n: Dictionary = notes[idx]
		var dt: int = ms - n.at
		if dt < -play.step_ms:
			break
		if n.get("ch",Track.OFFICE) != Track.OFFICE:
			continue
		if n.hit >= 0 and n.hit <= ms:
			var since: int = ms - n.hit
			if since < 460:
				ball_homer(sweet,idx,since/460.0,not still and n.get("exact",false),still)
		elif dt < 0:
			var u := clampf(1.0 + dt/play.step_ms, 0.0, 1.0)
			ball_pitch(mound,sweet,u,still)
		elif dt < 260:
			ball_miss(sweet,dt/260.0,still)
	# 결말 네 음에도 공이 날아와 마지막에 홈런으로 날아간다.
	if p.end >= 0:
		for k in Kitchen.KNOCKS.size():
			var since: float = (p.end - Kitchen.KNOCKS[k]) * play.beat_ms
			var lead_ms: float = play.step_ms * (1.6 if k == 3 else 1.0)
			if since >= -lead_ms and since < 0:
				ball_pitch(mound,sweet,clampf(1.0 + since/lead_ms, 0.0, 1.0),still)
			elif since >= 0 and since < 520:
				ball_homer(sweet,k,since/520.0,k == 3 and not still,still)
	# 타격 순간 임팩트선과 칼박 섬광
	if not still and p.age < 130:
		place(Vector2.ZERO)
		var u: float = p.age/130.0
		var far: float = u*18.0
		for ray in [[-22,-34,-16,-20],[22,-36,18,-18],[40,-4,24,2],[26,28,16,18]]:
			var out := Vector2(ray[2],ray[3])
			var from := sweet+Vector2(ray[0],ray[1])+out.normalized()*far
			on.draw_line(from,from+out*(1.0-0.4*u),Color(LINE,1.0-u*u),8 if p.exact else 5,true)
		if p.exact and p.age < 105:
			var g: float = 1.0 - p.age/105.0
			glint(on,sweet,44.0*g)

# 마운드에서 홈플레이트 접점으로 날아오는 투구
func ball_pitch(from: Vector2, to: Vector2, u: float, still: bool) -> void:
	if still:
		if u >= 0.55:
			sprite("baseball_props",3,to,42,0,1.0)
		return
	var pos := from.lerp(to,u) + Vector2(0,-24.0*sin(PI*u))
	var size := lerpf(15.0,42.0,u*u)
	place(Vector2.ZERO)
	for step in [0.16,0.08]:
		var pu := maxf(0.0,u-step)
		var tail := from.lerp(to,pu) + Vector2(0,-24.0*sin(PI*pu))
		on.draw_circle(tail,lerpf(4.0,11.0,pu)*(1.0-step*2.5),Color(Color.WHITE,0.38*(1.0-step*3.0)),true,-1,true)
	sprite("baseball_props",3,pos,size,u*540.0)

# 배트에 맞아 외야 하늘로 솟구치는 홈런볼
func ball_homer(from: Vector2, idx: int, u: float, exact: bool, still: bool) -> void:
	if still:
		return
	var spread: float = [-58.0, 22.0, 74.0, -18.0][idx%4]
	var target := Vector2(316.0+spread, -110.0)
	var pos := from.lerp(target,u) + Vector2(0,-68.0*sin(PI*u))
	var size := lerpf(44.0,12.0,u)
	var alpha := 1.0 - smoothstep(0.76,1.0,u)
	place(Vector2.ZERO)
	for j in 3:
		var pu := maxf(0.0,u-(j+1)*0.055)
		var tail := from.lerp(target,pu) + Vector2(0,-68.0*sin(PI*pu))
		var tint := Color("ffe27a",0.65*alpha*(1.0-j*0.28)) if exact else Color(Color.WHITE,0.48*alpha*(1.0-j*0.28))
		on.draw_circle(tail,lerpf(14.0,5.0,u)*(1.0-j*0.24),tint,true,-1,true)
	sprite("baseball_props",3,pos,size,-u*920.0,alpha)

# 놓친 공이 포수 쪽으로 빠르게 스쳐 지나간다.
func ball_miss(from: Vector2, u: float, still: bool) -> void:
	if still:
		return
	var pos := from.lerp(Vector2(382,456),u)
	var size := lerpf(42.0,58.0,u)
	sprite("baseball_props",3,pos,size,u*360.0,1.0-u)

# 날개를 벌렸다가 짝 모으고, 맞히면 그 힘으로 폴짝 뛴다.
func gym(p: Dictionary, t: int) -> void:
	var i := pose_at(p)
	if p.age < 250 and i in [0,3,4]:
		i = 3
	if p.cue==Cue.BEAT or p.age<85:
		i = 2
	elif p.cue==Cue.READY:
		i = 1
	var finish: float = p.end-Kitchen.TADA
	if finish>=0:
		i = 4 if t==0 else (2 if finish<0.12 else 3)
	if p.swing_age >= 0:
		i = 2 if t == 0 or p.swing_age < 70 else 3
	shadow(Vector2(210,452),Vector2(150,11),0.14)
	sprite("props",1,Vector2(210,425),312)
	var air: float = 165 if p.tight else 260
	var hop: float = sin(PI*clampf((p.age-60)/air,0,1))
	if p.swing_age >= 0:
		hop = 0.0 if t == 0 else 0.48 * sin(PI * clampf((p.swing_age-42)/128.0,0,1))
	if finish>=0:
		hop = 0.0 if t==0 else 1.9*absf(sin(PI*finish))*exp(-finish*0.4)
	shadow(Vector2(210,415),Vector2(88-26*hop,11-3*hop),0.2)
	var breath := 0.012*sin(t*TAU/1000)
	var tall: float = 1+breath-0.07*p.lift+0.03*p.contact-0.1*maxf(0,p.w)*float(p.age < 110)+0.05*hop-0.04*p.miss
	var lean: float = 7*p.miss*sin(t*TAU/500)+(2.5*sin(t*TAU/2000) if i == 0 else 0.0)
	if p.exact and p.age < HOLD_MS:
		tall = 0.93
	pose("penguin",i,Vector2(210,418-(49 if p.exact else 36)*hop),256,lean,Vector2(1+(1-tall)*0.7,tall))
	if p.exact and p.age < 85 and p.end<0:
		var u: float = p.age/85.0
		# 양쪽 날개 접점 아래로 짝!
		for a in [0.4,1.05,2.09,2.74]:
			var ray := Vector2.from_angle(a)
			var at := Vector2(0,-94)+ray*(24+18*u)
			on.draw_line(at,at+ray*26,Color(LINE,1-u*u),10,true)
			on.draw_line(at,at+ray*26,Color(Color.WHITE,1-u*u),5,true)

# 0 대기 1 들기 2 쿵 3 쭈욱 4 통통 5 실패. 탭에서는 바로 튀고, 꾹 누를 때만 떡이 붙어 늘어난다.
static func mochi_frame(p: Dictionary) -> int:
	if p.end>=Kitchen.TADA:
		return 2 if p.age<115 else 4
	if p.end>=0 and p.cue==Cue.READY and p.age>90:
		return 1
	if p.stretch >= 0:
		return 2 if p.age < 100 else 3
	if p.miss > 0.25 and p.age > 130:
		return 5
	if p.age < 115 and not p.up or p.due <= 30:
		return 2
	if p.due <= 235 and p.age > 90:
		return 1
	return 4 if p.age < 340 else 0

# 토끼가 떡메를 들었다가 박자에 내려친다. 꾹 누르는 음에서는 떡이 떡메에 붙어 늘어난다.
# 그림마다 절구의 크기와 자리가 같으므로 절구 바닥을 기준으로 맞춘다.
func rice(p: Dictionary, t: int) -> void:
	var i := mochi_frame(p)
	if p.swing_age >= 0:
		i = 2 if p.swing_age < 100 else 1
	var tall: float = 1+0.008*sin(t*TAU/1000)
	var shake := Vector2.ZERO
	match i:
		1:
			tall += 0.04*p.lift
			if p.end>1:
				shake.x = 2.2*sin(t*TAU/70.0)*p.contact if t else 0.0
		3:
			# 늘어날수록 키가 커지고 끝에는 힘이 들어가 떨린다.
			tall = 0.93+0.12*p.stretch
			shake.x = 1.6*p.stretch*sin(t*TAU/70.0) if t else 0.0
		4: tall += 0.05*sin(PI*clampf((p.age-(0 if p.up else 115))/200.0,0,1))
		5: tall -= 0.03*p.miss
	if i == 2:
		# 내려친 순간 장면 전체가 짧게 눌렸다가 돌아온다.
		tall = 1-0.07*sin(PI*clampf(p.held/115.0,0,1))
	shadow(Vector2(214,440),Vector2(196,15),0.18)
	if i == 4:
		toss(p,Vector2(1+(1-tall)*0.6,tall))
	else:
		pose("mochi",i,Vector2(316,440)+shake,332,0,Vector2(1+(1-tall)*0.6,tall))
	if i == 2 and p.pressed and p.swing_age < 0:
		# 떡메가 박힌 자리에서 바깥으로 짧은 충격선이 퍼진다.
		place(Vector2.ZERO)
		for ray in [[278,294,-13,-17],[298,274,-7,-20],[352,276,7,-20],[384,300,15,-15]]:
			var out := Vector2(ray[2],ray[3])
			var from: Vector2 = Vector2(ray[0],ray[1])+out.normalized()*p.age*0.12
			on.draw_line(from,from+out,LINE,6,true)

	if p.exact and p.age < 175:
		place(Vector2.ZERO)
		var u: float = p.age/175.0
		for j in 4:
			var dust := Vector2(323,354)+Vector2.from_angle(-2.92+j*0.89)*(28+57*u)
			dust.y += 31*u*u
			var radius := (12-j%2*4)*(1-u*u)
			on.draw_circle(dust,radius,Color.WHITE,true,-1,true)
			on.draw_circle(dust+Vector2(0.8,0.36)*radius,radius*0.63,Color.WHITE,true,-1,true)

# 4번 그림에서 떠 있는 떡만 떼어 절구에서 튀어 올랐다가 도로 떨어지게 한다.
# 반 초 뒤에 이어지는 타격은 0.265초부터 떡메를 드니 그 전에 절구로 돌아온다.
func toss(p: Dictionary, squash: Vector2) -> void:
	var foot: Array = poses["mochi"].feet[4]
	var k: float = 332/foot[2]
	place(Vector2(316,440),0,squash)
	for r in [Rect2(528,539,440,199),Rect2(528,738,277,84),Rect2(528,822,440,166)]:
		on.draw_texture_rect_region(poses["mochi"].tex,Rect2((r.position-Vector2(foot[0],foot[1]))*k,r.size*k),r)
	var u := toss_at(p)
	var up := (136 if p.up and p.exact else 88)*sin(PI*u)
	if p.end>=Kitchen.TADA:
		u = clampf((p.age-115)/520.0,0,1)
		up = 330*sin(PI*u)
	# 솟을 때는 길쭉해지고 내려앉으면 납작해진다.
	var long := 1+0.14*sin(PI*u)-0.12*float(u == 1)
	place(Vector2(316,440)+Vector2(858-foot[0],846-up-foot[1])*k,0,Vector2(2-long,long))
	on.draw_texture_rect_region(poses["mochi"].tex,Rect2(-53*k,-41*k,106*k,82*k),Rect2(805,738,106,82))

# 떡이 솟았다 내려오는 정도(0 출발, 0.5 꼭대기, 1 절구). 떼면 바로, 치면 떡메가 빠진 뒤에 솟는다.
static func toss_at(p: Dictionary) -> float:
	return clampf(p.age/235.0 if p.up else (p.age-115)/145.0,0,1)

# 김밥 → 칼 → 앞 조각 순서로 겹쳐 칼이 조각 바로 뒤를 가르고 내려간다.
# 썰린 조각은 앞으로 넘어져 도마에 눕고, 다음 조각들에 밀려 왼쪽으로 나간다.
func factory(p: Dictionary, play, ms: int, still: bool) -> void:
	var t := 0 if still else ms
	var back := Vector2(23,-5) # 김밥이 뒤로 물러나는 방향으로 한 조각의 두께
	var foot := Vector2(186,362)
	shadow(Vector2(210,452),Vector2(196,14),0.2)
	pose("gimbap",0,Vector2(210,460),362)
	var feed: float = 1-ease_to((p.age-120)/130.0)
	var whole: bool = p.age >= 120
	var at := foot+(back*feed if whole else Vector2.ZERO)
	var wobble: float = -3*p.miss*sin(t*TAU/400.0)
	place(foot+Vector2(66,-10),-13,Vector2(1,0.16))
	on.draw_circle(Vector2.ZERO,124,Color(LINE,0.18),true,-1,true)
	pose("gimbap",1,at,246,wobble)
	# 칼날의 높이: 쉬기 → 들기 → 김밥에 닿기 → (맞히면) 도마까지 → 다시 쉬기
	var edge: float = 136-40*p.lift+48*p.contact+3*sin(t*TAU/2000)
	var tilt: float = 9*p.lift-2*p.contact
	if p.age < 260:
		var down := lerpf(184,360,ease_to(p.held/55.0))
		var up := ease_to((p.age-105)/150.0)
		edge = lerpf(down,edge,up)
		tilt = lerpf(0,tilt,up)
	# 빈 박에는 칼끝만 기울여 김밥 위에서 멈춘다.
	var swing: float = on.swing_depth()
	edge = lerpf(edge, 178, swing)
	tilt = lerpf(tilt, -14, swing)
	# 손잡이 축은 유지하고 날만 눕힌다. 쉬는 박에는 도마까지 내려오지 않는다.
	var rest: float = p.twist if p.cue==Cue.REST else 0.0
	if rest>0:
		var axis := Vector2(166,edge-69*0.725)
		var sheet: Texture2D = poses.gimbap.tex
		place(axis,0,Vector2(1,1-0.73*rest)*0.725)
		on.draw_texture_rect_region(sheet,Rect2(-129,-58,277,132),Rect2(1041,198,277,132))
		place(axis,0,Vector2.ONE*0.725)
		on.draw_texture_rect_region(sheet,Rect2(147,-58,184,132),Rect2(1317,198,184,132))
	else:
		pose("gimbap",2,Vector2(166,edge),290,tilt)
	if whole or p.held < 25:
		pose("gimbap",3,at-back,210,wobble)
	# 오래된 조각부터 그려 새 조각이 위에 놓인다. 두 가지 단면을 번갈아 쓴다.
	var demo: Array = on.demo_notes()
	var notes: Array = play.notes if demo.is_empty() else demo
	for i in range(play.window_start(ms) if demo.is_empty() else 0, notes.size()):
		var note: Dictionary = notes[i]
		if note.at > ms + play.window_ms:
			break
		if note.get("ch",4) != 4 or note.hit < 0 or note.hit > ms or ms-note.hit >= 800:
			continue
		cut(i,ms-note.hit,not still and note.get("exact",false))
	if p.end>=0:
		for i in 2:
			var since: int = roundi((p.end-Kitchen.KNOCKS[i])*play.beat_ms)
			if since>=0 and since<800:
				cut(i,since,false)

	if p.exact and p.age < 60 and p.end<0:
		place(Vector2.ZERO)
		var alpha := 1.0-smoothstep(30,60,p.age)
		on.draw_colored_polygon([Vector2(16,372),Vector2(152,345),Vector2(337,337),Vector2(167,358)],Color(Color.WHITE,alpha))

# 썰린 조각 하나. 앞으로 넘어져 도마에 눕고 왼쪽으로 밀려난다.
func cut(i: int, since: int, exact: bool) -> void:
	var foot := Vector2(186,362)
	var back := Vector2(23,-5)
	var age := pose_age(since,exact)
	if age < 25:
		return
	var u: float = (age-25)/135.0
	if u < 1:
		# 칼이 지나간 자리에서 조금 벌어졌다가 앞으로 기운다.
		var fall := u*u
		pose("gimbap",3,foot-back+Vector2(-16*u-14*fall,4*u+30*fall),210,-30*fall,Vector2(1,1-0.3*fall))
	else:
		# 눕는 순간 살짝 눌렸다 펴지고, 0.4초 뒤부터 왼쪽 화면 밖으로 밀려난다.
		var land := sin(PI*clampf((age-160)/130.0,0,1))
		var slide := ease_to((age-400)/360.0)
		var spot := Vector2(136-250*slide,384)
		shadow(spot+Vector2(4,52),Vector2(80,12),0.16)
		if exact:
			spot.y -= 19*land
		pose("gimbap",4+i%2,spot,166,0,Vector2(1+0.07*land,1-0.13*land))

# 별은 주인공의 얼굴과 음식 뒤에서 위쪽으로 퍼진다.
func sparks(u: float, exact: bool) -> void:
	place(Vector2.ZERO)
	for j in 7:
		var a := -PI+j*PI/6
		star(on,Vector2(210+cos(a)*(120+72*u),270+sin(a)*(130+66*u)),sin(PI*u)*(1.0 if exact else 0.7)*(1.0 if j%2 else 0.72))

static func glint(canvas: CanvasItem, at: Vector2, radius: float) -> void:
	if radius < 0.4:
		return
	var points := PackedVector2Array()
	for i in 8:
		var arm := Vector2.from_angle(i*PI/4)*(radius if i%2 == 0 else radius*0.16)
		points.append(at+arm*Vector2(0.78,1.0))
	canvas.draw_colored_polygon(points,Color.WHITE)

# 화면 곳곳에 쓰는 둥근 별 그림. 숟가락과 칼 손잡이의 별과 같은 색으로 칠한다.
static func star(canvas: Control, at: Vector2, amount: float) -> void:
	if amount <= 0.02:
		return
	for layer in [[25.0,LINE],[18.0,Color("ffcf33")]]:
		var half := Vector2.ONE*float(layer[0])*amount
		canvas.draw_texture_rect_region(ICONS,Rect2(at-half,half*2),Rect2(0,128,128,128),layer[1])
