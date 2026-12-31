extends RefCounted

# 직장인, 찹쌀떡, 펭귄, 김밥 편을 자세별 원화로 그린다. 좌표는 웹 시안의 420×468 화면을 따른다.
const LINE := Color("4b2928")
const EARS = preload("res://art/rabbit_cues.png")
enum Cue { REST, READY, BEAT, HOLD_READY, HOLD, RELEASE_READY, RELEASE }
# 방송별 배경과 벽, 앞턱이 끝나는 y.
var scenery: Texture2D
var marks := [530,628]
var lines := {}
var poses := {}
var on: Control
var frame := Transform2D.IDENTITY

func _init(canvas: Control):
	on = canvas
	lines = read("res://art/sets/lines.json")
	var boxes := read("res://art/poses/boxes.json")
	var feet := read("res://art/poses/feet.json")
	for name in feet:
		poses[name] = {"tex":load("res://art/poses/%s.png"%name),"boxes":boxes[name],"feet":feet[name]}

static func read(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))

func use(channel: int):
	scenery = load("res://art/sets/set%d.png"%channel) if channel else null
	marks = lines.get(str(channel),marks)

func place(at: Vector2, angle := 0.0, zoom := Vector2.ONE):
	on.draw_set_transform_matrix(frame*Transform2D(deg_to_rad(angle),zoom,0,at))

# 바닥과 관객은 화면 좌표로 그리므로 소품에 쓴 위치와 회전을 되돌린다.
func home():
	frame = Transform2D.IDENTITY
	place(Vector2.ZERO)

func shadow(at: Vector2, half: Vector2, alpha := 0.16):
	place(at,0,Vector2(1,half.y/half.x))
	on.draw_circle(Vector2.ZERO,half.x,Color(LINE,alpha),true,-1,true)

# 자세별 원화를 발(또는 책상·도마) 중심에 맞춰 그린다. 밑변 폭이 같아지도록 크기를 맞춘다.
func pose(name: String, i: int, at: Vector2, width: float, angle := 0.0, squash := Vector2.ONE, alpha := 1.0):
	var box: Array = poses[name].boxes[i]
	var foot: Array = poses[name].feet[i]
	var k: float = width/foot[2]
	place(at,angle,squash)
	on.draw_texture_rect_region(poses[name].tex,Rect2((box[0]-foot[0])*k,(box[1]-foot[1])*k,box[2]*k,box[3]*k),
		Rect2(box[0],box[1],box[2],box[3]),Color(1,1,1,alpha))

# 원화의 가운데를 기준으로 돌리며 그린다.
func sprite(name: String, i: int, at: Vector2, width: float, angle := 0.0, alpha := 1.0):
	var box: Array = poses[name].boxes[i]
	var dim := Vector2(width,width*box[3]/box[2])
	place(at,angle)
	on.draw_texture_rect_region(poses[name].tex,Rect2(-dim/2,dim),Rect2(box[0],box[1],box[2],box[3]),Color(1,1,1,alpha))

# 벨트와 산더미에 쓰는 작은 김밥. 입체로 그린 조각이라 돌리지 않고 까딱인다.
func bite(at: Vector2, angle: float, zoom: float, alpha := 1.0):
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
static func bounce(age: float) -> float:
	if age < 0 or age > 390:
		return 0
	var keys := [[0,0],[70,1],[160,-0.48],[240,0.19],[320,-0.07],[390,0]]
	for i in range(1,keys.size()):
		if age <= keys[i][0]:
			return lerpf(keys[i-1][1],keys[i][1],ease_to((age-keys[i-1][0])/float(keys[i][0]-keys[i-1][0])))
	return 0

# 판정 범위가 끝난 뒤 0.25초 동안만 실패 자세를 보여 준다.
static func miss_at(late: int) -> float:
	return smoothstep(120,165,late)*(1-smoothstep(290,370,late))

# 뒤쪽 출연자는 입력 성공과 무관하게 예정 시각을 짚는다. 연타는 직전 접촉부터 보여 준다.
static func cue_at(play, t: int) -> int:
	var channel: int = play.channel_of(t)
	for n in play.notes:
		var left: int = n.at-t
		if left > play.step_ms and n.kind != "up":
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

