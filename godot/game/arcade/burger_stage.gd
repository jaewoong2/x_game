extends "res://game/arcade/arcade_stage.gd"

# 박자 버거. 줄에 매달려 지나가는 재료를 빵 위에 왔을 때 떨어뜨린다. 빗나간 만큼 실제로 비뚤게 쌓인다.
const DINER := "res://art/arcade/diner.png"
const FOOD := "res://art/arcade/burger.png"
const GUEST := preload("res://art/poses/penguin.png")
const SEAM := 574.0
const POSES := [Rect2(44,48,399,417),Rect2(554,52,446,409),Rect2(1077,51,372,418),Rect2(43,528,430,425),Rect2(552,558,440,415),Rect2(1089,572,369,403)]
const CELLS := {"D":0,"B":1,"P":2,"C":3,"L":4,"T":5,"O":6,"E":7,"x":8,"y":9,"z":10,"A":11}
# 원화에서 한 겹의 두께와 아래로 처지는 길이
const THICK := {"D":60.0,"P":58.0,"C":18.0,"L":44.0,"T":42.0,"O":32.0,"E":50.0,"A":24.0,"B":120.0,"x":96.0,"y":150.0,"z":190.0}
const SINK := {"C":50.0,"L":12.0,"E":12.0,"A":8.0}
const SLIDE := 0.4      # 1ms에 움직이는 거리. 120ms 빗나가면 48만큼 비뚤어진다.
const DROP := 90.0
const TRAPS := {"x":"양말","y":"오리","z":"자명종"}
const K := 0.6
var diner: Texture2D = load(DINER)
var food: Texture2D = load(FOOD)
var lift := 0.0         # 버거가 높아지면 화면을 내린다.
var by_group: Array[Array] = []

func setup(play: Judge) -> void:
	super(play)
	lift = 0
	by_group.clear()
	for g in play.groups:
		by_group.append([])
	for n in play.notes:
		by_group[n.group].append(n)

func base() -> Vector2:
	return Vector2(mid(),size.y*(0.83 if live else 0.92))

func cell(item: String) -> Rect2:
	return Toys.area("burger",CELLS[item])

func side(note: Dictionary) -> float:
	return -1.0 if by_group[note.group].find(note)%2==0 else 1.0

func shift(note: Dictionary) -> float:
	return side(note)*(note.at-note.hit)*SLIDE

# 지금까지 올린 겹. 판정에서 바로 읽으므로 되감아도 어긋나지 않는다.
func layers(g: int, ms: int) -> Array:
	return by_group[g].filter(func(n): return n.hit>=0 and n.hit<=ms)

func height(list: Array) -> float:
	var sum: float = THICK.D
	for n in list:
		sum += THICK[n.item]
	return sum*K

func refresh(ms: int) -> void:
	super(ms)
	if judge:
		var g := judge.group_of(ms)
		var goal := maxf(0,height(layers(g,ms))+150-(base().y-line()*(0.95 if live else 0.3)))
		if ms>=judge.ending:
			goal = 0.0
		lift = goal if reduced else lerpf(lift,goal,0.12)

func verdict(g: int) -> String:
	var got := layers(g,judge.end)
	var foods: Array = by_group[g].filter(func(n): return n.kind!="trap")
	for n in got:
		if n.kind=="trap":
			return "%s 버거?!"%TRAPS[n.item]
	if got.is_empty():
		return "빵만 버거…"
	if got.size()<foods.size():
		return "허전 버거"
	var worst := 0
	for n in got:
		worst = maxi(worst,absi(n.hit-n.at))
	return "명품 버거!" if worst<=Judge.EXACT else "비틀 버거!" if worst>90 else "맛난 버거!"

func _draw() -> void:
	if not judge:
		return
	room(diner,SEAM)
	if still:
		trophy()
		return
	var g := judge.group_of(t)
	guest(g)
	if t>=judge.ending:
		plate(base()+Vector2(0,lift))
		return
	var bounds: Array = judge.groups[g]
	var serve := clampf((t-(bounds[1]-judge.beat))/judge.beat,0,1)
	ticket(g+int(serve>0.5 and g+1<judge.groups.size()))
	var foot := base()+Vector2(0,lift)
	plate(foot)
	if serve>0:
		# 다 된 버거는 창가로 날아가고 새 빵이 들어온다.
		if g+1<judge.groups.size():
			var enter := 1.0 if reduced else ease_out(serve)
			bread(foot+Vector2((enter-1)*size.x,0))
		var u := smoothstep(0,1,serve)
		var from := foot.lerp(window()+Vector2(0,44),u)-Vector2(0,130*sin(PI*u))
		stack(layers(g,t),from,lerpf(1,0.3,u))
	else:
		stack(layers(g,t),foot,1)
		rail(g,foot)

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
	var latest := 99999.0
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
			at.y = lerpf(carrier(foot),at.y,pow(age/DROP,2))
			slab(n.item,at,k,Vector2(0.94,1.08))
		else:
			slab(n.item,at,k,Vector2(1+press,1-press),clampf(shift(n)*0.0022,-0.12,0.12))
		y -= THICK[n.item]*K*k*(1-press)

