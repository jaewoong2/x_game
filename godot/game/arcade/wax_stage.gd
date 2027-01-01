extends "res://game/arcade/arcade_stage.gd"

# 왁뿌볼 뿌시기. 비닐에 싸인 말랑한 볼을 누르면 움푹 들어가고, 겉의 왁스가 바삭하게 갈라져 틈으로 속 색이 보인다.
# 조각은 볼에 붙어 있다가 마지막 한 방에 비닐과 함께 터지고 말랑이가 튀어나온다.
const DESK := "res://art/arcade/desk.png"
const SKINS := "res://art/arcade/wax_skins.png"   # 겉면 무늬 네 칸
const SHINE := "res://art/arcade/wax_shine.png"   # 테두리, 그림자, 비닐의 반짝임
const KNOT := "res://art/arcade/wax_knot.png"
const SEAM := 574.0
const CLEAN := 376.0     # 창문과 선반 아래, 빈 벽이 시작하는 높이
const BALL := 0.44       # shine 원화 너비를 1로 볼 때 볼의 반지름
const SKIN := 0.232      # skins 원화 너비를 1로 볼 때 한 칸 속 볼의 반지름
const RINGS := 6
const TURNS := 36
const SPLIT := 24        # 왁스가 갈라지는 조각 수
const LEFT := 0.2        # 손을 떼도 남는 찌그러짐
const PRESS := 110       # 톡 친 손가락이 눌러 주는 시간
const HOLD_RING := 64.0  # 꾹의 남은 길이. 손가락에 가리지 않게 크게 그린다.
const NOBODY := -99     # 손가락이 떠난 자국
const FALL := 900.0
# 살색은 피부처럼 보여서 쓰지 않는다. inside는 갈라진 틈으로 보이는 속 색이다.
const TASTES := [
	{"name":"WAX_COTTON","inside":Color("eef4f8"),"crumbs":[Color("ffb3d9"),Color("ffe98a"),Color("8fd3ff")]},
	{"name":"WAX_MINT","inside":Color("a6f2cf"),"crumbs":[Color("5a3529"),Color("7ff0cf")]},
	{"name":"WAX_APPLE","inside":Color("f1f8b6"),"crumbs":[Color("84d63f"),Color("ecffb8")]},
	{"name":"WAX_COOKIE","inside":Color("d8ec88"),"crumbs":[Color("8a5638"),Color("c9e06a")]}]
var desk: Texture2D
var skins: Texture2D = load(SKINS)
var shine: Texture2D = load(SHINE)
var knot: Texture2D = load(KNOT)
var kinds: Array = []                # 갈라지는 모양 세 가지. 볼마다 돌려 쓴다.
var group := -1
var plates: Array = []
var softened: Array[PackedVector2Array] = []
var plate_faces: Array[PackedInt32Array] = []
var soft_faces: Array[PackedInt32Array] = []
var centers := PackedVector2Array()
var harm := PackedFloat32Array()     # 조각마다 벌어진 정도. 0이면 멀쩡하다.
var since := PackedInt32Array()      # 마지막으로 벌어진 시각
var presses: Array[Dictionary] = []  # 볼을 누른 자국 {at, ms, until, left, id}
var kneaded := 0
var disc := PackedVector2Array()     # 볼을 덮는 그물. 반지름 1
var faces := PackedInt32Array()
var tastes: Array[int] = []
var toys: Array = Toys.ORDER.duplicate()
var kept: Array[int] = []            # 이번 판에서 얻은 말랑이

func _init(installed := {}) -> void:
	super()
	desk = load(installed.get(DESK,DESK))

func setup(play: Judge) -> void:
	super(play)
	if kinds.is_empty():
		for i in 3:
			kinds.append(fracture(i*17+3))
		weave()
	kept.clear()
	group = -1

func weave() -> void:
	disc.append(Vector2.ZERO)
	for ring_ in range(1,RINGS+1):
		for i in TURNS:
			disc.append(Vector2.from_angle(TAU*i/TURNS)*ring_/RINGS)
	for i in TURNS:
		var j := (i+1)%TURNS
		faces.append_array([0,1+i,1+j])
		for ring_ in RINGS-1:
			var a := 1+ring_*TURNS
			faces.append_array([a+i,a+TURNS+i,a+TURNS+j,a+i,a+TURNS+j,a+j])

