extends "res://game/arcade/arcade_stage.gd"

# 박자 버거. 줄에 매달려 지나가는 재료를 빵 위에 왔을 때 떨어뜨린다. 빗나간 만큼 실제로 비뚤게 쌓인다.
const DINER := "res://art/arcade/diner.png"
const FOOD := "res://art/arcade/burger.png"
var guest_art: Texture2D = load("res://art/poses/penguin.png")
const SEAM := 574.0
const POSES := [Rect2(44,48,399,417),Rect2(554,52,446,409),Rect2(1077,51,372,418),Rect2(43,528,430,425),Rect2(552,558,440,415),Rect2(1089,572,369,403)]
const CELLS := {"D":0,"B":1,"P":2,"C":3,"L":4,"T":5,"O":6,"E":7,"x":8,"y":9,"z":10,"A":11}
# 원화에서 한 겹의 두께와 아래로 처지는 길이
const THICK := {"D":60.0,"P":58.0,"C":18.0,"L":44.0,"T":42.0,"O":32.0,"E":50.0,"A":24.0,"B":120.0,"x":96.0,"y":150.0,"z":190.0}
const SINK := {"C":50.0,"L":12.0,"E":12.0,"A":8.0}
const FAST := 0.4       # 재료가 1ms에 움직이는 거리. 주문이 촘촘할수록 빨라진다.
const SLOW := 0.31
const DROP := 90.0
enum Grade { TRAP, BUN, GAP, WOBBLY, TASTY, DELUXE }
const VERDICTS := {Grade.BUN:"BURGER_BUN",Grade.GAP:"BURGER_GAP",Grade.WOBBLY:"BURGER_WOBBLY",Grade.TASTY:"BURGER_TASTY",Grade.DELUXE:"BURGER_DELUXE"}
const TRAPS := {"x":"BURGER_TRAP_SOCK","y":"BURGER_TRAP_DUCK","z":"BURGER_TRAP_CLOCK"}
const K := 0.6
const FEVER := Judge.BURGER_FEVER       # 이 콤보부터 피버, SUPER부터 황금 무대
const SUPER := 30
const MARK := 50        # 이만큼 이을 때마다 콤보를 크게 알린다
const BOOM := 850       # 맞힌 자리의 불꽃과 튀는 재료가 사라지는 시간
const SURGE := 900.0    # 피버 알림과 빛이 지나가는 시간
const FALL := 700.0     # 콤보가 끊겨 재료가 떨어지는 시간
const PROPS := ["P","C","L","T","O","E","A"]
var diner: Texture2D
var food: Texture2D
var lift := 0.0         # 버거가 높아지면 화면을 내린다.
var by_group: Array[Array] = []
var paces: Array[float] = []
# 콤보·타격 연출. 판정 결과를 읽기만 하고, 버거와 레일을 가리지 않게 뒤에 그린다.
var tier := 0
var heat := 0.0         # 피버 조명의 밝기. 켜지고 꺼질 때 부드럽게 바뀐다.
var gold := 0.0         # 그 위에 더해지는 황금 무대의 밝기
var streak := 0
var popped_at := -9999
var surge_at := -9999
var surge_says := ""
var broke_at := -9999
var broke_many := 0
var booms: Array[Dictionary] = []   # 방금 맞힌 자리. 충격파·불꽃·튀는 재료가 여기서 나온다
var counting := false   # 콤보 숫자가 보일 때만 그 아래에 피버 막대를 그린다

func _init(installed := {}) -> void:
	diner = load(installed.get(DINER,DINER))
	food = load(installed.get(FOOD,FOOD))

func setup(play: Judge) -> void:
	super(play)
	lift = 0
	by_group.clear()
	for g in play.groups:
		by_group.append([])
	for n in play.notes:
		if n.item!="":
			by_group[n.group].append(n)
	paces.clear()
	for list in by_group:
		var gap := 1000.0
		for i in range(1,list.size()):
			gap = minf(gap,list[i].at-list[i-1].at)
		paces.append(clampf(200/gap,SLOW,FAST))
	rewound()

func base() -> Vector2:
	return Vector2(mid(),size.y*(0.83 if live else 0.92))

func cell(item: String) -> Rect2:
	return Toys.area("burger",CELLS[item])

func side(note: Dictionary) -> float:
	return -1.0 if by_group[note.group].find(note)%2==0 else 1.0

func shift(note: Dictionary) -> float:
	return side(note)*(note.at-note.hit)*paces[note.group]

# 지금까지 올린 겹. 판정에서 바로 읽으므로 되감아도 어긋나지 않는다.
func layers(g: int, ms: int) -> Array:
	return by_group[g].filter(func(n): return n.hit>=0 and n.hit<=ms)