# 다음 입력의 예고(lift, contact)와 이미 맞힌 동작의 반동(w)을 따로 계산한다.
static func motion(play, t: int) -> Dictionary:
	var lift := 0.0
	var contact := 0.0
	var miss := 0.0
	var stretch := -1.0
	var last := -10000
	var index := -1
	var due := 999
	var cuts := []
	var channel: int = play.channel_of(t)
	for i in play.notes.size():
		var n = play.notes[i]
		var dt: int = t-n.at
		if dt < -play.step_ms:
			break
		if n.get("ch",channel) != channel:
			continue
		if n.hit >= 0 and n.hit <= t:
			last = n.hit
			index = i
			if t-n.hit < 800:
				cuts.append([t-n.hit,i])
			if n.kind == "down" and (n.demo or play.watch or play.active == i):
				var end = play.notes[i+1]
				if t < (end.hit if end.hit >= 0 else end.at+120):
					stretch = clampf(float(t-n.hit)/(end.at-n.hit),0,1)
			continue
		miss = maxf(miss,miss_at(dt))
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
	var w := 0.0
	var tight := false
	if index >= 0:
		if play.notes[index].kind != "up":
			contact = maxf(contact,1-ease_to(age/175.0))
		# 반 박 뒤에 다음 동작이 이어지면 반동을 줄여 예고와 섞이지 않게 한다.
		tight = index+1 < play.notes.size() and play.notes[index+1].at-play.notes[index].at <= 250
		w = bounce(age)*(0.61 if tight else 1.0)
	return {"age":age,"w":w,"lift":lift,"contact":contact,"miss":miss,"stretch":stretch,"due":due,"cuts":cuts,"tight":tight,
		"up":index >= 0 and play.notes[index].kind == "up","pressed":age < 145}

func draw(channel: int, play, t: int, live: bool, still: bool):
	var size: Vector2 = on.size
	var line := size.y*0.32
	room_art(on,scenery,line,marks)
	var cue := cue_at(play,t)
	var p := motion(play,t)
	var group: int = play.group_of(t)
	var until_end: float = play.intro_ms+(group+1)*play.group_ms-t
	var cheer := 0.0
	if not still and group>=0 and until_end<play.step_ms and cue==Cue.REST:
		cheer = 1-until_end/play.step_ms
	backdrop(channel,0.0 if still else t/1000.0,line,cue,cheer)
	# 긴 보고서처럼 바닥선을 넘는 배경 소품은 앞턱과 바닥 뒤로 보낸다.
	room_front(on,scenery,line,marks)
	var room := size.y-line-(90 if live else 14)
	var k := minf(468,room*1.25)/468
	frame = Transform2D(0,Vector2(k,k),0,Vector2(210-210*k,line+room*0.5-468*k*0.57))
	p.cue = cue
	match channel:
		1: office(p,0 if still else t)
		2: rice(p,0 if still else t)
		3: gym(p,0 if still else t)
		4: factory(p,0 if still else t)
	if not still and p.age < 310:
		sparks(p.age/310.0)
	home()

# 벽의 아래 끝을 바닥선에 맞춘다. 벽 위가 모자라면 맨 윗줄의 색을 이어 채우고, 남은 아래쪽은 바닥으로 채운다.
# marks는 그림 원본에서 벽이 끝나는 y와 앞턱이 끝나는 y다. 앞턱은 원본 비율을 지킨다.
static func room_art(canvas: Control, tex: Texture2D, line: float, marks: Array):
	var wide := float(tex.get_width())
	var wall := minf(1,line/145)
	var tall: float = marks[0]*420/wide*wall
	var spare := line-tall
	if spare > 0:
		canvas.draw_texture_rect_region(tex,Rect2(0,0,420,spare+1),Rect2(0,1,wide,2))
	canvas.draw_texture_rect_region(tex,Rect2(0,spare,420,tall),Rect2(0,0,wide,marks[0]))

static func room_front(canvas: Control, tex: Texture2D, line: float, marks: Array):
	var wide := float(tex.get_width())
	var table: float = line+(marks[1]-marks[0])*420/wide*minf(1,line/145)
	canvas.draw_texture_rect_region(tex,Rect2(0,line,420,table-line),Rect2(0,marks[0],wide,marks[1]-marks[0]))
	canvas.draw_texture_rect_region(tex,Rect2(0,table-1,420,canvas.size.y-table+1),Rect2(0,marks[1],wide,tex.get_height()-marks[1]))

static func backdrop_frame(line: float) -> Transform2D:
	var k := clampf(line/208,0.72,1.0)
	return Transform2D(0,Vector2(k,k),0,Vector2(210-210*k,line-208*k))