func middle() -> Vector2:
	return Vector2(mid(),size.y*(0.56 if live else 0.53))

func radius() -> float:
	return minf(size.x*0.37,size.y*0.36)

# 원을 각진 작은 판으로 나눈다. 좌표는 볼 반지름을 1로 본다.
static func fracture(from: int) -> Array:
	var seeds := PackedVector2Array()
	for i in SPLIT:
		# 해바라기 씨 배열을 흔들어 크기가 비슷하면서도 불규칙하게 놓는다.
		var way := i*2.39996+from+0.7*(luck(from+i*3.1)-0.5)
		seeds.append(Vector2.from_angle(way)*sqrt((i+0.5)/SPLIT)*(0.9+0.14*luck(from*2+i*7.7)))
	var rim := PackedVector2Array()
	for i in 60:
		rim.append(Vector2.from_angle(TAU*i/60))
	var cells := []
	for i in seeds.size():
		var cell := rim
		for j in seeds.size():
			if i!=j:
				cell = cut(cell,(seeds[i]+seeds[j])/2,seeds[j]-seeds[i])
		cells.append(cell)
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
	plates = kinds[g%kinds.size()]
	presses.clear()
	centers.clear()
	softened.clear()
	plate_faces.clear()
	soft_faces.clear()
	harm.resize(plates.size())
	since.resize(plates.size())
	harm.fill(0)
	since.fill(-9999)
	# 꾹 누른 자국에서 꼭짓점이 겹칠 수 있어, 휘기 전의 판에서 삼각형을 정해 둔다.
	for cell in plates:
		var soft := soften(cell)
		softened.append(soft)
		plate_faces.append(Geometry2D.triangulate_polygon(cell))
		soft_faces.append(Geometry2D.triangulate_polygon(soft))
		var sum := Vector2.ZERO
		for p in cell:
			sum += p
		centers.append(sum/cell.size())
	for n in judge.notes:
		if n.group==g and n.hit>=0 and n.hit<=t:
			crack(n,n.hit)

# 누른 자리에서 가까운 판일수록 크게 벌어진다. 이미 갈라진 곳을 또 누르면 더 잘게 벌어진다.
func crack(note: Dictionary, ms: int) -> void:
	var at: Vector2 = note.get("point",spot(note))
	var sharp := absi(note.hit-note.at)<=judge.exact_ms
	if not note.smash:
		press(at,ms,note.until if note.kind=="hold" else ms+PRESS,LEFT)
		crush(at,ms,0.74 if sharp else 0.56,0.62 if sharp else 0.42)

func crush(at: Vector2, ms: int, wide: float, power: float) -> void:
	for i in plates.size():
		var near := 1-centers[i].distance_to(at)/wide
		if near>0:
			harm[i] = minf(1,harm[i]+power*(0.35+0.65*near))
			since[i] = ms

func press(at: Vector2, ms: int, until: int, left: float) -> void:
	presses.append({"at":at.limit_length(0.8),"ms":ms,"until":until,"left":left,"id":NOBODY})

# 손가락이 닿은 동안은 눌린 채로 있고 끌면 자국이 따라온다. 박자에 안 맞아도 볼은 말랑하게 눌린다.
func grip(id: int, at: Vector2, ms: int) -> void:
	var last: Dictionary = presses[-1] if not presses.is_empty() else {}
	if last.is_empty() or last.ms!=ms:
		if judge.group_of(ms)!=group:
			return
		press(at,ms,ms+PRESS,0.0)
		last = presses[-1]
	last.id = id
	last.until = 1<<30

func drag(id: int, at: Vector2) -> void:
	for p in presses:
		if p.id==id:
			p.at = p.at.lerp(at.limit_length(0.8),0.5)

func let_go(id: int, ms: int) -> void:
	for p in presses:
		if p.id==id:
			p.id = NOBODY
			p.until = maxi(ms,p.ms+70)