func height(list: Array) -> float:
	var sum: float = THICK.D
	for n in list:
		sum += THICK[n.item]
	return sum*K

func fever() -> int:
	return 0 if not judge or judge.watch or not live else int(judge.combo>=FEVER)+int(judge.combo>=SUPER)

func pulse() -> float:
	return 0.0 if reduced or not judge else exp(-4*fposmod((t-judge.start)/judge.beat,1.0))

func pop() -> float:
	return 0.0 if reduced or t<popped_at else exp(-(t-popped_at)/70.0)

func rewound() -> void:
	super()
	booms.clear()
	counting = false
	# 이어 하거나 리믹스에서 넘어오면 알림 없이 지금 콤보의 조명부터 시작한다.
	streak = judge.combo if judge else 0
	tier = fever()
	heat = float(tier>0)
	gold = float(tier>1)
	popped_at = -9999
	surge_at = -9999
	broke_at = -9999
	broke_many = 0

func react(events: Array[Dictionary], ms: int) -> void:
	cheer(ms)
	booms = booms.filter(func(b): return ms-b.at<BOOM)
	if not judge:
		return
	var foot := base()+Vector2(0,lift)
	for event in events:
		if event.what=="hit":
			var n: Dictionary = event.note
			if n.get("kind","")=="trap" or n.get("item","")=="":
				continue
			var stack_h := height(layers(n.group,ms))
			var land_y: float = foot.y-stack_h+float(THICK.get(n.item,40.0))*K*0.85
			booms.append({
				"at":ms,
				"x":mid()+shift(n),
				"y":land_y,
				"exact":event.why=="exact",
				"item":n.item,
				"tier":tier,
				"seed":float(n.at%997+n.group*37)})

func cheer(ms: int) -> void:
	if not judge:
		return
	var now := fever()
	if judge.combo>streak:
		popped_at = ms
	if now>tier:
		surge(["",tr("ARCADE_SURGE_FEVER"),tr("ARCADE_SURGE_SUPER")][now],ms)
	elif not judge.watch and live and floori(float(judge.combo)/MARK)>floori(float(streak)/MARK):
		surge(tr("ARCADE_SURGE_COMBO").format({"n":floori(float(judge.combo)/MARK)*MARK}),ms)
	elif judge.combo==0 and streak>=5 and not judge.watch and live:
		broke_at = ms
		broke_many = clampi(streak/4,3,7)
		if now<tier:
			surge_at = -9999
	elif now<tier:
		broke_at = ms
		broke_many = 5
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
	if judge:
		var g := judge.group_of(ms)
		if judge.continues(g) and ms>judge.groups[g][1]-judge.beat:
			g += 1
		var goal := maxf(0,height(layers(g,ms))+150-(base().y-line()*(0.95 if live else 0.3)))
		if ms>=judge.ending:
			goal = 0.0
		lift = goal if reduced else lerpf(lift,goal,0.12)

# 버거의 됨됨이. 손님의 표정, 소리, 결과는 이 값으로 정하고 글은 verdict에서만 만든다.
func grade(g: int) -> int:
	var got := layers(g,judge.end)
	var foods: Array = by_group[g].filter(func(n): return n.kind!="trap")
	for n in got:
		if n.kind=="trap":
			return Grade.TRAP
	if got.is_empty():
		return Grade.BUN
	if got.size()<foods.size():
		return Grade.GAP
	var worst := 0
	for n in got:
		worst = maxi(worst,absi(n.hit-n.at))
	return Grade.DELUXE if worst<=judge.exact_ms else Grade.WOBBLY if worst>90 else Grade.TASTY

func verdict(g: int) -> String:
	var kind := grade(g)
	if kind==Grade.TRAP:
		for n in layers(g,judge.end):
			if n.kind=="trap":
				return tr(TRAPS[n.item])
	return tr(VERDICTS[kind])

func _draw() -> void:
	if not judge:
		return
	room(diner,SEAM)
	draw_rect(Rect2(Vector2.ZERO,size),daylight)
	if still:
		trophy()
		return
	var g := judge.group_of(t)
	# 빈 박에는 접시만 살짝 받쳐 든다. 레일과 재료의 궤도는 그대로 둔다.
	var foot := base()+Vector2(0,lift)
	var tray := foot - Vector2(0, 13 * swing())
	backdrop(foot)
	guest(g)
	if t>=judge.ending:
		plate(foot)
		return
	var bounds: Array = judge.groups[g]
	var serve := clampf((t-(bounds[1]-judge.beat))/judge.beat,0,1)
	ticket(g+int(serve>0.5 and judge.continues(g)))
	flurry()
	plate(tray)
	if serve>0:
		# 다 된 버거는 창가로 날아가고 새 빵이 들어온다.
		if judge.continues(g):
			var enter := 1.0 if reduced else ease_out(serve)
			bread(tray+Vector2((enter-1)*size.x,0))
			# 다음 재료는 새 빵이 올 때 이미 화면 밖에서 오고 있다. 가운데에 갑자기 나타나지 않는다.
			rail(g+1,foot)
		var u := smoothstep(0,1,serve)
		var from := foot.lerp(window()+Vector2(0,44),u)-Vector2(0,130*sin(PI*u))
		serve_trail(g,foot,serve)
		stack(layers(g,t),from,lerpf(1,0.3,u))
	else:
		stack(layers(g,t),tray,1)
		rail(g,foot)
	if live and counting:
		gauge()