# 무대와 양옆에서 같은 무늬를 같은 방향으로 흘린다. 김밥과 집게는 무대에서만 그린다.
func draw_belt(canvas: Control, seconds: float, side := 0):
	var tex: Texture2D = poses["props"].tex
	for j in 9:
		var x := fposmod(j*88+seconds*40,792)-190
		if (side<0 and x>=0) or (side>0 and x+88.5<=420):
			continue
		canvas.draw_texture_rect_region(tex,Rect2(x,146,88.5,63),Rect2(1167,707,204,144))

# 배경 소품과 달리 박자를 알리는 출연자는 동작 줄이기에서도 자세를 바꾼다.
func backdrop(channel: int, s: float, line: float, cue := Cue.REST, cheer := 0.0):
	frame = backdrop_frame(line)
	var k := frame.x.x
	var sway := sin(s*PI)
	match channel:
		1:
			sprite("props",0,Vector2(140,181),132)
			sprite("props",2,Vector2(140,108),92,sway*6)
			# 홈에서는 무대가 낮으므로 보고서를 "동작 줄이기" 버튼 아래로 내린다.
			var top := maxf(56,208-(line-62)/k)
			# 시간이 갈수록 보고서가 한 장씩 아래로 늘어난다.
			for j in range(5,-1,-1):
				var show := ease_to((s-j*9)/0.4) if j else 1.0
				if show > 0:
					sprite("props",3,Vector2(301+[0,7,-6,8,-4,5][j],top+36+j*24-(1-show)*16),62,sway*3+[0,-5,6,-3,7,-6][j],show)
			var storm := clampf((s-40)*2,0,1)
			if storm > 0:
				for j in 5:
					var fall := fposmod(s*30+j*29,142)
					var seen := storm*minf(1,minf(fall,142-fall)/18)
					sprite("props",3,Vector2(66+j*74,212-fall),38,23*sway+j*36,seen)
		2:
			for j in 3:
				# 가운데 토끼가 크게 예고하고, 양옆은 작게 앉아 귀를 내린 채 기다린다.
				var lead := j == 1
				var act: int = cue if lead else aside(cue)
				var at := Vector2([78,210,342][j],200)
				shadow(at,Vector2(30 if lead else 21,5),0.2)
				if act in [Cue.READY,Cue.RELEASE_READY]:
					# 떼기 반 박 전에는 모았던 귀와 팔을 살짝 열어 둔다.
					sprite("rice",5,at-Vector2(0,54),80,-12 if act==Cue.RELEASE_READY else 0)
				else:
					# 귀를 내리고 쉬다가 길게 누르면 두 귀를 모으고, 떼는 순간 양옆으로 편다.
					var cell := 0 if act in [Cue.HOLD_READY,Cue.HOLD] else (2 if act==Cue.RELEASE else 1)
					var hop := 8*sin(PI*cheer)
					var k_ear := (0.18 if lead else 0.13)*(0.875 if act==Cue.BEAT else 1.0)
					place(at-Vector2(0,hop),0,Vector2.ONE*k_ear)
					on.draw_texture_rect_region(EARS,Rect2(-362,-674,724,724),Rect2(cell*724,0,724,724))
			for j in 7:
				var fall := fposmod(s*13+j*37,190)
				place(Vector2(fposmod(j*83+s*9+12*sin(s*0.9+j),460)-20,fall),sin(s*1.3+j)*50+j*40,Vector2(1,0.55))
				on.draw_circle(Vector2.ZERO,3.6,Color("ffd3dc",minf(1,minf(fall,190-fall)/25)),true,-1,true)
		3:
			for j in 5:
				# 가운데 펭귄만 예고한다. 양옆은 작게 서서 가운데 쪽으로 몸을 기울인다.
				var lead := j == 2
				var x: float = [44,122,210,298,376][j]
				shadow(Vector2(x,196),Vector2(33 if lead else 23,5),0.17)
				var hop := sin(PI*clampf((cheer-j*0.09)/0.64,0,1))
				var cell := 3 if hop>0.05 else 0
				if lead:
					cell = 1 if cue==Cue.READY else (2 if cue==Cue.BEAT else 0)
				pose("penguin",cell,Vector2(x,200-12*hop),96 if lead else 60,signf(2-j)*5*(1-hop))
			place(Vector2.ZERO)
			for j in 18:
				on.draw_circle(Vector2(j*32-70+6*sin(s+j),fposmod(s*19+j*51,196)),4,Color.WHITE,true,-1,true)
		4:
			place(Vector2.ZERO)
			draw_belt(on,s)
			var tex: Texture2D = poses["props"].tex
			# 벨트에는 세 조각만 띄엄띄엄 올린다. 내려온 집게와 겹치지 않게 조금 작게 그린다.
			for j in 3:
				bite(Vector2(fposmod(j*231+s*40,693)-135,146),s*100+j*50,0.34)
			var old := frame
			var grip := Vector2(201,6 if cue==Cue.BEAT else (-19 if cue==Cue.READY else -10))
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