func react(events: Array[Dictionary], ms: int) -> void:
	for event in events:
		if event.what in ["hit","tail"] and event.note.group==group:
			if event.what=="hit":
				crack(event.note,ms)
			else:
				crush(event.note.get("point",spot(event.note)),ms,0.95,0.6)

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
	# 꾹 누르는 동안 자국 둘레가 계속 바스러진다.
	for n in judge.notes:
		if n.group==g and n.held!=-100 and absi(ms-kneaded)>85:
			kneaded = ms
			var where: Vector2 = n.get("point",spot(n))
			for p in presses:
				if p.id!=NOBODY:
					where = p.at
			crush(where+Vector2.from_angle(ms)*0.22,ms,0.34,0.16)

func smash_note(g: int) -> Dictionary:
	for i in range(judge.notes.size()-1,-1,-1):
		if judge.notes[i].group==g and judge.notes[i].smash:
			return judge.notes[i]
	return {}

# ---------- 말랑한 모양 ----------
# 자국 하나가 지금 얼마나 깊은지. 누르는 순간 쑥 들어가고, 떼면 출렁이며 돌아와 조금 남는다.
func depth(p: Dictionary) -> float:
	var age: float = t-p.ms
	if age<0:
		return 0.0
	var into := ease_out(age/70.0)
	if t<=p.until:
		return into*(0.6 if reduced else 1.0)
	var after: float = t-p.until
	if reduced:
		return p.left
	return p.left+(into-p.left)*exp(-after*0.0085)*cos(after*0.019)

# 지금의 자국을 모두 더한 모양으로 점을 옮긴다. 자국 쪽으로 오므라들고 둘레는 밀려나 부푼다.
func dents() -> Array:
	var list := []
	var sum := 0.0
	for p in presses:
		var deep := depth(p)
		if absf(deep)>0.01:
			list.append([p.at,deep])
			sum += deep
	return [list,clampf(sum,-0.6,1.7)]

func bend(points: PackedVector2Array, shape: Array) -> PackedVector2Array:
	var out := points.duplicate()
	var flat: float = shape[1]
	for i in out.size():
		var p := points[i]
		var moved := p
		for dent in shape[0]:
			var d: Vector2 = p-dent[0]
			var far := d.length()
			moved -= d*0.6*dent[1]*exp(-far*far/0.15)
			moved += d*0.15*dent[1]*exp(-(far-0.75)*(far-0.75)/0.09)
		# 눌린 만큼 옆으로 퍼지고 바닥은 책상에 붙어 있다.
		out[i] = Vector2(moved.x*(1+0.075*flat),1-(1-moved.y)*(1-0.1*flat))
	return out

func arrive(at: float) -> float:
	return 1.0 if reduced else ease_out((t-at+judge.beat)/judge.beat)

func flavor(g: int) -> int:
	return g%TASTES.size() if tastes.is_empty() else tastes[g%tastes.size()]

func taste(g: int) -> Dictionary:
	return TASTES[flavor(g)]

func shadow(at: Vector2, wide: float) -> void:
	draw_set_transform(at,0,Vector2(1,0.2))
	draw_circle(Vector2.ZERO,wide,Color(0.13,0.12,0.3,0.24),true,-1,true)
	draw_set_transform(Vector2.ZERO)

# ---------- 그리기 ----------
func _draw() -> void:
	if not judge or group<0 and not still:   # 첫 시각을 받기 전에는 볼이 없다.
		return
	room(desk,SEAM,CLEAN)
	draw_rect(Rect2(Vector2.ZERO,size),daylight)
	if still:
		trophy()
		return
	var c := middle()
	var r := radius()
	shelf_row()
	if t>=judge.ending:
		burst(c,r)
		return
	var bounds: Array = judge.groups[group]
	var last := smash_note(group)
	var open: bool = last.hit>=0 and last.hit<=t
	var leave := 0.0 if reduced and not open else clampf((t-(bounds[1]-judge.beat))/judge.beat,0,1)
	if open:
		popped(group,last,leave)
	else:
		var slide := leave*leave*size.x+((0.0 if group==0 else arrive(bounds[0]))-1)*size.x*0.9*int(group>0)
		ball(group,c+Vector2(slide,0),r,slide/r)
	if judge.continues(group) and t>=bounds[1]-judge.beat:
		var slide := (arrive(bounds[1])-1)*size.x*0.9
		whole(group+1,c+Vector2(slide,0),r,slide/r)
	if open:
		blast(c,r,last)
	burst(c,r)
	cues(c,r)