# 위가 a, 아래가 b인 세로 그라데이션
func fade(box: Rect2, a: Color, b: Color) -> void:
	draw_polygon(PackedVector2Array([box.position,Vector2(box.end.x,box.position.y),box.end,Vector2(box.position.x,box.end.y)]),PackedColorArray([a,a,b,b]))

# 식탁 위(y >= min_y)에만 깔끔하게 잘리는 빛줄기 끝점
static func ray_end(origin: Vector2, dir: Vector2, reach: float, min_y: float) -> Vector2:
	var limit := reach
	if dir.y<-0.001 and origin.y>min_y:
		limit = minf(limit,(min_y-origin.y)/dir.y)
	return origin+dir*maxf(0.0,limit)

# 만화처럼 뾰족하게 터지는 폭죽 하나
func bang(at: Vector2, radius: float, turn: float, tone: Color) -> void:
	for layer in [[radius+3.5,INK],[radius,tone],[radius*0.48,LIGHT]]:
		var star := PackedVector2Array()
		for i in 16:
			star.append(at+Vector2.from_angle(turn+TAU*i/16)*layer[0]*(0.52 if i%2 else 1.0))
		draw_colored_polygon(star,layer[1])

# 작은 손그림 별 하나
func star_pop(at: Vector2, radius: float, turn: float, tone: Color, alpha := 1.0) -> void:
	if radius<1.5 or alpha<=0.02:
		return
	var pts := PackedVector2Array()
	for i in 10:
		pts.append(at+Vector2.from_angle(turn+TAU*i/10-PI/2)*radius*(1.0 if i%2==0 else 0.5))
	draw_colored_polygon(pts,Color(tone,alpha))
	pts.append(pts[0])
	draw_polyline(pts,Color(INK,alpha),2.4,true)

