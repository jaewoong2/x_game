extends "res://game/arcade/arcade_stage.gd"

# 플라이 버드의 무대. 화살표가 펭귄에 닿는 때가 박이고, 바로 뒤에 그 높이의 틈이 지나간다.
const Bird = preload("res://game/arcade/bird_judge.gd")
var bird_art: Texture2D = load("res://art/arcade/bird.png")
var sky_art: Texture2D = load("res://art/arcade/bird_sky.png")
const CELL := 232.0
enum Pose { REST, WIDE, TUCK, HAPPY, GLIDE, SAD, SLICE }
const SPEED := 0.2        # 1ms에 지나가는 거리. 한 박이 100px이다.
const SPOT := 104.0       # 펭귄이 있는 자리
const HEAD := 92.0        # 목숨, 별, 콤보, 멈춤 단추가 쓰는 위쪽 띠. 기둥은 그 아래에 매달린다.
const WALL := 52.0        # 화살표에서 기둥 가운데까지
const SLICE_W := 62.0
const STACK := 15.0       # 김밥 한 조각이 쌓이는 높이
const BODY := 78.0
const UP_INK := Palette.BEAT_GOLD
const DOWN_INK := Palette.MINT
const TRAIL := 6
var bird: Bird
var route: Array[Dictionary] = []
var tier := 0             # 1이면 피버
var lit := [-9999,-9999]  # 방향 단추를 마지막으로 누른 시각
var button_style := StyleBoxFlat.new()
var glow_style := StyleBoxFlat.new()

func _init() -> void:
	super()
	button_style.set_corner_radius_all(18)
	button_style.set_border_width_all(4)
	button_style.border_color = INK
	glow_style.draw_center = false
	glow_style.set_corner_radius_all(14)
	glow_style.set_border_width_all(4)

func setup(play: Judge) -> void:
	super(play)
	bird = play as Bird
	if bird.games.is_empty():
		route = bird.notes
	else:
		route = []
	rewound()

func refresh(ms: int) -> void:
	super(ms)
	if not bird.games.is_empty():
		route = bird.paths[bird.group_of(ms)]

func react(_events: Array[Dictionary], _ms: int) -> void:
	tier = int(live and not judge.watch and judge.combo>=Bird.FEVER)

func rewound() -> void:
	super()
	tier = 0
	lit = [-9999,-9999]

func tapped(lane: int, ms: int) -> void:
	lit[lane] = ms

# 단추 밖을 눌러도 화면 왼쪽은 위, 오른쪽은 아래로 읽는다.
func lane_at(at: Vector2) -> int:
	return Bird.UP if at.x<mid() else Bird.DOWN

func button(lane: int) -> Rect2:
	return Rect2(20+lane*194,size.y-116,186,92)

func top() -> float:
	return 164.0 if live else size.y*0.2

func floor_y() -> float:
	return size.y-(168.0 if live else size.y*0.1)

func height(level: float) -> float:
	var low := floor_y()-58
	return lerpf(low,top(),level/(Bird.LEVELS-1))

func opening() -> float:
	return clampf((height(0)-height(1))*1.34,104,136)

# 지금 펭귄의 높이와 마지막으로 움직인 음. 화면이 오래 멈춰도 같은 시각이면 같은 자리다.
func flight(ms: int) -> Dictionary:
	var last := {}
	var since := 9999
	for n in route:
		var at: int = n.hit if n.hit>=0 else n.gone
		if at<0 or at>ms:
			break
		last = n
		since = ms-at
	if last.is_empty():
		return {"y":height(Bird.MIDDLE),"age":9999,"note":{},"bonk":false}
	var bonk: bool = last.hit<0
	var u := ease_out(since/(300.0 if bonk else 130.0))
	return {"y":lerpf(height(last.from),height(last.level),u),"age":since,"note":last,"bonk":bonk}

func sprite(pose: int, at: Vector2, wide: float, angle := 0.0, squash := Vector2.ONE, tint := Color.WHITE) -> void:
	draw_set_transform(at,angle,squash)
	draw_texture_rect_region(bird_art,Rect2(-wide/2,-wide/2,wide,wide),Rect2(CELL*(pose%4),CELL*(pose/4),CELL,CELL),tint)
	draw_set_transform(Vector2.ZERO)

