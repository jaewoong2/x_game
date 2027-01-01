extends "res://game/arcade/arcade_stage.gd"

# 키캡 콘서트. 위에서 내려온 키캡이 아래 키보드에 닿을 때 그 칸을 누른다. 여러 칸을 함께 누르기도 한다.
const NOTES := "res://art/arcade/notes.png"
# 키캡 원화에서 올라온 키, 눌린 키, 불이 들어온 키
const UP := Rect2(77,95,358,346)
const DOWN := Rect2(589,95,358,346)
const LIT := Rect2(1101,95,358,346)
const CAP := {"ivory":Rect2(36,170,440,172),"gold":Rect2(548,170,440,172),"pink":Rect2(1060,170,440,172)}
const TUBE := {"ivory":Rect2(234,600,300,330),"gold":Rect2(1002,600,300,330)}
const SPEEDS := [0.34,0.46,0.6]   # 1ms에 내려오는 거리
const HEAD := 92.0      # 목숨, 별, 판정, 멈춤 단추가 쓰는 위쪽 띠. 노트는 그 아래에서 나온다.
const FEVER := Judge.KEYS_FEVER       # 이 콤보부터 피버, SUPER부터 황금 무대
const SUPER := 80
const MARK := 50        # 이만큼 이을 때마다 콤보를 크게 알린다
const BOOM := 850       # 한 번 친 자리의 폭죽과 키캡이 사라지는 시간
const SURGE := 900.0    # 알림과 빛이 지나가는 시간
var caps_art: Texture2D = load("res://art/poses/keycaps.png")
var notes_art: Texture2D = load(NOTES)
var speed := 1
var down := {}          # 손가락 → 칸
var lit := {}           # 칸 → 마지막으로 맞힌 시각
var sharp := {}
# 콤보 연출. 판정 결과를 읽기만 하고, 노트를 가리지 않게 모두 노트보다 먼저 그린다.
var tier := 0
var heat := 0.0         # 피버 조명의 밝기. 켜지고 꺼질 때 부드럽게 바뀐다.
var gold := 0.0         # 그 위에 더해지는 황금 무대의 밝기
var streak := 0
var popped_at := -9999  # 콤보 숫자가 튄 시각
var surge_at := -9999
var surge_says := ""
var broke_at := -9999
var booms: Array[Dictionary] = []   # 피버에서 방금 맞힌 자리. 폭죽과 튀는 키캡이 여기서 나온다
var counting := false   # 콤보 숫자가 보일 때만 그 아래에 피버 막대를 그린다

func setup(play: Judge) -> void:
	super(play)
	rewound()

func board_wide() -> float:
	return minf(size.x,420.0)-16

func lane_wide() -> float:
	return board_wide()/judge.lanes

func lane_x(lane: int) -> float:
	return mid()-board_wide()/2+(lane+0.5)*lane_wide()

func key_high() -> float:
	return minf(lane_wide()*0.96,100.0)*UP.size.y/UP.size.x

# 노트의 가운데가 이 높이에 왔을 때가 박자다.
func target() -> float:
	return size.y-(30.0 if live else 10.0)-key_high()+10

func lane_at(point: Vector2) -> int:
	return clampi(floori((point.x-mid()+board_wide()/2)/lane_wide()),0,judge.lanes-1)

func react(events: Array[Dictionary], ms: int) -> void:
	for event in events:
		if event.what in ["hit","tail"]:
			lit[event.note.lane] = ms
			sharp[event.note.lane] = event.why=="exact"
	cheer(ms)
	booms = booms.filter(func(b): return ms-b.at<BOOM)
	if tier and not reduced:
		for event in events:
			if event.what in ["hit","tail"]:
				booms.append({"lane":event.note.lane,"at":ms,"seed":float(event.note.at%997+event.note.lane*31),"tier":tier})

func rewound() -> void:
	super()
	lit.clear()
	booms.clear()
	down.clear()
	# 이어 하거나 리믹스에서 넘어오면 알림 없이 지금 콤보의 조명부터 시작한다.
	streak = judge.combo
	tier = fever()
	heat = float(tier>0)
	gold = float(tier>1)
	popped_at = -9999
	surge_at = -9999
	broke_at = -9999