# 잘할수록 깨어나는 버거 가게 뒤편 연출. 벽과 식탁보에만 그려 재료와 레일을 가리지 않는다.
func backdrop(foot: Vector2) -> void:
	if not live:
		return
	var seam := line()
	var hit := pulse()
	var dark: float = t-broke_at
	# 5콤보부터 박자에 맞춰 식탁에 따뜻한 기운이 살짝 돈다.
	if not judge.watch and judge.combo>=5 and heat<=0.05 and not reduced:
		fade(Rect2(0,seam,size.x,size.y-seam),Color(GOLD,0),Color(GOLD,0.11*hit))
	if heat>0.0:
		var hue := RED.lerp(GOLD,gold)
		var warm := RED.lerp(GOLD,0.3+0.5*gold)
		# 벽에는 밤 방송국 기운을 살짝 얹고, 식탁보는 아래로 갈수록 따뜻하게 밝힌다.
		draw_rect(Rect2(0,0,size.x,seam),Color(Palette.NIGHT,0.2*heat))
		fade(Rect2(0,seam,size.x,size.y-seam),Color(Palette.NIGHT,0.12*heat),Color(warm,(0.24+0.12*gold+0.09*hit)*heat))
		if not reduced:
			# 버거 뒤에서 천천히 도는 후광 빛줄기. 식탁 영역에만 닿아 윗벽을 어지럽히지 않는다.
			var center := Vector2(mid(),maxf(seam+56.0,foot.y-125.0))
			var rays := 10
			var spin := t*0.00038
			var ray_tone := Color(GOLD.lerp(LIGHT,0.45*gold),(0.14+0.09*gold+0.08*hit)*heat)
			for i in rays:
				var a0 := spin+TAU*i/rays
				var a1 := a0+TAU/(rays*2.3)
				var p1 := ray_end(center,Vector2.from_angle(a0),size.y*0.8,seam)
				var p2 := ray_end(center,Vector2.from_angle(a1),size.y*0.8,seam)
				if p1.distance_to(center)>8 and p2.distance_to(center)>8:
					draw_polygon(PackedVector2Array([center,p1,p2]),PackedColorArray([ray_tone,Color(ray_tone,0),Color(ray_tone,0)]))
			# 위에서 비추는 디너 무대 조명 셋. 한 박마다 번갈아 밝아진다.
			var beat_i := floori((t-judge.start)/judge.beat)
			for i in 3:
				var turn := posmod(beat_i+i,2)==0
				var at := Vector2(size.x*(0.18+0.32*i),-14.0)
				var far := at+Vector2(sin(t*0.0012+i*1.9)*0.32,1)*size.y*0.88
				var side_v := Vector2(size.x*0.18,0)
				var tone := Color(GOLD if i==1 else hue,(0.16+(0.16*hit if turn else 0.0))*heat)
				draw_polygon(PackedVector2Array([at-side_v*0.12,at+side_v*0.12,far+side_v,far-side_v]),PackedColorArray([tone,tone,Color(tone,0),Color(tone,0)]))
			# 슈퍼 피버에서는 황금 미러볼 빛 조각이 벽과 식탁을 돈다.
			for i in 22 if gold>0 else 0:
				var row := floori(i/6.0)
				var x := fposmod((i%6+0.5*(row%2))/6.0+t*0.000055,1.0)
				var at := Vector2(size.x*x,26+(size.y*0.64)*(0.08+0.21*row)+22*sin(PI*x))
				var s := Vector2(12*sin(PI*x),8)
				draw_set_transform(at,(x-0.5)*0.85)
				draw_rect(Rect2(-s/2,s),Color(GOLD.lerp(LIGHT,0.45),(0.26+0.38*hit*float(i%3==0))*gold*sin(PI*x)))
			draw_set_transform(Vector2.ZERO)
			# 양쪽 가장자리에서 박자에 맞춰 솟는 색종이. 가운데 레일 시야는 건드리지 않는다.
			var tones := [GOLD,RED,LIGHT]
			var rate := 2.0 if tier>1 else 1.0
			var u := fposmod((t-judge.start)/judge.beat*rate,1.0)
			for i in 16:
				var k := luck(i+7)
				var x := (8+40*k*u) if i%2 else (size.x-8-40*k*u)
				var s := (3.8+4.5*luck(i+60))*(1-u)*heat
				draw_set_transform(Vector2(x,size.y-58-(size.y-seam)*(0.2+0.68*luck(i+31))*ease_out(u)),u*5+i)
				draw_rect(Rect2(-s-1.5,-s-1.5,s*2+3,s*2+3),INK)
				draw_rect(Rect2(-s,-s,s*2,s*2),tones[i%3])
			draw_set_transform(Vector2.ZERO)
		# 카운터 턱을 따라 걸린 꼬마전구 가랜드. 피버에서 박자에 맞춰 번갈아 켜진다.
		bunting(seam,hit)
		# 양쪽 가장자리의 빛. 레일을 보고 있어도 곁눈으로 피버를 알 수 있다.
		for reach in [[0.0,30.0],[size.x,-30.0]]:
			var edge: float = reach[0]
			var inner: float = edge+reach[1]
			var glow := Color(hue,(0.36+0.32*hit)*heat)
			draw_polygon(PackedVector2Array([Vector2(edge,seam),Vector2(inner,seam),Vector2(inner,size.y),Vector2(edge,size.y)]),
				PackedColorArray([glow,Color(glow,0),Color(glow,0),glow]))
	if dark>=0 and dark<280 and not reduced:
		# 피버가 끊기면 조명이 잠깐 어두워진다.
		draw_rect(Rect2(0,0,size.x,size.y),Color(Palette.NIGHT.darkened(0.45),0.55*(1-dark/280.0)))
	if dark>=0 and dark<FALL and not reduced and broke_many>0:
		# 끊긴 콤보만큼 작은 재료들이 양옆으로 힘없이 떨어진다.
		for j in broke_many:
			var spin := luck(j*3+1)
			var u := clampf((dark-50*luck(j*5+2))/(FALL-50),0,1)
			if u<=0:
				continue
			var side_x := (30+62*luck(j*7+3)) if j%2 else (size.x-30-62*luck(j*7+3))
			var y := seam+48+70*spin-65*u+(size.y-seam+110)*u*u
			mini_prop(PROPS[j%PROPS.size()],Vector2(side_x,y),34+8*spin,(spin-0.5)*5.5*u,1-smoothstep(0.75,1.0,u))
	announce(seam)

# 카운터 턱을 따라 걸린 디너 꼬마전구
func bunting(seam: float, hit: float) -> void:
	var bulbs := 9
	var cord := PackedVector2Array()
	for i in 25:
		var u := i/24.0
		var sag := 10.0*absf(sin(PI*u*4))
		cord.append(Vector2(size.x*u,seam-1+sag))
	draw_polyline(cord,Color(INK,0.88*heat),2.8,true)
	var beat_i := 0 if reduced else floori((t-judge.start)/judge.beat)
	var palette := [GOLD,RED,LIGHT]
	for i in bulbs:
		var u := (i+0.5)/bulbs
		var sag := 10.0*absf(sin(PI*u*4))
		var at := Vector2(size.x*u,seam+sag+5)
		var lit := true if reduced else posmod(beat_i+i,2)==0
		var tone: Color = GOLD if gold>0.5 and i%2==0 else palette[i%3]
		var glow_a := (0.32+(0.34*hit if lit else 0.06))*heat
		draw_circle(at,17 if lit else 11,Color(tone,glow_a),true,-1,true)
		draw_circle(at,6.4,Color(INK,heat),true,-1,true)
		draw_circle(at,4.3,Color(tone.lightened(0.4 if lit else 0.0),heat),true,-1,true)