func sky() -> void:
	# 땅이 시작하는 줄을 맞추고, 위쪽은 하늘의 첫 줄을 늘려 채운다.
	var ground := floor_y()-14
	var k := maxf(size.x*1.5/sky_art.get_width(),ground/470.0*0.8)
	var room := sky_art.get_width()*k-size.x
	var u := 0.5 if reduced or still else clampf(float(t)/maxi(1,bird.end),0,1)
	var left := -room*u
	var high := ground-470*k
	if high>0:
		draw_texture_rect_region(sky_art,Rect2(left,0,sky_art.get_width()*k,high+1),Rect2(0,0,sky_art.get_width(),3))
	draw_texture_rect_region(sky_art,Rect2(left,high,sky_art.get_width()*k,566*k),Rect2(0,0,sky_art.get_width(),566))
	if high+566*k<size.y:
		# 눈밭의 아래쪽 줄을 늘려 단추 뒤까지 같은 색으로 잇는다.
		var snow := high+540*k
		draw_texture_rect_region(sky_art,Rect2(left,snow,sky_art.get_width()*k,size.y-snow),Rect2(0,538,sky_art.get_width(),3))

# 김밥을 쌓은 기둥. 위쪽은 거꾸로 매달린다.
func pillar(x: float, level: int, shake: float) -> void:
	var half := opening()/2
	var middle := height(level)
	var high := SLICE_W*148.0/200.0
	var rect := Rect2(CELL*2+16,CELL+42,200,148)
	var y := floor_y()+6
	while y>middle+half+high+STACK*0.5:
		y -= STACK
		draw_texture_rect_region(bird_art,Rect2(x-SLICE_W/2+shake,y-high,SLICE_W,high),rect)
	y = (HEAD if live else 0.0)-high
	while y<middle-half-high-STACK*0.5:
		y += STACK
		draw_set_transform(Vector2(x+shake,y),0,Vector2(1,-1))
		draw_texture_rect_region(bird_art,Rect2(-SLICE_W/2,-high,SLICE_W,high),rect)
	draw_set_transform(Vector2.ZERO)

func arrow(at: Vector2, lane: int, radius: float, ink: Color, alpha := 1.0) -> void:
	var dir := -1.0 if lane==Bird.UP else 1.0
	draw_circle(at,radius+3,Color(INK,alpha),true,-1,true)
	draw_circle(at,radius,Color(ink,alpha),true,-1,true)
	chevron(at,dir,radius*0.5,Color(INK,alpha),radius*0.28)

func chevron(at: Vector2, dir: float, reach: float, ink: Color, width: float) -> void:
	draw_polyline(PackedVector2Array([at+Vector2(-reach,-reach*0.5*dir),at+Vector2(0,reach*0.6*dir),at+Vector2(reach,-reach*0.5*dir)]),ink,width,true)

func _draw() -> void:
	if not bird:
		return
	sky()
	draw_rect(Rect2(Vector2.ZERO,size),daylight)
	if still:
		ending()
		return
	var notes := route
	var now := flight(t)
	# 지나갈 길을 작은 점으로 먼저 보여 준다.
	for i in notes.size():
		var n := notes[i]
		var x: float = SPOT+(n.at-t)*SPEED
		if x<-80:
			continue
		if x>size.x+120:
			break
		var until: int = notes[i+1].at if i+1<notes.size() else n.at+roundi(bird.beat*2)
		var gap: int = until-n.at
		if gap>=bird.beat*0.9:
			var age: int = t-n.gone if n.gone>=0 else 9999
			var shake := 0.0 if reduced or age<0 else 5*exp(-age*0.01)*sin(age*0.07)
			pillar(x+WALL,n.level,shake)
		if n.gone>=0 and n.gone<=t and x>-40:
			arrow(Vector2(x,height(n.from)),n.lane,18,Palette.MIST,0.45)
		var dot: float = x+28
		while dot<x+gap*SPEED-20:
			if dot>SPOT+34 and absf(dot-x-WALL)>4:
				draw_circle(Vector2(dot,height(n.level)),3,Color(LIGHT,0.95),true,-1,true)
			dot += 24
	penguin(now)
	for i in range(notes.size()-1,-1,-1):
		var n := notes[i]
		var x: float = SPOT+(n.at-t)*SPEED
		if x<-40 or x>size.x+40:
			continue
		var at := Vector2(x,height(n.from))
		if n.hit>=0 and n.hit<=t:
			burst(Vector2(SPOT,height(n.from)),t-n.hit,absi(n.hit-n.at)<=judge.exact_ms,n.lane)
		elif n.gone<0 or n.gone>t:
			arrow(at,n.lane,18,UP_INK if n.lane==Bird.UP else DOWN_INK)
	if live:
		draw_rect(Rect2(0,0,size.x,HEAD),PAPER)
		draw_rect(Rect2(0,HEAD-4,size.x,4),INK)
		buttons()