func mesh(points: PackedVector2Array, put: Transform2D, art: Texture2D, from: Vector2, k: float, color := Color.WHITE) -> void:
	var uv := PackedVector2Array()
	if art:
		for p in disc:
			uv.append(from+p*k)
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),faces,put*points,PackedColorArray([color]),uv,PackedInt32Array(),PackedFloat32Array(),art.get_rid() if art else RID())

func corner(g: int) -> Vector2:
	var n := flavor(g)
	return Vector2(0.25+0.5*(n%2),0.25+0.5*(n/2))

func whole(g: int, at: Vector2, r: float, roll: float) -> void:
	shadow(at+Vector2(0,r*0.98),r*0.82)
	var put := Transform2D(roll,Vector2.ONE*r,0,at)
	mesh(disc,put,skins,corner(g),SKIN)
	mesh(disc,put,shine,Vector2(0.5,0.5),BALL)
	tie(put,Vector2(0,-1),roll,r)

# 비닐을 비틀어 묶은 매듭
func tie(put: Transform2D, top: Vector2, angle: float, r: float) -> void:
	var wide := r*0.7
	draw_set_transform(put*top,angle)
	draw_texture_rect(knot,Rect2(-wide/2,-wide*0.9,wide,wide),false)
	draw_set_transform(Vector2.ZERO)

func ball(g: int, at: Vector2, r: float, roll: float) -> void:
	var broken := false
	for h in harm:
		broken = broken or h>0
	if presses.is_empty() and not broken and demo_age<0:
		whole(g,at,r,roll)
		return
	var shape := dents()
	# 시범은 손가락 자국만 보여 준다. 왁스가 깨지거나 실제 누름에 섞이지 않는다.
	if demo_age>=0 and presses.is_empty():
		var amount := ease_out(demo_age/70.0)*(1.0-smoothstep(100,300,demo_age))
		shape = [[[Vector2.ZERO,amount]],amount]
	var flat: float = shape[1]
	var put := Transform2D(roll,Vector2.ONE*r,0,at)
	shadow(at+Vector2(0,r*0.98),r*(0.82+0.08*flat))
	var skin := bend(disc,shape)
	var look := taste(g)
	mesh(skin,put,null,Vector2.ZERO,0,look.inside)
	var from := corner(g)
	for i in plates.size():
		plate(i,put,shape,from)
	# 눌린 자리는 한 톤 어둡고 비닐에 주름이 잡힌다.
	for dent in shape[0]:
		if dent[1]>0.05:
			hollow(put,shape,dent[0],dent[1],r)
	mesh(skin,put,shine,Vector2(0.5,0.5),BALL)
	var top := bend(PackedVector2Array([Vector2(0,-1)]),shape)[0]
	tie(put,top,roll+top.x*0.9,r)

# 갈라진 조각의 모서리는 살짝 뭉툭하다.
func soften(cell: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in cell.size():
		var a := cell[i]
		var b := cell[(i+1)%cell.size()]
		if a.distance_to(b)<0.12:
			out.append(a)
		else:
			out.append(a.lerp(b,0.2))
			out.append(a.lerp(b,0.8))
	return out

func draw_plate(indices: PackedInt32Array, points: PackedVector2Array, uv: PackedVector2Array, color: Color) -> void:
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),indices,points,PackedColorArray([color]),uv,PackedInt32Array(),PackedFloat32Array(),skins.get_rid())