# 피버·슈퍼 피버·50콤보 알림. 레일과 버거 뒤로 빛이 훑고 지나간다.
func announce(seam: float) -> void:
	var age: float = t-surge_at
	if age<0 or age>=SURGE:
		return
	var tone := GOLD if tier>1 else (RED if tier==1 else LIGHT)
	if not reduced:
		var front := size.y-age*1.55
		fade(Rect2(0,maxf(seam,front-70),size.x,70),Color(tone,0),Color(tone,0.42*(1-age/SURGE)))
		fade(Rect2(0,maxf(seam,front),size.x,160),Color(tone,0.42*(1-age/SURGE)),Color(tone,0))
	var alpha := 1-smoothstep(SURGE-250,SURGE,age)
	var slam := 1.0 if reduced else 1+0.55*(1-ease_out(age/130))
	var fill := GOLD if tier>1 else (LIGHT if tier==1 else GOLD)
	var rim := INK if tier!=1 else RED.darkened(0.35)
	draw_set_transform(Vector2(mid(),seam+54),0.0 if reduced else -0.04,Vector2.ONE*slam)
	text(surge_says,Vector2.ZERO,52 if Cutin.span(surge_says)<4.6 else Cutin.fit(surge_says,size.x-48,44),Color(fill,alpha),Color(rim,alpha))
	draw_set_transform(Vector2.ZERO)

# 재료가 닿는 순간의 충격파, 불꽃, 그리고 피버에서 양옆으로 튀는 작은 재료들.
func flurry() -> void:
	if reduced:
		return
	var tones := [GOLD,RED,LIGHT]
	for b in booms:
		var age: float = t-b.at
		if age<0 or age>=BOOM:
			continue
		# 재료가 내려앉는 순간(DROP 직전)의 충격파와 불꽃
		var land_age := age-50.0
		if land_age>=0 and land_age<320.0:
			var u := land_age/320.0
			var at := Vector2(b.x,b.y)
			var tone := GOLD if b.exact else LIGHT
			var reach: float = (128.0 if b.exact else 86.0)+(22.0*b.tier)
			draw_set_transform(at,0,Vector2(1,0.26))
			if b.exact:
				draw_circle(Vector2.ZERO,24+reach*ease_out(u),Color(INK,0.65*(1-u)),false,8*(1-u)+2,true)
			draw_circle(Vector2.ZERO,24+reach*ease_out(u),Color(tone,0.92*(1-u)),false,5*(1-u)+1.5,true)
			draw_set_transform(Vector2.ZERO)
			var many: int = (6+2*b.tier) if b.exact else 3
			for j in many:
				var wing := -1.0 if j%2==0 else 1.0
				var spread := luck(b.seed+j*2.9)
				var ang := (-0.12-0.62*spread) if wing>0 else (PI+0.12+0.62*spread)
				var p: Vector2 = at+Vector2(wing*44.0,0)+Vector2.from_angle(ang)*(16+(72+34*spread+18*b.tier)*ease_out(u))+Vector2(0,36*u*u)
				var r: float = ((9.0 if b.exact else 5.5)+1.5*b.tier)*(1-u)
				if b.exact and j%2==0:
					star_pop(p,r,u*3.5+j,tones[j%3],1-u)
				else:
					draw_set_transform(p,u*4+j)
					draw_rect(Rect2(-r,-r,r*2,r*2),Color(INK,1-u))
					draw_rect(Rect2(-r+1.5,-r+1.5,r*2-3,r*2-3),Color(tone,1-u))
					draw_set_transform(Vector2.ZERO)
		# 피버에서는 양옆으로 만화 폭죽과 작은 재료들이 튄다.
		if b.tier<=0:
			continue
		for k in 1+int(b.tier):
			var v := (age-k*55)/240.0
			if v<=0 or v>=1:
				continue
			var wing := 1.0 if (k+int(b.seed))%2==0 else -1.0
			var at := Vector2(mid()+wing*(112+48*luck(b.seed+k*3)),clampf(b.y-24-56*k,line()+46,size.y-130))
			var turn: float = luck(b.seed+k*5)*TAU
			if v<0.58:
				bang(at,(20+12*luck(b.seed+k*7))*(0.5+0.5*ease_out(v*2.4)),turn,tones[k%3])
			for j in 8:
				var way := Vector2.from_angle(turn+TAU*j/8)
				draw_line(at+way*(18+28*v),at+way*(25+42*ease_out(v)),Color(tones[(k+1)%3],1-v),3.5*(1-v)+1,true)
		for j in int(b.tier):
			var v := age/BOOM
			var wing := 1.0 if (j+int(b.seed))%2==0 else -1.0
			var spin := luck(b.seed+j*13)
			var at := Vector2(mid()+wing*(96+(100+36*spin)*v),b.y-30-(size.y*(0.96+0.36*spin))*v*(1-v))
			var wide := (40.0+10*spin)*smoothstep(0,0.06,v)*(1-smoothstep(0.72,1.0,v))
			var prop_item: String = b.item if j==0 and b.item in PROPS else PROPS[int(b.seed+j)%PROPS.size()]
			mini_prop(prop_item,at,wide,wing*(1.8+5.0*spin)*v,1.0)