# 책상 앞 직장인 원화. 졸음, 꾸벅, 번쩍을 그림으로 바꾸고 그 사이를 늘이고 눌러 잇는다.
func office(p: Dictionary, t: int):
	var i := pose_at(p)
	if p.cue==Cue.BEAT and p.age>=120:
		i = 2
	elif p.cue==Cue.READY and p.age>=120:
		i = 1
	# 책상 몸통은 상판 뒤에서 시작해 아래로 이어진다.
	shadow(Vector2(210,551),Vector2(176,14),0.2)
	sprite("props",0,Vector2(210,484),318)
	var breath := 0.008*sin(t*TAU/2000)
	var tall: float = 1+breath+0.045*p.lift-0.05*p.contact*float(i == 2)-0.07*p.w-0.03*p.miss
	pose("office",i,Vector2(210,434),332,0,Vector2(1+(1-tall)*0.45,tall))
	if i == 3:
		place(Vector2.ZERO)
		var far: float = p.age/120.0*12
		for ray in [[82,158,-19,-17],[66,188,-24,-3],[332,154,17,-17],[349,184,24,-3]]:
			var out := Vector2(ray[2],ray[3])
			var from := Vector2(ray[0],ray[1])+out.normalized()*far
			on.draw_line(from,from+out,LINE,7,true)
	elif i in [1,2,5]:
		var u := t%1800/1800.0
		place(Vector2(330,148-u*34),-8,Vector2.ONE*lerpf(1.0,1.5,p.miss))
		on.draw_polyline([Vector2(-10,-10),Vector2(12,-10),Vector2(-10,10),Vector2(12,10)],
			Color(LINE,clampf(minf(u*6,(1-u)*4),0,1) if t else 1.0),6,true)

# 날개를 벌렸다가 짝 모으고, 맞히면 그 힘으로 폴짝 뛴다.
func gym(p: Dictionary, t: int):
	var i := pose_at(p)
	if p.age < 250 and i in [0,3,4]:
		i = 3
	if p.cue==Cue.BEAT or p.age<85:
		i = 2
	elif p.cue==Cue.READY:
		i = 1
	shadow(Vector2(210,452),Vector2(150,11),0.14)
	sprite("props",1,Vector2(210,425),312)
	var air: float = 165 if p.tight else 260
	var hop: float = sin(PI*clampf((p.age-60)/air,0,1))
	shadow(Vector2(210,415),Vector2(88-26*hop,11-3*hop),0.2)
	var breath := 0.012*sin(t*TAU/1000)
	var tall: float = 1+breath-0.07*p.lift+0.03*p.contact-0.1*maxf(0,p.w)*float(p.age < 110)+0.05*hop-0.04*p.miss
	var lean: float = 7*p.miss*sin(t*TAU/500)+(2.5*sin(t*TAU/2000) if i == 0 else 0.0)
	pose("penguin",i,Vector2(210,418-36*hop),256,lean,Vector2(1+(1-tall)*0.7,tall))