func plate(i: int, put: Transform2D, shape: Array, from: Vector2) -> void:
	var cell: PackedVector2Array = plates[i] if harm[i]<=0 else softened[i]
	var uv := PackedVector2Array()
	for p in cell:
		uv.append(from+p*SKIN)
	if harm[i]<=0:
		draw_plate(plate_faces[i],put*bend(cell,shape),uv,Color.WHITE)
		return
	var c := centers[i]
	var grow := 1.0 if reduced else ease_out((t-since[i])/90.0)
	var open := harm[i]*(0.7+0.3*grow)
	var small := 0.98-0.26*open
	# 갈라지는 순간 판이 살짝 들썩인다.
	var hop := 0.0 if reduced else 0.07*sin(PI*clampf((t-since[i])/130.0,0,1))
	var own := Transform2D((luck(i*3.7+group)-0.5)*0.5*open,Vector2.ONE*(small+hop),0,c+Vector2(luck(i*5.3)-0.5,luck(i*9.1)-0.5)*0.07*open)
	var spread: PackedVector2Array = own*Transform2D(0,-c)*cell
	for n in spread.size():
		spread[n] = spread[n].limit_length(0.985)
	var points := put*bend(spread,shape)
	var thick := PackedVector2Array()
	for p in points:
		thick.append(p+Vector2(0,put.get_scale().y*0.032*clampf(1.6-2*c.y,0,1)))   # 아래쪽 가장자리에서는 볼 밖으로 나가지 않게 줄인다.
	draw_plate(soft_faces[i],thick,uv,Color(0.66,0.58,0.66))
	draw_plate(soft_faces[i],points,uv,Color.WHITE)
	points.append(points[0])
	draw_polyline(points,Color(INK,0.28),1.6,true)

func hollow(put: Transform2D, shape: Array, at: Vector2, deep: float, r: float) -> void:
	var power := clampf(deep,0,1)
	for step in [[0.4,0.15],[0.25,0.2]]:
		var oval := PackedVector2Array()
		for i in 24:
			oval.append(at+Vector2.from_angle(TAU*i/24)*Vector2(1,0.88)*step[0])
		draw_colored_polygon(put*bend(oval,shape),Color(0.17,0.07,0.2,step[1]*power))
	# 자국 아래쪽 턱에 비닐이 빛난다.
	var lip := PackedVector2Array()
	for i in 9:
		lip.append(at+Vector2.from_angle(PI*(0.2+0.6*i/8.0))*Vector2(1,0.88)*0.46)
	draw_polyline(put*bend(lip,shape),Color(1,1,1,0.8*power),r*0.026,true)
	for i in 4:
		var way := PI+PI*(i+0.6*luck(i+at.x*7))/4
		var fold := bend(PackedVector2Array([at+Vector2.from_angle(way)*0.34,at+Vector2.from_angle(way+0.12)*0.5]),shape)
		draw_line(put*fold[0],put*fold[1],Color(1,1,1,0.6*power),r*0.016,true)

# 마지막 한 방. 비닐이 터지고 말랑이가 튀어 올랐다가 책상에 앉는다.
func popped(g: int, last: Dictionary, leave: float) -> void:
	var c := middle()
	var r := radius()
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
	Toys.draw(self,toys[g%toys.size()],foot,wide,Vector2(1+squash,1-squash))

func blast(c: Vector2, r: float, last: Dictionary) -> void:
	var age: float = t-last.hit
	if reduced or age>FALL:
		return
	var u := age/1000.0
	var alpha := 1-smoothstep(0.7,0.95,u)
	var from := corner(group)
	for i in plates.size():
		var away := centers[i].normalized() if centers[i].length()>0.05 else Vector2.UP
		var push := (away+Vector2(0,-0.6))*(330+420*luck(i*3+group))
		var at := c+centers[i]*r+push*u+Vector2(0,1500*u*u)
		var put := Transform2D((luck(i*5)-0.5)*14*u,Vector2.ONE*r*0.8,0,at)*Transform2D(0,-centers[i])
		var points: PackedVector2Array = put*plates[i]
		var uv := PackedVector2Array()
		for p in plates[i]:
			uv.append(from+p*SKIN)
		draw_polygon(points,PackedColorArray([Color(1,1,1,alpha)]),uv,skins)
		points.append(points[0])
		draw_polyline(points,Color(INK,alpha),3,true)
	var fly := Transform2D(9*u,Vector2.ONE*r,0,c+Vector2(190*u,-r-560*u+1500*u*u))
	if alpha>0:
		tie(fly,Vector2.ZERO,9*u,r)