func mini_prop(item: String, at: Vector2, wide: float, angle: float, alpha: float) -> void:
	if wide<2 or alpha<=0.02:
		return
	var from := cell(item)
	var h := wide*from.size.y/from.size.x
	draw_set_transform(at,angle)
	draw_texture_rect_region(food,Rect2(-wide/2,-h/2,wide,h),from,Color(1,1,1,alpha))
	draw_set_transform(Vector2.ZERO)

# 맛난·명품 버거가 창가로 날아갈 때 반짝이는 꼬리를 남긴다.
func serve_trail(g: int, foot: Vector2, serve: float) -> void:
	if reduced:
		return
	var kind := grade(g)
	if kind not in [Grade.DELUXE,Grade.TASTY]:
		return
	var deluxe := kind==Grade.DELUXE
	var count := 6 if deluxe else 4
	for i in count:
		var back := serve-(i+1)*0.075
		if back<=0.02:
			continue
		var u := smoothstep(0,1,back)
		var p := foot.lerp(window()+Vector2(0,44),u)-Vector2(0,130*sin(PI*u))
		p += Vector2((luck(g*11+i)-0.5)*28,(luck(g*17+i)-0.5)*22)
		var fade_a := (1-float(i)/count)*(1-smoothstep(0.82,1.0,serve))
		star_pop(p,(11.0 if deluxe else 8.0)*(1-0.45*i/count),t*0.008+i,GOLD if deluxe or i%2==0 else LIGHT,fade_a)

# 콤보 숫자 아래의 피버 막대. 피버까지 금색이 차고, 피버에서는 산호색 위에 슈퍼 피버까지 다시 찬다.
func gauge() -> void:
	var bar := Rect2(28,size.y-59,68,5)
	var full := clampf(float(judge.combo)/FEVER if tier==0 else float(judge.combo-FEVER)/(SUPER-FEVER),0,1)
	draw_rect(bar.grow(2),INK)
	draw_rect(bar.grow(0.5),LIGHT if tier==0 else RED)
	draw_rect(Rect2(bar.position,Vector2(bar.size.x*full,bar.size.y)),GOLD.lightened(0.28*pulse()*gold))

func plate(foot: Vector2) -> void:
	draw_set_transform(foot+Vector2(0,2),0,Vector2(1,0.2))
	draw_circle(Vector2(0,34),150,Color(0.45,0.16,0.1,0.18),true,-1,true)
	draw_circle(Vector2.ZERO,146,INK,true,-1,true)
	draw_circle(Vector2(0,-6),140,LIGHT,true,-1,true)
	draw_circle(Vector2(0,-8),112,Color("8fd0c8"),false,7,true)
	draw_set_transform(Vector2.ZERO)

func bread(foot: Vector2) -> void:
	slab("D",foot+Vector2(0,-2),1,Vector2.ONE)

func slab(item: String, foot: Vector2, k: float, squash: Vector2, angle := 0.0) -> void:
	var from := cell(item)
	var to := from.size*K*k
	draw_set_transform(foot+Vector2(0,SINK.get(item,0.0)*K*k),angle,squash)
	draw_texture_rect_region(food,Rect2(-to.x/2,-to.y,to.x,to.y),from)
	draw_set_transform(Vector2.ZERO)