func cheer(ms: int) -> void:
	var now := fever()
	if judge.combo>streak:
		popped_at = ms
	if now>tier:
		surge(["",tr("ARCADE_SURGE_FEVER"),tr("ARCADE_SURGE_SUPER")][now],ms)
	elif not judge.watch and floori(float(judge.combo)/MARK)>floori(float(streak)/MARK):
		surge(tr("ARCADE_SURGE_COMBO").format({"n":floori(float(judge.combo)/MARK)*MARK}),ms)
	elif now<tier:
		broke_at = ms
		surge_at = -9999
	tier = now
	streak = judge.combo

func surge(says: String, ms: int) -> void:
	surge_says = says
	surge_at = ms

func refresh(ms: int) -> void:
	var step := clampf((ms-t)/260.0,0,1)
	heat = move_toward(heat,float(tier>0),step)
	gold = move_toward(gold,float(tier>1),step)
	super(ms)

# 박에 맞춰 1에서 0으로 잦아든다. 동작 줄이기에서는 깜빡이지 않는다.
func pulse() -> float:
	return 0.0 if reduced else exp(-4*fposmod((t-judge.start)/judge.beat,1.0))

func pop() -> float:
	return 0.0 if reduced or t<popped_at else exp(-(t-popped_at)/70.0)

func pink(lane: int) -> bool:
	return lane in ([1,2] if judge.lanes==4 else [1,4])

func fever() -> int:
	return 0 if judge.watch else int(judge.combo>=FEVER)+int(judge.combo>=SUPER)

func _draw() -> void:
	if not judge:
		return
	var left := mid()-board_wide()/2
	var wide := lane_wide()
	var goal := target()
	draw_rect(Rect2(Vector2.ZERO,size),Palette.NIGHT)
	draw_rect(Rect2(left,0,board_wide(),size.y),Color("20233b"))
	for lane in judge.lanes:
		if lane%2:
			draw_rect(Rect2(left+lane*wide,0,wide,size.y),Color(Palette.DUSK,0.28))
	lamps(left)
	# 네 박마다 지나가는 가로선이 속도를 눈에 익게 한다.
	var bar := judge.beat*4
	var n := floori(t/bar)
	for i in range(n,n+4):
		var y: float = goal-(i*bar-t)*SPEEDS[speed]
		if y<goal:
			draw_rect(Rect2(left,y,board_wide(),2),Color(Palette.MIST,0.2))
	tally()
	announce(left,goal)
	barrage(left,goal)
	for lane in judge.lanes:
		var age: float = t-lit.get(lane,-9999)
		if down.values().has(lane) or age<130:
			beam(lane,0.34 if age<130 else 0.2)
	draw_rect(Rect2(left,goal-19,board_wide(),38),Color(LIGHT,0.1))
	var thick := 3.0+5.0*on_beat()
	draw_rect(Rect2(left,goal-thick/2,board_wide(),thick),Color(GOLD,0.8))
	backlight(left,goal)
	for i in range(maxi(0,judge.next-30),judge.notes.size()):
		var note := judge.notes[i]
		if goal-(note.at-t)*SPEEDS[speed]<-60:
			break
		if judge.keys(note.group):
			tile(note,goal)
	for lane in judge.lanes:
		key(lane)
	for lane in lit:
		spark(lane,goal)
	if live:
		draw_rect(Rect2(0,0,size.x,HEAD),Palette.NIGHT)
		draw_polygon(PackedVector2Array([Vector2(0,HEAD),Vector2(size.x,HEAD),Vector2(size.x,HEAD+28),Vector2(0,HEAD+28)]),
			PackedColorArray([Palette.NIGHT,Palette.NIGHT,Color(Palette.NIGHT,0),Color(Palette.NIGHT,0)]))
	if live and counting:
		gauge()

# 위가 a, 아래가 b인 세로 그라데이션
func fade(box: Rect2, a: Color, b: Color) -> void:
	draw_polygon(PackedVector2Array([box.position,Vector2(box.end.x,box.position.y),box.end,Vector2(box.position.x,box.end.y)]),PackedColorArray([a,a,b,b]))

