extends "res://game/arcade/arcade_stage.gd"

# 왁뿌볼 뿌시기. 원이 자리에 겹칠 때 누르면 그 자리부터 왁스가 갈라지고, 마지막 한 방에 속의 말랑이가 튀어나온다.
const DESK := "res://art/arcade/desk.png"
const WAX := "res://art/arcade/wax.png"
const SEAM := 574.0
const BALL := 451.0      # 원화 속 볼의 반지름
const MIDDLE := Vector2(512,511)
const FALL := 950.0
var desk: Texture2D = load(DESK)
var wax: Texture2D = load(WAX)
var kinds: Array[Array] = []        # 깨지는 모양 세 가지. 볼마다 돌려 쓴다.
var group := -1
var shards: Array = []
var centers := PackedVector2Array()
var cracked := PackedFloat32Array()  # 금이 간 정도 0~1
var gone := PackedInt32Array()       # 떨어지기 시작한 시각. 붙어 있으면 -1
var push := PackedVector2Array()
var crumb := 0
var toys: Array = Toys.ORDER.duplicate()
var kept: Array[int] = []            # 이번 판에서 얻은 말랑이

func setup(play: Judge) -> void:
	super(play)
	if kinds.is_empty():
		for i in 3:
			kinds.append(fracture(i*17+3))
	kept.clear()
	group = -1

func middle() -> Vector2:
	return Vector2(mid(),size.y*(0.56 if live else 0.53))

func radius() -> float:
	return minf(size.x*0.37,size.y*0.36)

# 원을 불규칙한 조각으로 나눈다. 좌표는 볼 반지름을 1로 본다.
static func fracture(from: int) -> Array:
	var seeds := PackedVector2Array([Vector2(0.06,-0.04)])
	for step in [[5,0.36],[10,0.69],[14,0.94]]:
		for i in step[0]:
			var angle: float = TAU*(i+0.5*luck(from+i*3.1+step[0]))/step[0]+from
			seeds.append(Vector2.from_angle(angle)*step[1]*(0.88+0.2*luck(from*2+i*7.7+step[0])))
	var rim := PackedVector2Array()
	for i in 60:
		rim.append(Vector2.from_angle(TAU*i/60)*1.003)
	var cells := []
	for i in seeds.size():
		var cell := rim
		for j in seeds.size():
			if i==j:
				continue
			cell = cut(cell,(seeds[i]+seeds[j])/2,seeds[j]-seeds[i])
		if cell.size()<3:
			continue
		var rough := roughen(cell)
		cells.append(rough if not Geometry2D.triangulate_polygon(rough).is_empty() else cell)
	return cells