func stack(list: Array, foot: Vector2, k: float) -> void:
	var latest := float(demo_age) if demo_age>=0 else 99999.0
	var crooked := 0.0
	for n in list:
		latest = minf(latest,t-n.hit-DROP)
		crooked = maxf(crooked,absf(shift(n)))
	var press := 0.0 if reduced or latest<0 else wobble(latest,0.09)
	var sway := 0.0 if reduced else sin(t*0.006)*crooked*0.0011
	var y := -2.0
	slab("D",foot+Vector2(0,y),k,Vector2(1+press,1-press))
	y -= THICK.D*K*k*(1-press)
	for i in list.size():
		var n: Dictionary = list[i]
		var age: float = t-n.hit
		var at := foot+Vector2(shift(n)*k-y*sway,y)
		if age<DROP and not reduced:
			at.y = lerpf(carrier(n.group,foot),at.y,pow(age/DROP,2))
			slab(n.item,at,k,Vector2(0.94,1.08))
		else:
			slab(n.item,at,k,Vector2(1+press,1-press),clampf(shift(n)*0.0022,-0.12,0.12))
		y -= THICK[n.item]*K*k*(1-press)

func carrier(g: int, foot: Vector2) -> float:
	return foot.y-height(layers(g,t))-74*(1.0 if live else 0.8)

# 재료가 매달려 지나가는 줄. 가운데 표시와 겹칠 때 떨어뜨린다.
func rail(g: int, foot: Vector2) -> void:
	var y := carrier(g,foot)
	var wire := y-72
	var landed := height(layers(g,t))
	draw_line(Vector2(0,wire),Vector2(size.x,wire),INK,9,true)
	draw_line(Vector2(0,wire),Vector2(size.x,wire),PAPER,4,true)
	var x := mid()
	var soon := false
	for n in by_group[g]:
		var due: float = n.at-t
		if n.hit>=0 or absf(due)>size.x*0.8/paces[g]:
			continue
		var at := Vector2(x+side(n)*due*paces[g],y)
		var near := absf(due)<=judge.exact_ms
		soon = soon or near
		# 떨어질 자리의 그림자
		if absf(at.x-x)<120:
			draw_set_transform(Vector2(at.x,foot.y-landed+4),0,Vector2(1,0.16))
			draw_circle(Vector2.ZERO,70,Color(0.25,0.1,0.06,0.28*(1-absf(at.x-x)/120)),true,-1,true)
			draw_set_transform(Vector2.ZERO)
		var tall := cell(n.item).size.y*K
		draw_line(Vector2(at.x,wire),at-Vector2(0,tall*0.7),INK,5,true)
		draw_circle(Vector2(at.x,wire),9,INK,true,-1,true)
		draw_circle(Vector2(at.x,wire),5.5,RED if n.kind=="trap" else GOLD,true,-1,true)
		slab(n.item,at,1,Vector2.ONE,0.0 if reduced else 0.05*sin(t*0.012+n.at))
	var mark := GOLD if soon or demo_age>=0 and demo_age<130 else LIGHT.lerp(GOLD,on_beat())
	var gap := 7.0*on_beat()
	for way in [-1,1]:
		var tip := Vector2(x+way*4,wire)
		var arrow := PackedVector2Array([Vector2(x-11,wire+way*(22+gap)),Vector2(x+11,wire+way*(22+gap)),Vector2(x,wire+way*(7+gap))])
		draw_colored_polygon(arrow,mark)
		arrow.append(arrow[0])
		draw_polyline(arrow,INK,3,true)
	# 첫 주문에서는 누를 때를 글자로도 알려 준다.
	if g==0 and live and soon:
		text(tr("JUDGE_TAP_NOW"),Vector2(x,wire-44),34,RED,LIGHT)

func window() -> Vector2:
	var k := size.x/1024.0
	return Vector2(820*k,line()-SEAM*k+366*k)