# 피버의 무대 조명. 레인 위, 노트 아래에 비춘다.
func lamps(left: float) -> void:
	var dark: float = t-broke_at
	if heat<=0.0 and dark>=300:
		return
	var wide := board_wide()
	var hue := RED.lerp(GOLD,gold)
	var warm := RED.lerp(GOLD,gold*0.4)   # 남색 위에 금색만 얹으면 탁해져 바닥빛에는 산호색을 섞는다
	var hit := pulse()
	fade(Rect2(left,size.y*0.3,wide,size.y*0.7),Color(warm,0),Color(warm,(0.24+0.14*gold+0.1*hit)*heat))
	if not reduced:
		for i in 4:
			# 이웃한 조명이 한 박씩 번갈아 밝아진다.
			var turn := posmod(floori((t-judge.start)/judge.beat)+i,2)==0
			var at := Vector2(left+wide*(i+0.5)/4,HEAD-30 if live else -10.0)
			var far := at+Vector2(sin(t*0.0013+i*1.7)*0.34,1)*size.y*0.85
			var side := Vector2(wide*0.15,0)
			var tone := Color(GOLD if i%2 else hue,(0.2+(0.2*hit if turn else 0.0))*heat)
			draw_polygon(PackedVector2Array([at-side*0.12,at+side*0.12,far+side,far-side]),PackedColorArray([tone,tone,Color(tone,0),Color(tone,0)]))
		# 슈퍼 피버에서는 미러볼 빛 조각이 레인을 돈다.
		for i in 30 if gold>0 else 0:
			var row := floori(i/6.0)
			var x := fposmod((i%6+0.5*(row%2))/6.0+t*0.00006,1.0)
			var at := Vector2(left+wide*x,HEAD+(size.y-HEAD)*(0.1+0.15*row)+26*sin(PI*x))
			var s := Vector2(13*sin(PI*x),9)
			draw_set_transform(at,(x-0.5)*0.9)
			draw_rect(Rect2(-s/2,s),Color(GOLD.lerp(LIGHT,0.4),(0.3+0.4*hit*float(i%3==0))*gold*sin(PI*x)))
		draw_set_transform(Vector2.ZERO)
	# 양쪽 가장자리의 빛. 노트를 보고 있어도 곁눈으로 피버를 알 수 있다.
	for reach in [[left,34.0],[left,-34.0],[left+wide,-34.0],[left+wide,34.0]]:
		var edge: float = reach[0]
		var inner: float = edge+reach[1]
		var glow := Color(hue,(0.5+0.4*hit)*heat)
		draw_polygon(PackedVector2Array([Vector2(edge,0),Vector2(inner,0),Vector2(inner,size.y),Vector2(edge,size.y)]),PackedColorArray([glow,Color(glow,0),Color(glow,0),glow]))
	if dark>=0 and dark<300 and not reduced:
		# 콤보가 끊기면 조명이 퍽 나간다.
		draw_rect(Rect2(left,0,wide,size.y),Color(Palette.NIGHT.darkened(0.5),0.8*(1-dark/300)))

# 키보드에서 빛이 레인을 타고 올라가고, 그 뒤로 이름이 찍힌다.
func announce(left: float, goal: float) -> void:
	var age: float = t-surge_at
	if age<0 or age>=SURGE:
		return
	var tone := GOLD if tier else LIGHT
	if not reduced:
		var front := goal-age*1.7
		fade(Rect2(left,front-70,board_wide(),70),Color(tone,0),Color(tone,0.5*(1-age/SURGE)))
		fade(Rect2(left,front,board_wide(),190),Color(tone,0.5*(1-age/SURGE)),Color(tone,0))
	var alpha := 1-smoothstep(SURGE-250,SURGE,age)
	var slam := 1.0 if reduced else 1+0.7*(1-ease_out(age/130))
	draw_set_transform(Vector2(mid(),size.y*0.3),0.0 if reduced else -0.05,Vector2.ONE*slam)
	text(surge_says,Vector2.ZERO,60 if Cutin.span(surge_says)<3.6 else Cutin.fit(surge_says,board_wide()-24,52),Color(tone,alpha),Color(INK,alpha))
	draw_set_transform(Vector2.ZERO)

# 피버에서는 콤보를 레인 가운데에 크게 찍는다. 알림 글자가 뜬 동안은 비켜 준다.
func tally() -> void:
	if not live or not counting or tier==0 or t>=surge_at and t-surge_at<SURGE:
		return
	draw_set_transform(Vector2(mid(),size.y*0.3),0.0 if reduced else 0.1*pop()*(1 if streak%2 else -1),Vector2.ONE*(1+0.45*pop()))
	text(str(judge.combo),Vector2.ZERO,92,Color(GOLD.lerp(LIGHT,pop()),0.62+0.38*pop()),Color(INK,0.75))
	text(tr("ARCADE_COMBO_WORD"),Vector2(0,62),24,Color(LIGHT,0.75),Color(INK,0.75))
	draw_set_transform(Vector2.ZERO)