static func cut(cell: PackedVector2Array, at: Vector2, away: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in cell.size():
		var a := cell[i]
		var b := cell[(i+1)%cell.size()]
		var da := (a-at).dot(away)
		var db := (b-at).dot(away)
		if da<=0:
			out.append(a)
		if da*db<0:
			out.append(a.lerp(b,da/(da-db)))
	return out

# 이웃한 두 조각이 같은 모서리를 똑같이 꺾도록 모서리의 가운데 좌표로 꺾는 정도를 정한다.
static func roughen(cell: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in cell.size():
		var a := cell[i]
		var b := cell[(i+1)%cell.size()]
		out.append(a)
		if a.distance_to(b)<0.13:
			continue
		var c := (a+b)/2
		var side := (b-a).orthogonal()*(1 if a.x<b.x else -1)
		for u in [1/3.0,2/3.0]:
			var p := a.lerp(b,u)
			# 자리만으로 정해지는 매끄러운 값이라 계산이 조금 달라도 두 조각이 맞물린다.
			out.append(p+side*sin(p.x*47+p.y*83+c.x*19)*0.13)
	return out

func spot(note: Dictionary) -> Vector2:
	if note.smash:
		return Vector2.ZERO
	var order := 0
	for n in judge.notes:
		if n.group==note.group:
			if n==note:
				break
			order += 1
	return Vector2.from_angle(order*2.4+note.group*1.3-1.2)*0.5

func aim(point: Vector2) -> Vector2:
	return (point-middle())/radius()

# 묶음이 바뀌거나 되감으면 지금까지의 판정으로 볼을 다시 만든다.
func load_ball(g: int) -> void:
	group = g
	shards = kinds[g%3]
	centers.clear()
	cracked.resize(shards.size())
	gone.resize(shards.size())
	push.resize(shards.size())
	cracked.fill(0)
	gone.fill(-1)
	for cell in shards:
		var sum := Vector2.ZERO
		for p in cell:
			sum += p
		centers.append(sum/cell.size())
	for n in judge.notes:
		if n.group==g and n.hit>=0 and n.hit<=t:
			crack(n,n.hit)

func crack(note: Dictionary, ms: int) -> void:
	var at: Vector2 = note.get("point",spot(note))
	var many := shards.size()
	if not note.smash:
		var taps := 0
		for n in judge.notes:
			taps += int(n.group==note.group and not n.smash)
		many = maxi(1,roundi((17.0 if absi(note.hit-note.at)<=Judge.EXACT else 11.0)/maxi(1,taps)))
	var order := range(shards.size())
	order.sort_custom(func(a,b): return centers[a].distance_squared_to(at)<centers[b].distance_squared_to(at))
	for i in order:
		if gone[i]>=0:
			continue
		if many>0:
			many -= 1
			chip(i,at,ms,1.5 if note.smash else 0.8)
		elif centers[i].distance_to(at)<0.62:
			cracked[i] = 1.0

func chip(i: int, at: Vector2, ms: int, power: float) -> void:
	gone[i] = ms
	var away := (centers[i]-at)
	away = away.normalized() if away.length()>0.02 else Vector2.from_angle(luck(i)*TAU)
	push[i] = (away+Vector2(0,-0.75))*(270+260*luck(i*3+ms))*power

func react(events: Array[Dictionary], ms: int) -> void:
	for event in events:
		if event.what=="hit" and event.note.group==group:
			crack(event.note,ms)
		elif event.what=="tail" and event.note.group==group:
			var burst: Dictionary = event.note.duplicate()
			burst.hit = burst.at
			crack(burst,ms)

func rewound() -> void:
	kept = kept.slice(0,range(judge.group_of(t)).filter(judge.clean).size())
	group = -1

func refresh(ms: int) -> void:
	super(ms)
	if not judge:
		return
	var g := judge.group_of(ms)
	if g!=group:
		load_ball(g)
	# 꾹 누르는 동안 조각이 하나씩 바스러진다.
	for n in judge.notes:
		if n.group==g and n.held!=-100 and ms-crumb>95:
			crumb = ms
			var at: Vector2 = n.get("point",spot(n))
			var near := -1
			for i in shards.size():
				if gone[i]<0 and (near<0 or centers[i].distance_to(at)<centers[near].distance_to(at)):
					near = i
			if near>=0 and gone.count(-1)>9:
				chip(near,at,ms,0.55)

func smash_note(g: int) -> Dictionary:
	for i in range(judge.notes.size()-1,-1,-1):
		if judge.notes[i].group==g and judge.notes[i].smash:
			return judge.notes[i]
	return {}

func _draw() -> void:
	if not judge or group<0 and not still:   # 첫 시각을 받기 전에는 볼이 없다.
		return
	room(desk,SEAM)
	if still:
		trophy()
		return
	var c := middle()
	var r := radius()
	shelf_row()
	if t<judge.ending:
		var bounds: Array = judge.groups[group]
		var last := smash_note(group)
		var open: bool = last.hit>=0 and last.hit<=t
		var leave := 0.0 if reduced and not open else clampf((t-(bounds[1]-judge.beat))/judge.beat,0,1)
		ball(group,1.0 if group==0 else arrive(bounds[0]),leave,open)
		if group+1<judge.groups.size() and t>=bounds[1]-judge.beat:
			fresh_ball(group+1,arrive(bounds[1]))
	# 떨어지는 조각은 볼 앞에 그린다.
	for i in shards.size():
		var age := t-gone[i]
		if gone[i]>=0 and age>=0 and age<FALL and not reduced:
			var u := age/1000.0
			var at := c+push[i]*u+Vector2(0,1500*u*u)
			piece(i,at,r*(1-0.25*u),(luck(i*5)-0.5)*11*u,tint(group),1-smoothstep(0.7,0.95,u))
	burst(c,r)
	if t<judge.ending:
		cues(c,r)

func arrive(at: float) -> float:
	return 1.0 if reduced else ease_out((t-at+judge.beat)/judge.beat)

func tint(g: int) -> Color:
	return Color(Toys.LIST[toys[g%toys.size()]].wax)

func shadow(at: Vector2, wide: float) -> void:
	draw_set_transform(at,0,Vector2(1,0.2))
	draw_circle(Vector2.ZERO,wide,Color(0.13,0.12,0.3,0.24),true,-1,true)
	draw_set_transform(Vector2.ZERO)

func ball(g: int, enter: float, leave: float, open: bool) -> void:
	var c := middle()
	var r := radius()
	var toy: int = toys[g%toys.size()]
	var last := smash_note(g)
	var slide := Vector2((enter-1)*size.x*0.9,0)
	if not open and leave>0:
		slide.x = leave*leave*size.x
	var hit_age := 99999.0
	for n in judge.notes:
		if n.group==g and n.hit>=0 and n.hit<=t:
			hit_age = minf(hit_age,t-n.hit)
	var bump := 0.0 if reduced else wobble(hit_age,0.055)
	if open:
		# 왁스가 다 떨어지면 말랑이가 튀어 올랐다가 책상에 앉는다.
		var age: float = t-last.hit
		var up := 0.0 if reduced else 74*sin(PI*clampf(age/360,0,1))
		var squash := 0.0 if reduced else wobble(age-330,0.2) if age>330 else -0.14*sin(PI*clampf(age/330,0,1))
		var foot := c+Vector2(0,r*0.86-up)
		var wide := r*1.36
		if judge.clean(g) and leave>0:
			foot = foot.lerp(shelf_spot(),smoothstep(0,1,leave))-Vector2(0,90*sin(PI*leave))
			wide = lerpf(wide,38,smoothstep(0,1,leave))
		else:
			foot.x += leave*leave*size.x
		if leave<0.05:
			shadow(c+Vector2(0,r*0.87),r*0.7)
		Toys.draw(self,toy,foot,wide,Vector2(1+squash,1-squash))
		return
	shadow(c+slide+Vector2(0,r*0.98),r*0.82)
	var roll := slide.x/r
	var at := c+slide
	draw_circle(at,r*0.985,tint(g).darkened(0.32),true,-1,true)
	draw_circle(at,r*0.985,INK,false,5,true)
	Toys.draw(self,toy,at+Vector2(0,r*0.72),r*1.3,Vector2(1+bump,1-bump))
	for i in shards.size():
		if gone[i]<0:
			var apart := centers[i]*(2.4 if cracked[i]>0 else 0.0)
			piece(i,at+apart,r*(1+bump),roll,tint(g),1.0,cracked[i]>0)

func fresh_ball(g: int, enter: float) -> void:
	var r := radius()
	var at := middle()+Vector2((enter-1)*size.x*0.9,0)
	shadow(at+Vector2(0,r*0.98),r*0.82)
	draw_set_transform(at,(enter-1)*size.x*0.9/r,Vector2.ONE*r/BALL)
	draw_texture(wax,-MIDDLE,tint(g))
	draw_set_transform(Vector2.ZERO)

func piece(i: int, at: Vector2, k: float, angle: float, color: Color, alpha := 1.0, edge := false) -> void:
	var cell: PackedVector2Array = shards[i]
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	# 떨어지는 조각은 제 가운데를 축으로 돈다.
	var falling := gone[i]>=0
	for p in cell:
		points.append(at+(centers[i]*k+((p-centers[i])*k).rotated(angle) if falling else (p*k).rotated(angle)))
		uv.append((MIDDLE+p*BALL)/1024.0)
	draw_polygon(points,PackedColorArray([Color(color,alpha)]),uv,wax)
	if edge or falling:
		points.append(points[0])
		draw_polyline(points,Color(INK,alpha*(1.0 if falling else 0.85)),2.6 if falling else 2.0,true)

# 누른 자리에서 금이 번쩍 뻗고 부스러기가 튄다.
func burst(c: Vector2, r: float) -> void:
	if reduced:
		return
	for i in range(maxi(0,judge.next-6),mini(judge.notes.size(),judge.next+3)):
		var n := judge.notes[i]
		var age: int = t-n.hit
		if n.hit<0 or age<0 or age>520 or n.kind=="trap":
			continue
		var at: Vector2 = c+n.get("point",spot(n))*r
		var sharp := absi(n.hit-n.at)<=Judge.EXACT
		if age<170 and not n.smash:
			var grow := ease_out(age/80.0)
			for j in 6:
				var way := TAU*j/6+luck(n.at+j)
				var far := r*(0.24+0.26*luck(n.at*2+j))*grow
				var knee := at+Vector2.from_angle(way)*far*0.5
				draw_polyline(PackedVector2Array([at,knee,knee+Vector2.from_angle(way+0.6*(luck(j+n.at)-0.5)*2)*far*0.6]),Color(INK,1-age/170.0),4.0*(1-age/200.0),true)
		var many := 26 if n.smash else 11 if sharp else 6
		for j in many:
			var u := age/520.0
			var way := TAU*luck(n.at+j*1.7)
			var speed := (0.55 if n.smash else 0.3)*r*(0.6+luck(j*2.3))
			var p := at+Vector2.from_angle(way)*speed*4*u*(1-0.4*u)+Vector2(0,330*u*u)
			var s := (4+6*luck(j*5.1))*(1-u)
			draw_set_transform(p,way+u*7)
			draw_rect(Rect2(-s,-s*0.7,s*2,s*1.4),tint(n.group))
			draw_rect(Rect2(-s,-s*0.7,s*2,s*1.4),INK,false,1.6)
			draw_set_transform(Vector2.ZERO)

# 다음에 누를 자리. 밖의 원이 줄어들어 안쪽 원과 겹치는 순간이 박자다.
func cues(c: Vector2, r: float) -> void:
	var lead := judge.beat*2
	var first := true
	for i in range(judge.next,judge.notes.size()):
		var n := judge.notes[i]
		var due: int = n.at-t
		if due>lead:
			break
		if n.group!=group and due>judge.beat:
			continue
		if n.hit>=0 and n.held==-100 or n.missed:
			continue
		var u := clampf(1-due/lead,0,1)
		var near := first
		first = false
		var alpha := smoothstep(0,0.25,u)*(1.0 if near else 0.5)
		var at := c+spot(n)*r
		var color := Color(RED if n.smash else GOLD,alpha)
		if n.smash:
			ring(at,r*1.04+(1-u)*r*0.55,color,7)
			continue
		draw_circle(at,24,Color(LIGHT,0.9*alpha),true,-1,true)
		draw_circle(at,24,Color(INK,alpha),false,4,true)
		draw_circle(at,9,color,true,-1,true)
		if n.held==-100:
			ring(at,24+(1-u)*64,color,6)
	# 꾹 누르고 있는 자리에는 남은 길이를 둥글게 채운다.
	for n in judge.notes:
		if n.held!=-100:
			var at: Vector2 = c+n.get("point",spot(n))*r
			draw_circle(at,34,Color(INK,0.85),false,14,true)
			draw_arc(at,34,-PI/2,-PI/2+TAU*clampf(float(t-n.at)/(n.until-n.at),0,1),40,GOLD,9,true)
		elif n.kind=="hold" and n.hit<0 and not n.missed and n.at-t<lead and n.at>=t and n.group==group:
			text("꾹",c+spot(n)*r+Vector2(0,-46),22,LIGHT,INK)

func shelf_spot() -> Vector2:
	var k := size.x/1024.0
	return Vector2(66*k+40+24*mini(3,kept.size()),line()-SEAM*k+212*k)

func shelf_row() -> void:
	var k := size.x/1024.0
	var top := line()-SEAM*k
	if not live or kept.is_empty():
		return
	# 얻은 말랑이는 선반의 병 옆에 쌓는 대신 방 가운데 벽에 나란히 붙인다.
	for i in kept.size():
		var x := mid()-62+(i%6)*27.0
		Toys.draw(self,kept[i],Vector2(x,top+150*k+(i/6)*34),25)

func trophy() -> void:
	# 결과의 TV. 이번에 꺼낸 말랑이를 늘어놓는다.
	var got: Array = before.get("toys",[])
	if got.is_empty():
		var r := radius()*0.8
		draw_set_transform(middle(),0,Vector2.ONE*r/BALL)
		draw_texture(wax,-MIDDLE,tint(0))
		draw_set_transform(Vector2.ZERO)
		return
	var row := mini(4,ceili(sqrt(got.size()*1.7)))
	var rows := ceili(got.size()/float(row))
	var wide := minf(size.x*0.86/row,size.y*0.72/rows)
	for i in got.size():
		var in_row := mini(row,got.size()-(i/row)*row)
		var at := Vector2(mid()+(i%row-(in_row-1)/2.0)*wide,size.y*0.58+(i/row-(rows-1)/2.0)*wide*0.86+wide*0.4)
		shadow(at,wide*0.4)
		Toys.draw(self,got[i],at,wide*0.88)