# 정확히 칠수록 부스러기가 더 튄다. 꾹 누르는 동안에는 조금씩 이어진다.
func burst(c: Vector2, r: float) -> void:
	if reduced:
		return
	for i in range(maxi(0,judge.next-6),mini(judge.notes.size(),judge.next+3)):
		var n := judge.notes[i]
		var age: int = t-n.hit
		if n.held!=-100 and age>=0:
			age %= 260
		if n.hit<0 or age<0 or age>420 or n.kind=="trap":
			continue
		var at: Vector2 = c+n.get("point",spot(n))*r
		var many := 16 if n.smash else 7 if absi(n.hit-n.at)<=judge.exact_ms else 3
		var colors: Array = taste(n.group).crumbs
		for j in many:
			var u := age/420.0
			var way := TAU*luck(n.at+j*1.7)
			var speed := (0.55 if n.smash else 0.26)*r*(0.6+luck(j*2.3))
			var p := at+Vector2.from_angle(way)*speed*4*u*(1-0.4*u)+Vector2(0,300*u*u)
			var s := (3.5+4*luck(j*5.1))*(1-u)
			draw_set_transform(p,way+u*7)
			draw_rect(Rect2(-s,-s*0.7,s*2,s*1.4),colors[j%colors.size()])
			draw_set_transform(Vector2.ZERO)

# 점이 있는 동그라미는 눈알처럼 보여서 별을 쓴다.
func star(at: Vector2, r: float, alpha: float) -> void:
	var points := PackedVector2Array()
	for i in 10:
		points.append(at+Vector2.from_angle(TAU*i/10-PI/2)*r*(1.0 if i%2==0 else 0.56))
	draw_colored_polygon(points,Color(GOLD,alpha))
	points.append(points[0])
	draw_polyline(points,Color(INK,alpha),4,true)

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
		if n.kind=="hold" and n.held==-100:
			draw_circle(at,26,Color(LIGHT,alpha),true,-1,true)
			draw_circle(at,26,Color(INK,alpha),false,4,true)
			text(tr("ARCADE_HOLD_MARK"),at,26,Color(INK,alpha))
		elif n.kind!="hold":
			star(at,25+5*on_beat(),alpha)
		if n.held==-100:
			ring(at,24+(1-u)*64,color,6)
	# 꾹 누르고 있는 자리에는 남은 길이를 둥글게 채운다.
	for n in judge.notes:
		if n.held!=-100:
			var at: Vector2 = c+n.get("point",spot(n))*r
			var full := clampf(float(t-n.at)/(n.until-n.at),0,1)
			draw_circle(at,HOLD_RING,Color(INK,0.85),false,16,true)
			draw_arc(at,HOLD_RING,-PI/2,-PI/2+TAU*full,48,GOLD,10,true)
			# 한 박마다 칸을 나눠 얼마나 남았는지 세기 쉽게 한다.
			var beats := maxi(1,roundi((n.until-n.at)/judge.beat))
			for j in beats:
				var way := Vector2.from_angle(-PI/2+TAU*j/beats)
				draw_line(at+way*(HOLD_RING-8),at+way*(HOLD_RING+8),INK,4,true)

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
		whole(0,middle(),radius()*0.8,0)
		return
	var row := mini(4,ceili(sqrt(got.size()*1.7)))
	var rows := ceili(got.size()/float(row))
	var wide := minf(size.x*0.86/row,size.y*0.72/rows)
	for i in got.size():
		var in_row := mini(row,got.size()-(i/row)*row)
		var at := Vector2(mid()+(i%row-(in_row-1)/2.0)*wide,size.y*0.58+(i/row-(rows-1)/2.0)*wide*0.86+wide*0.4)
		shadow(at,wide*0.4)
		Toys.draw(self,got[i],at,wide*0.88)