# 만화처럼 뾰족하게 터지는 폭죽 하나
func bang(at: Vector2, radius: float, turn: float, tone: Color) -> void:
	for layer in [[radius+4,INK],[radius,tone],[radius*0.5,LIGHT]]:
		var star := PackedVector2Array()
		for i in 16:
			star.append(at+Vector2.from_angle(turn+TAU*i/16)*layer[0]*(0.52 if i%2 else 1.0))
		draw_colored_polygon(star,layer[1])

# 칠 때마다 레인을 타고 폭죽이 잇달아 터지고 작은 키캡이 튀어 오른다. 박마다 양쪽에서 불꽃도 솟는다.
func barrage(left: float, goal: float) -> void:
	if reduced or heat<=0.0:
		return
	var wide := board_wide()
	var tones := [GOLD,RED,LIGHT]
	var rate := 2.0 if tier>1 else 1.0
	var u := fposmod((t-judge.start)/judge.beat*rate,1.0)
	for i in 20:
		var k := luck(i+5)
		var x := (8+46*k*u) if i%2 else (wide-8-46*k*u)
		var s := (4+5*luck(i+60))*(1-u)*heat
		draw_set_transform(Vector2(left+x,goal-(size.y-HEAD)*(0.25+0.55*luck(i+30))*ease_out(u)),u*5+i)
		draw_rect(Rect2(-s-1.5,-s-1.5,s*2+3,s*2+3),INK)
		draw_rect(Rect2(-s,-s,s*2,s*2),tones[i%3])
	draw_set_transform(Vector2.ZERO)
	for b in booms:
		var age: float = t-b.at
		var x := lane_x(b.lane)
		for k in 3+int(b.tier):
			var v := (age-k*50)/230.0
			if v<=0 or v>=1:
				continue
			var at := Vector2(x+lane_wide()*0.6*(luck(b.seed+k)-0.5),goal-50-(size.y-HEAD)*0.14*k)
			var turn: float = luck(b.seed+k*3)*TAU
			if v<0.55:
				bang(at,(20+14*luck(b.seed+k*7))*(0.5+0.5*ease_out(v*2.5)),turn,tones[k%3])
			for j in 8:
				var way := Vector2.from_angle(turn+TAU*j/8)
				draw_line(at+way*(22+34*v),at+way*(30+48*ease_out(v)),Color(tones[(k+1)%3],1-v),4*(1-v)+1,true)
		for j in 1+int(b.tier):
			var v := age/BOOM
			var side := 1 if (j+b.lane)%2 else -1
			var spin := luck(b.seed+j*11)
			var at := Vector2(x+side*(30+110*spin)*v,goal-30-(size.y*(1.5+0.7*spin))*v*(1-v))
			var w := minf(28.0,lane_wide()*0.36)*(1-smoothstep(0.75,1.0,v))
			draw_set_transform(at,side*(2+7*spin)*v)
			draw_texture_rect_region(caps_art,Rect2(-w/2,-w/2,w,w*UP.size.y/UP.size.x),LIT if j%2 else UP)
		draw_set_transform(Vector2.ZERO)

# 친 키캡에서 옆으로 번지며 다른 키캡이 들썩인다.
func hop(lane: int) -> float:
	var high := 0.0
	for b in booms:
		var far := absi(lane-b.lane)
		var age: float = t-b.at-far*32
		if far and age>0 and age<150:
			high = maxf(high,(13-2*far)*sin(PI*age/150))
	return high

# 키캡 밑에서 새어 나오는 키보드 불빛
func backlight(left: float, goal: float) -> void:
	if heat<=0.0:
		return
	for lane in judge.lanes:
		var tone := RED if pink(lane) else GOLD.lerp(RED,0.25)
		var x := left+lane*lane_wide()
		fade(Rect2(x,goal-60,lane_wide(),60),Color(tone,0),Color(tone,(0.34+0.3*pulse())*heat))
		draw_rect(Rect2(x,goal,lane_wide(),size.y-goal),Color(tone,(0.34+0.3*pulse())*heat))

# 정규 방송의 피버 막대와 같다. 피버까지 금색이 차고, 피버에서는 산호색 위에 슈퍼 피버까지 다시 찬다.
func gauge() -> void:
	var bar := Rect2(mid()+2,84,76,5)   # 콤보 숫자와 가운데를 맞춘다
	var full := clampf(float(judge.combo)/FEVER if tier==0 else float(judge.combo-FEVER)/(SUPER-FEVER),0,1)
	draw_rect(bar.grow(1.5),Color(LIGHT,0.25) if tier==0 else RED)
	draw_rect(Rect2(bar.position,Vector2(bar.size.x*full,bar.size.y)),GOLD.lightened(0.3*pulse()*gold))