func guest(g: int) -> void:
	var pose := 0
	var hop := 0.0
	var cheer_kind := 0   # 2: 명품, 1: 맛난, -1: 실수
	var cheer_u := 0.0
	var bounds: Array = judge.groups[g]
	var since: float = t-bounds[0]
	var span := judge.beat*2
	# 앞 버거를 받고 두 박 동안 반응한다.
	if g>0 and judge.continues(g-1) and since<span or t>=judge.ending:
		var last := g if t>=judge.ending else g-1
		var kind := grade(last)
		cheer_u = clampf((t-judge.ending)/span if t>=judge.ending else since/span,0,1)
		if kind==Grade.DELUXE:
			pose = 3
			cheer_kind = 2
			hop = absf(sin(t*0.015))*14 if not reduced else 0.0
		elif kind==Grade.TASTY:
			pose = 2
			cheer_kind = 1
			hop = absf(sin(t*0.013))*10 if not reduced else 0.0
		elif kind==Grade.WOBBLY:
			pose = 4
			hop = absf(sin(t*0.011))*6 if not reduced else 0.0
		else:
			pose = 5
			cheer_kind = -1
	elif t>bounds[1]-judge.beat*2:
		pose = 1
		hop = 5.0*pulse()*heat if not reduced else 0.0
	elif tier>0:
		# 피버 동안 손님도 박자에 맞춰 응원한다.
		pose = 2 if tier>1 else 4
		hop = (8.0 if tier>1 else 4.5)*pulse() if not reduced else 0.0
	var s := size.x/1024.0
	var k := s*0.56
	var from: Rect2 = POSES[pose]
	from.size.y *= 0.74
	var at := window()
	# 창문 안쪽의 배경 빛. 명품·맛난 버거에는 환하게 빛나고 실패에는 차분히 식는다.
	var halo_at := at+Vector2(0,-105*s)
	if cheer_kind>0:
		var glow_a := (1-smoothstep(0.65,1.0,cheer_u))*(0.55 if cheer_kind>1 else 0.36)
		draw_circle(halo_at,118*s,Color(GOLD if cheer_kind>1 else LIGHT,glow_a),true,-1,true)
		draw_circle(halo_at,78*s,Color(LIGHT,glow_a*0.8),true,-1,true)
	elif cheer_kind<0:
		var gloom := (1-smoothstep(0.65,1.0,cheer_u))*0.32
		draw_circle(halo_at,110*s,Color(Palette.NIGHT,gloom),true,-1,true)
	elif heat>0.0:
		draw_circle(halo_at,108*s,Color(GOLD.lerp(LIGHT,0.4),(0.16+0.14*pulse())*heat),true,-1,true)
	draw_texture_rect_region(guest_art,Rect2(at.x-from.size.x*k*0.54,at.y-from.size.y*k-hop,from.size.x*k,from.size.y*k+hop),from)
	# 창틀의 아래 턱이 몸을 가린다.
	var sill := Rect2(612,364,412,60)
	draw_texture_rect_region(diner,Rect2(sill.position*s+Vector2(0,line()-SEAM*s),sill.size*s),sill)
	# 명품·맛난 버거를 받으면 창틀 둘레로 작은 별이 터진다.
	if cheer_kind>0 and not reduced:
		var burst_u := clampf(cheer_u/0.75,0,1)
		if burst_u<1.0:
			var count := 7 if cheer_kind>1 else 4
			var tones := [GOLD,RED,LIGHT]
			for i in count:
				var ang := -PI*(0.08+0.84*i/maxi(1,count-1))
				var dist := (102.0+(58.0 if cheer_kind>1 else 36.0)*ease_out(burst_u))*s
				var p := halo_at+Vector2.from_angle(ang)*dist
				var r := (11.0 if cheer_kind>1 else 8.0)*(1-burst_u*0.7)
				star_pop(p,r,t*0.008+i,tones[i%3],1-smoothstep(0.6,1.0,burst_u))

# 주문표. 여기 없는 것은 보내야 한다.
func ticket(g: int) -> void:
	var foods: Array = by_group[g].filter(func(n): return n.kind!="trap")
	var wide := 116.0
	var sum: float = THICK.D
	for n in foods:
		sum += THICK[n.item]
	var k := minf(0.31,(line()-70)/sum)
	var tall := sum*k+34
	var top := maxf(12.0,line()*0.5-tall/2)
	var card := Rect2(22,top,wide,tall)
	draw_rect(card.grow(3),INK)
	draw_rect(card,LIGHT)
	draw_circle(Vector2(card.get_center().x,top),7,INK,true,-1,true)
	draw_circle(Vector2(card.get_center().x,top),4,RED,true,-1,true)
	var y := card.end.y-12
	var x := card.get_center().x
	tiny("D",Vector2(x,y),k)
	y -= THICK.D*k
	for n in foods:
		var ghost: bool = n.missed or t>n.at+judge.window_ms and n.hit<0
		tiny(n.item,Vector2(x,y),k,Color(1,1,1,0.25) if ghost else Color.WHITE)
		y -= THICK[n.item]*k

func tiny(item: String, foot: Vector2, k: float, color := Color.WHITE) -> void:
	var from := cell(item)
	var to := from.size*k
	draw_texture_rect_region(food,Rect2(foot.x-to.x/2,foot.y-to.y+SINK.get(item,0.0)*k,to.x,to.y),from,color)

func trophy() -> void:
	# 결과의 TV. 마지막 탑과 단골손님을 함께 보여 준다.
	var best: int = before.get("group",judge.groups.size()-1)
	var list := layers(best,judge.end)
	var k := minf(1.0,(size.y*0.8)/(height(list)+40))
	var foot := Vector2(mid()-size.x*0.08,size.y*0.93)
	plate(foot)
	t = judge.end
	stack(list,foot,k)
	var glad: bool = before.get("glad",true)
	var from: Rect2 = POSES[3 if glad else 5]
	var s := size.y*0.5/from.size.y
	draw_texture_rect_region(guest_art,Rect2(size.x*0.68,size.y*0.94-from.size.y*s,from.size.x*s,from.size.y*s),from)