func penguin(now: Dictionary) -> void:
	var at := Vector2(SPOT,now.y)
	var age: int = now.age
	var bob := 0.0 if reduced else 3*sin(TAU*(t-judge.start)/(judge.beat*2))
	var pose := Pose.GLIDE
	var lean := 0.0
	var squash := Vector2.ONE
	if now.bonk and age<520:
		pose = Pose.SAD
		if not reduced:
			at.x += 7*exp(-age*0.008)*sin(age*0.06)
			if now.note.flip:
				at.y += 16*exp(-age*0.014)*(1 if now.note.lane==Bird.UP else -1)
			lean = 0.16*exp(-age*0.006)*sin(age*0.04)
	elif age<230:
		var up: bool = now.note.lane==Bird.UP
		pose = Pose.HAPPY if up else Pose.TUCK
		if not reduced:
			var k := 1-age/230.0
			lean = (-0.2 if up else 0.24)*k
			squash = Vector2(1-0.1*k,1+0.12*k)
	elif not reduced and fposmod(t-judge.start,judge.beat)<judge.beat*0.45:
		pose = Pose.WIDE       # 쉬는 동안에도 박마다 날개를 편다.
	# 날개만 접거나 편다. 실제 높이와 충돌 경로는 바뀌지 않는다.
	var flap := swing()
	if flap > 0 and not (now.bonk and age < 230):
		pose = Pose.WIDE if swing_lane == Bird.UP else Pose.TUCK
		lean = (-0.27 if swing_lane == Bird.UP else 0.27) * flap
		squash = Vector2(1 + 0.13 * flap, 1 - 0.14 * flap)
	at.y += bob
	# 피버에서는 지나온 높이를 따라 금빛 꼬리가 남는다.
	if tier and not reduced:
		for j in range(TRAIL,0,-1):
			var back := flight(t-j*38)
			draw_circle(Vector2(SPOT-j*13,back.y+8),19-j*2.4,Color(UP_INK if j%2 else LIGHT,0.85-j*0.1),true,-1,true)
	ring(at,BODY*0.56,Color(UP_INK if tier else LIGHT,0.55+0.45*on_beat()),3+3*on_beat())
	sprite(pose,at,BODY*1.12,lean,squash)
	if now.bonk and age<260:
		for j in 5:
			var ray := Vector2.from_angle(-1.1+j*0.55)
			var far := 38.0 if reduced else 30+age*0.08
			draw_line(at+ray*far,at+ray*(far+13),Color(INK,1-age/260.0),8,true)
			draw_line(at+ray*far,at+ray*(far+13),Color(LIGHT,1-age/260.0),4,true)

func burst(at: Vector2, age: int, sharp: bool, lane: int) -> void:
	if age>300:
		return
	var u := age/300.0
	var ink := UP_INK if lane==Bird.UP else DOWN_INK
	if reduced:
		draw_circle(at,46,Color(ink,1-u),false,4,true)
		return
	draw_circle(at,30+34*ease_out(u),Color(ink,1-u),false,5*(1-u)+1,true)
	if sharp:
		for j in 8:
			var ray := Vector2.from_angle(TAU*j/8+0.2)
			var far := 34+40*ease_out(u)
			draw_line(at+ray*far,at+ray*(far+11*(1-u)),Color(INK,1-u),7,true)
			draw_line(at+ray*far,at+ray*(far+11*(1-u)),Color(ink,1-u),4,true)

func buttons() -> void:
	# 다음 화살표가 가까워지면 그쪽 단추의 테두리가 밝아진다.
	var soon := -1
	if judge.next<judge.notes.size() and judge.notes[judge.next].at-t<judge.beat:
		soon = judge.notes[judge.next].lane
	for lane in 2:
		var rect := button(lane)
		var held: bool = t>=lit[lane] and t-lit[lane]<130
		if held:
			rect.position.y += 5
		var ink := UP_INK if lane==Bird.UP else DOWN_INK
		button_style.bg_color = ink if not held else ink.lightened(0.45)
		button_style.border_color = INK
		button_style.shadow_color = Color(INK,0.0 if held else 0.28)
		button_style.shadow_size = 0 if held else 2
		button_style.shadow_offset = Vector2(0,5)
		draw_style_box(button_style,rect)
		if soon==lane and not held:
			glow_style.border_color = LIGHT
			draw_style_box(glow_style,rect.grow(-4))
		var middle := rect.get_center()
		chevron(middle-Vector2(34,0),-1.0 if lane==Bird.UP else 1.0,17,INK,8)
		text(tr("ARCADE_UP") if lane==Bird.UP else tr("ARCADE_DOWN"),middle+Vector2(26,0),30,INK)

# 결과의 TV. 끝까지 날았으면 기둥을 넘고, 아니면 김밥 위에 앉아 쉰다.
func ending() -> void:
	var glad: bool = before.get("glad",false)
	var ground := floor_y()
	var high := 150.0*148/200
	var rect := Rect2(CELL*2+16,CELL+42,200,148)
	for j in (2 if glad else 3):
		draw_texture_rect_region(bird_art,Rect2(mid()-75,ground+20-high-j*36,150,high),rect)
	if glad:
		sprite(Pose.HAPPY,Vector2(mid(),size.y*0.36),230,-0.12)
	else:
		sprite(Pose.SAD,Vector2(mid(),ground-high-88),210)