func beam(lane: int, alpha: float) -> void:
	var x := lane_x(lane)-lane_wide()/2
	var y := target()
	var tone := RED if pink(lane) else GOLD
	var high := size.y*(0.42+0.2*heat)
	alpha += 0.16*heat
	draw_polygon(PackedVector2Array([Vector2(x,y-high),Vector2(x+lane_wide(),y-high),Vector2(x+lane_wide(),y),Vector2(x,y)]),
		PackedColorArray([Color(tone,0),Color(tone,0),Color(tone,alpha),Color(tone,alpha)]))

func tile(note: Dictionary, goal: float) -> void:
	var held: bool = note.held!=-100
	if note.hit>=0 and note.hit<=t and not held:
		return
	var x := lane_x(note.lane)
	var wide := lane_wide()*0.9
	var high := minf(wide*0.42,34.0)
	var y: float = goal-(note.at-t)*SPEEDS[speed]
	var alpha := 1.0
	if note.missed and not held:
		alpha = 0.35
		if t-note.until>400:
			return
	if note.kind=="hold":
		var top: float = goal-(note.until-t)*SPEEDS[speed]
		var bottom := goal if held else y
		if top<bottom:
			var tube := Rect2(x-wide*0.33,top,wide*0.66,bottom-top)
			draw_texture_rect_region(notes_art,tube,TUBE["gold" if held else "ivory"],Color(1,1,1,alpha))
			# 떼는 때를 재는 선처럼 보이지 않게, 먼저 떼도 되는 끝부분은 점점 옅어진다.
			var ease_high := minf((note.until-Judge.free_at(note))*SPEEDS[speed],tube.size.y)
			var clear := Color(LIGHT,0.75*alpha)
			fade(Rect2(tube.position,Vector2(tube.size.x,ease_high)),clear,Color(clear,0))
		y = bottom
	if y>size.y+high:
		return
	var look: String = "gold" if note.kind=="hold" else "pink" if pink(note.lane) else "ivory"
	draw_texture_rect_region(notes_art,Rect2(x-wide/2,y-high/2,wide,high),CAP[look],Color(1,1,1,alpha))
	if held and not reduced:
		# 누르고 있는 동안 반 박마다 고리가 퍼져 잡고 있다는 것이 느껴진다.
		var u := fposmod((t-note.at)/(judge.beat/2),1.0)
		draw_circle(Vector2(x,goal),wide*(0.45+0.3*u),Color(GOLD,0.8*(1-u)),false,5*(1-u)+1,true)

func key(lane: int) -> void:
	var wide := minf(lane_wide()*0.96,100.0)
	var foot := Vector2(lane_x(lane),size.y-(30.0 if live else 10.0)-hop(lane))
	var age: float = t-lit.get(lane,-9999)
	var pressed: bool = down.values().has(lane) or swing(lane) > 0.35 or judge.watch and age<120
	# 첫 음이 떨어질 칸에서 세 번 먼저 눌러 보인다.
	var demo: bool = demo_age>=0 and demo_age<130 and lane==judge.notes[0].lane
	var from := LIT if age<150 or demo else DOWN if pressed else UP
	if not live and judge.lanes==4:
		wide = minf(wide,90)
	var high := wide*from.size.y/from.size.x
	draw_texture_rect_region(caps_art,Rect2(foot.x-wide/2,foot.y-high,wide,high),from)

func spark(lane: int, goal: float) -> void:
	var age: float = t-lit[lane]
	if age<0 or age>320 or reduced:
		return
	var u := age/320.0
	var at := Vector2(lane_x(lane),goal)
	var tone := GOLD if sharp.get(lane,true) else LIGHT
	var many := 7+2*tier
	draw_circle(at,18+lane_wide()*(0.62+0.14*tier)*ease_out(u),Color(tone,0.9*(1-u)),false,6*(1-u)+1,true)
	for j in many:
		var p := at+Vector2.from_angle(-PI*(0.1+0.8*j/(many-1.0)))*(24+(74+(26*tier if j%2 else 0))*ease_out(u))
		var s := (7+1.5*tier)*(1-u)
		draw_set_transform(p,u*3+j)
		draw_rect(Rect2(-s,-s,s*2,s*2),INK)
		draw_rect(Rect2(-s+1.6,-s+1.6,s*2-3.2,s*2-3.2),tone)
		draw_set_transform(Vector2.ZERO)