# 0 대기 1 들기 2 쿵 3 쭈욱 4 통통 5 실패. 탭에서는 바로 튀고, 꾹 누를 때만 떡이 붙어 늘어난다.
static func mochi_frame(p: Dictionary) -> int:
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
func rice(p: Dictionary, t: int):
	var i := mochi_frame(p)
	var tall: float = 1+0.008*sin(t*TAU/1000)
	var shake := Vector2.ZERO
	match i:
		1: tall += 0.04*p.lift
		3:
			# 늘어날수록 키가 커지고 끝에는 힘이 들어가 떨린다.
			tall = 0.93+0.12*p.stretch
			shake.x = 1.6*p.stretch*sin(t*TAU/70.0) if t else 0.0
		4: tall += 0.05*sin(PI*clampf((p.age-(0 if p.up else 115))/200.0,0,1))
		5: tall -= 0.03*p.miss
	if i == 2:
		# 내려친 순간 장면 전체가 짧게 눌렸다가 돌아온다.
		tall = 1-0.07*sin(PI*clampf(p.age/115.0,0,1))
	shadow(Vector2(214,440),Vector2(196,15),0.18)
	if i == 4:
		toss(p,Vector2(1+(1-tall)*0.6,tall))
	else:
		pose("mochi",i,Vector2(316,440)+shake,332,0,Vector2(1+(1-tall)*0.6,tall))
	if i == 2 and p.pressed:
		# 떡메가 박힌 자리에서 바깥으로 짧은 충격선이 퍼진다.
		place(Vector2.ZERO)
		for ray in [[278,294,-13,-17],[298,274,-7,-20],[352,276,7,-20],[384,300,15,-15]]:
			var out := Vector2(ray[2],ray[3])
			var from: Vector2 = Vector2(ray[0],ray[1])+out.normalized()*p.age*0.12
			on.draw_line(from,from+out,LINE,6,true)

# 4번 그림에서 떠 있는 떡만 떼어 절구에서 튀어 올랐다가 도로 떨어지게 한다.
# 반 초 뒤에 이어지는 타격은 0.265초부터 떡메를 드니 그 전에 절구로 돌아온다.
func toss(p: Dictionary, squash: Vector2):
	var foot: Array = poses["mochi"].feet[4]
	var k: float = 332/foot[2]
	place(Vector2(316,440),0,squash)
	for r in [Rect2(528,539,440,199),Rect2(528,738,277,84),Rect2(528,822,440,166)]:
		on.draw_texture_rect_region(poses["mochi"].tex,Rect2((r.position-Vector2(foot[0],foot[1]))*k,r.size*k),r)
	var u := toss_at(p)
	var up := 88*sin(PI*u)
	# 솟을 때는 길쭉해지고 내려앉으면 납작해진다.
	var long := 1+0.14*sin(PI*u)-0.12*float(u == 1)
	place(Vector2(316,440)+Vector2(858-foot[0],846-up-foot[1])*k,0,Vector2(2-long,long))
	on.draw_texture_rect_region(poses["mochi"].tex,Rect2(-53*k,-41*k,106*k,82*k),Rect2(805,738,106,82))

# 떡이 솟았다 내려오는 정도(0 출발, 0.5 꼭대기, 1 절구). 떼면 바로, 치면 떡메가 빠진 뒤에 솟는다.
static func toss_at(p: Dictionary) -> float:
	return clampf(p.age/235.0 if p.up else (p.age-115)/145.0,0,1)

# 김밥 → 칼 → 앞 조각 순서로 겹쳐 칼이 조각 바로 뒤를 가르고 내려간다.
# 썰린 조각은 앞으로 넘어져 도마에 눕고, 다음 조각들에 밀려 왼쪽으로 나간다.
func factory(p: Dictionary, t: int):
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
		var down := lerpf(184,360,ease_to(p.age/55.0))
		var up := ease_to((p.age-105)/150.0)
		edge = lerpf(down,edge,up)
		tilt = lerpf(0,tilt,up)
	pose("gimbap",2,Vector2(166,edge),290,tilt)
	if whole or p.age < 25:
		pose("gimbap",3,at-back,210,wobble)
	# 오래된 조각부터 그려 새 조각이 위에 놓인다. 두 가지 단면을 번갈아 쓴다.
	for cut in p.cuts:
		var age: int = cut[0]
		if age < 25:
			continue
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
			pose("gimbap",4+cut[1]%2,spot,166,0,Vector2(1+0.07*land,1-0.13*land))

func sparks(u: float):
	place(Vector2.ZERO)
	for j in 6:
		var a := j*PI/3+0.23
		star(on,Vector2(210+cos(a)*(150+39*u),285+sin(a)*(104+22*u)),sin(PI*u),u)

static func star(canvas: Control, at: Vector2, amount: float, turn: float):
	if amount <= 0.02:
		return
	var points := PackedVector2Array()
	for n in 8:
		points.append(at+Vector2.from_angle(n*PI/4+turn)*amount*(15 if n%2 == 0 else 5))
	canvas.draw_colored_polygon(points,Color("fff379"))
	points.append(points[0])
	canvas.draw_polyline(points,Color("a95413"),1.4,true)