func carrier(foot: Vector2) -> float:
	return foot.y-height(layers(judge.group_of(t),t))-74*(1.0 if live else 0.8)

# 재료가 매달려 지나가는 줄. 가운데 표시와 겹칠 때 떨어뜨린다.
func rail(g: int, foot: Vector2) -> void:
	var y := carrier(foot)
	var wire := y-72
	var landed := height(layers(g,t))
	draw_line(Vector2(0,wire),Vector2(size.x,wire),INK,9,true)
	draw_line(Vector2(0,wire),Vector2(size.x,wire),PAPER,4,true)
	var x := mid()
	var soon := false
	for n in by_group[g]+(by_group[g+1] if g+1<by_group.size() else []):
		var due: float = n.at-t
		if n.hit>=0 or due>size.x*0.75/SLIDE or -due>size.x*0.75/SLIDE or n.group!=g and due>judge.beat*1.4:
			continue
		var at := Vector2(x+side(n)*due*SLIDE,y)
		var near := absf(due)<=Judge.EXACT
		soon = soon or near
		# 떨어질 자리의 그림자
		if n.group==g and absf(at.x-x)<120:
			draw_set_transform(Vector2(at.x,foot.y-landed+4),0,Vector2(1,0.16))
			draw_circle(Vector2.ZERO,70,Color(0.25,0.1,0.06,0.28*(1-absf(at.x-x)/120)),true,-1,true)
			draw_set_transform(Vector2.ZERO)
		var tall := cell(n.item).size.y*K
		draw_line(Vector2(at.x,wire),at-Vector2(0,tall*0.7),INK,5,true)
		draw_circle(Vector2(at.x,wire),9,INK,true,-1,true)
		draw_circle(Vector2(at.x,wire),5.5,RED if n.kind=="trap" else GOLD,true,-1,true)
		slab(n.item,at,1,Vector2.ONE,0.0 if reduced else 0.05*sin(t*0.012+n.at))
	var mark := GOLD if soon else LIGHT
	for way in [-1,1]:
		var tip := Vector2(x+way*4,wire)
		var arrow := PackedVector2Array([Vector2(x-11,wire+way*22),Vector2(x+11,wire+way*22),Vector2(x,wire+way*7)])
		draw_colored_polygon(arrow,mark)
		arrow.append(arrow[0])
		draw_polyline(arrow,INK,3,true)

func window() -> Vector2:
	var k := size.x/1024.0
	return Vector2(820*k,line()-SEAM*k+366*k)

func guest(g: int) -> void:
	var pose := 0
	var hop := 0.0
	var bounds: Array = judge.groups[g]
	var since: float = t-bounds[0]
	# 앞 버거를 받고 두 박 동안 반응한다.
	if g>0 and since<judge.beat*2 or t>=judge.ending:
		var last := g if t>=judge.ending else g-1
		var said := verdict(last)
		var glad := said in ["명품 버거!","맛난 버거!","비틀 버거!"]
		pose = 3 if glad else 5
		hop = absf(sin(t*0.012))*9 if glad and not reduced else 0.0
	elif t>bounds[1]-judge.beat*2:
		pose = 1
	var k := size.x/1024.0*0.56
	var from: Rect2 = POSES[pose]
	from.size.y *= 0.74
	var at := window()
	draw_texture_rect_region(GUEST,Rect2(at.x-from.size.x*k*0.54,at.y-from.size.y*k-hop,from.size.x*k,from.size.y*k+hop),from)
	# 창틀의 아래 턱이 몸을 가린다.
	var sill := Rect2(612,364,412,60)
	var s := size.x/1024.0
	draw_texture_rect_region(diner,Rect2(sill.position*s+Vector2(0,line()-SEAM*s),sill.size*s),sill)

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
		var ghost: bool = n.missed or t>n.at+Judge.WINDOW and n.hit<0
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
	draw_texture_rect_region(GUEST,Rect2(size.x*0.68,size.y*0.94-from.size.y*s,from.size.x*s,from.size.y*s),from)
