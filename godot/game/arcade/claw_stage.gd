extends "res://game/arcade/arcade_stage.gd"

# 집게의 높이와 이동은 현재 인형의 응답 박자를 따른다. 판정은 Claw가 맡는다.
const Claw = preload("res://game/arcade/claw_judge.gd")
var bird_art: Texture2D = load("res://art/arcade/bird.png")
var sticker_art: Texture2D = load("res://art/stickers.png")
const AQUA := Color("58c8be")
const GLASS := Color("bee9de")
const TEAL := Color("27868b")
const PLUM := Color("59394a")
const SHADE := Color("30273d")
const HONEY := Color("ffc34c")
const PEACH := Color("ff9472")
const STEEL := Color("93b6c5")
const P := Palette
var crane: Claw
var collection := []
var pressed_at := [-9999,-9999]
var style := StyleBoxFlat.new()

func setup(play: Judge) -> void:
	super(play)
	crane = play as Claw
	rewound()

func rewound() -> void:
	super()
	pressed_at = [-9999,-9999]

func tapped(lane: int, ms: int) -> void:
	pressed_at[lane] = ms

func lane_at(at: Vector2) -> int:
	return int(at.x>=mid())

func box(rect: Rect2, color: Color, radius: int, stroke := 0, edge := INK) -> void:
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.set_border_width_all(stroke)
	style.border_color = edge
	draw_style_box(style,rect)

func dot(pos: Vector2, radius: float, color: Color, stroke := 0.0) -> void:
	if stroke:
		draw_circle(pos,radius+stroke,INK,true,-1,true)
	draw_circle(pos,radius,color,true,-1,true)

func rod(a: Vector2, b: Vector2, thick: float, color: Color) -> void:
	draw_line(a,b,color,thick,true)
	dot(a,thick/2,color)
	dot(b,thick/2,color)

func sparkle(pos: Vector2, radius: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 8:
		points.append(pos+Vector2.UP.rotated(i*PI/4)*radius*(0.38 if i%2 else 1.0))
	draw_colored_polygon(points,color)

func doll(index: int, center: Vector2, w: float, tilt := 0.0, tint := Color.WHITE, happy := false) -> void:
	draw_set_transform(center,tilt)
	var source: Rect2
	var art: Texture2D
	match index:
		1:
			art = sticker_art
			source = Rect2(1030,6,500,500)
		4:
			art = bird_art
			source = Rect2(696 if happy else 0,0,232,232)
			w *= 1.12
		_:
			var toy: int = [2,0,4,7][index]
			art = Toys.sheet(toy)
			source = Toys.box(toy)
	var span := Vector2(w,w*source.size.y/source.size.x)
	draw_texture_rect_region(art,Rect2(-span/2,span),source,tint)
	draw_set_transform(Vector2.ZERO)

func window(top: float, floor_y: float) -> void:
	var pane := Rect2(12,top,size.x-24,floor_y-top)
	box(pane.grow(9),AQUA,32,4)
	box(pane,TEAL,23,4)
	box(pane.grow(-7),GLASS,18)
	for side in [-1,1]:
		var x: float = mid()+side*(mid()-28)
		rod(Vector2(x,top+38),Vector2(x,top+71),6,Color(LIGHT,.77))
		rod(Vector2(x,top+85),Vector2(x,top+89),6,Color(LIGHT,.77))
	for i in 9:
		var p := Vector2(48+i*(size.x-96)/8,top+48+luck(i+1)*(pane.size.y-96))
		sparkle(p,5+luck(i)*9,Color(LIGHT,.85))
	if daylight.a:
		box(pane.grow(-7),daylight,18)

func claw(pos: Vector2, roof: float, w: float, grip: float) -> void:
	var k := w/100
	var height := maxf(0,pos.y-roof)
	rod(Vector2(pos.x,roof),pos,15*k,INK)
	rod(Vector2(pos.x,roof),pos,8*k,STEEL)
	for i in range(1,int(height/(13*k))):
		var q := pos-Vector2(2*k,i*13*k)
		draw_line(q,q+Vector2(5,3)*k,INK,2*k,true)
	for s in [-1,1]:
		var joint := pos+Vector2(s*17,10)*k
		var elbow := pos+Vector2(s*(63-15*grip),40)*k
		var pad := pos+Vector2(s*(70-39*grip),77-4*grip)*k
		for layer in 2:
			var c: Color = INK if not layer else STEEL
			rod(joint,elbow,(19-8*layer)*k,c)
			rod(elbow,pad,(16-8*layer)*k,c)
		dot(elbow,8*k,GOLD,3*k)
		dot(elbow,3*k,INK)
		rod(pad,pad+Vector2(s*5,-7)*k,15*k,INK)
		rod(pad,pad+Vector2(s*5,-7)*k,9*k,RED)
	box(Rect2(pos-Vector2(20,26)*k,Vector2(40,29)*k),STEEL,roundi(9*k),roundi(4*k))
	box(Rect2(pos-Vector2(38,14)*k,Vector2(76,39)*k),HONEY,roundi(17*k),roundi(4*k))
	rod(pos+Vector2(-24,-5)*k,pos+Vector2(19,-5)*k,4*k,LIGHT)
	dot(pos+Vector2.DOWN*7*k,13*k,RED,3*k)
	sparkle(pos+Vector2.DOWN*7*k,9*k,LIGHT)

func cabinet(r: Dictionary, u: int, roof: float, bottom: float) -> void:
	window(roof,bottom)
	var span := bottom-roof
	var w := minf(span*.32,115.0)*(1.13 if r.doll==4 else 1.0)
	var x: float = mid()+(r.spot-1)*size.x*.198
	var y := bottom-span*.29
	for i in 8:
		var other := (int(r.doll)+i%4+1)%5
		var wide := minf(span*.27,94)
		var pt := Vector2(58+i*(size.x-116)/7,bottom-wide*(.56+.34*(i%2))-10)
		doll(other,pt,wide,(luck(i+1)-.5)*.85,Color("dedbe1"))
	# 첫 타에 내려와 잡고, 다음 타마다 들어 올린다.
	var listen := u<Claw.CALL
	var close := ease_out((u-1940)/180.0)
	var lower := smoothstep(1430,2000,u)
	var lift := 0.0
	var bounce := 0.0
	var age := 9999
	for n in r.notes:
		var dt: int = t-(n.at-Claw.CALL if listen else n.at)
		if dt>=0:
			age = mini(age,dt)
		if not listen and n.hit>=0:
			lift += ease_out((t-n.hit)/235.0)/r.notes.size()
	if not reduced:
		bounce = maxf(0,1-age/160.0)
	var won: bool = r.state in [Claw.State.GOT,Claw.State.SAVED]
	var lost: bool = r.state==Claw.State.LOST
	var slip: bool = r.state==Claw.State.SLIP
	var since: int = t-r.at
	var fly := ease_out(since/500.0) if won else 0.0
	var drop := clampf(since/300.0,0,1) if lost else 0.0
	var high := roof+span*.17
	var lift_y := y-w*.61
	var prev := mid()
	if crane.group_of(t)>0:
		var prior: Dictionary = crane.rounds[crane.group_of(t)-1]
		if not prior.is_empty() and prior.state==Claw.State.LOST:
			prev += (prior.spot-1)*size.x*.198
	var horizontal := lerpf(prev,x,smoothstep(0,480,u))
	var head := Vector2(lerpf(horizontal,mid(),fly),lerpf(high,lift_y,lower)-lift*span*.185)
	head.y = lerpf(head.y,high+span*.04,fly)
	var body := Vector2(x if listen else head.x,lerpf(y,head.y+w*.61,lower))
	if slip:
		body += Vector2(w*.19,w*.24)
	if lost:
		body.y = lerpf(body.y,bottom-w*.48,drop*drop)
	var tilt := .42 if slip else -.45*drop
	if not reduced:
		tilt += sin(t*.008)*.07
	if won:
		for i in 7:
			sparkle(body+Vector2.RIGHT.rotated(i*TAU/7)*w*.79,9+5*fly,LIGHT)
	doll(r.doll,body,w*(1+bounce*.13),tilt,Color.WHITE,won)
	var grip := close * (.48 if slip else 1.0-drop)
	if not won:
		grip = lerpf(grip, 0.5, swing())
	claw(head,roof+9,w,grip)
	if r.doll==4 and r.state==Claw.State.GOT:
		doll(0,body+Vector2(-.48,.41)*w,w*.57,-.25)
	if listen and age<205:
		var knock := body+Vector2(w*.55,-w*.36)
		dot(knock,12,LIGHT,3)
		dot(knock,6,HONEY,2)
		for i in 3:
			var dir := Vector2.UP.rotated(.1+i*.73)
			rod(knock+dir*19,knock+dir*28,4,INK)
	# 상단 레일과 아래 유리 턱
	box(Rect2(23,roof+2,size.x-46,15),STEEL,7,3)
	box(Rect2(head.x-26,roof-4,52,25),HONEY,9,3)
	for i in [-1,1]:
		dot(Vector2(head.x+i*13,roof+8),4,INK)
	box(Rect2(15,bottom-18,size.x-30,24),AQUA,11,4)
	rod(Vector2(31,bottom-10),Vector2(size.x-31,bottom-10),4,GLASS)

func rack(center: float, large := false) -> void:
	var w := minf((size.x-52)/5,75.0 if large else 55.0)
	var start := mid()-2*w
	box(Rect2(start-w*.73,center-w*.61,5.46*w,w*1.24),SHADE,18,3,INK)
	for i in 5:
		var pos := Vector2(start+i*w,center)
		dot(pos,w*.45,GLASS if collection.has(i) else P.DUSK,2)
		if collection.has(i):
			doll(i,pos,w*.81,0,Color.WHITE,true)
		else:
			text("?",pos,roundi(w*.48),P.MIST)

func rhythm(r: Dictionary, u: int, row: float) -> void:
	var rescue: bool = r.state==Claw.State.SLIP
	var base: int = crane.groups[crane.group_of(t)][0]
	var listen := u<Claw.CALL-500
	var x: float = mid()-120
	box(Rect2(28,row-34,size.x-56,68),SHADE,25,4,INK)
	rod(Vector2(x,row),Vector2(x+240,row),5,P.DUSK)
	for i in 5:
		dot(Vector2(x+60*i,row),4,P.MIST)
	if rescue:
		text("ARCADE_AGAIN",Vector2(mid(),row),Cutin.fit(tr("ARCADE_AGAIN"),164,26),LIGHT,SHADE)
		ring(Vector2(mid()+120,row),15+24*clampf((r.rescue-t)/400.0,0,1),HONEY,4)
		return
	for n in r.notes:
		var pos := Vector2(x+(n.at-base-Claw.CALL)*.24,row)
		var dt: int = t-(n.at-Claw.CALL if listen else n.at)
		var color: Color = HONEY if listen else P.MINT
		if not listen and n.missed:
			color = PEACH
		var filled: bool = dt>=0 if listen else n.hit>=0
		if n.kind=="hold":
			rod(pos,pos+Vector2(120,0),21,P.DUSK)
			rod(pos,pos+Vector2(120*clampf(dt/500.0,0,1),0),13,color)
		dot(pos,19,color if filled else P.DUSK,2)
		draw_circle(pos,18,color,false,3,true)
		var value := ("CLAW_LEFT_MARK" if n.lane==0 else "CLAW_RIGHT_MARK") if r.duet else "ARCADE_HOLD_MARK" if n.kind=="hold" else "×" if n.missed else ""
		if value:
			text(value,pos,Cutin.fit(tr(value),32,19),INK if filled else LIGHT)
		if dt>=-500 and dt<=95 and not n.missed:
			draw_circle(pos,23+clampf(-dt/500.0,0,1)*11,LIGHT,false,3,true)

func controls(r: Dictionary, u: int, row: float) -> void:
	var rescue: bool = r.state==Claw.State.SLIP
	var dual: bool = r.duet and r.state==Claw.State.WAIT and u>=1500
	var active: bool = u>=1500 and r.state in [Claw.State.WAIT,Claw.State.SLIP]
	var hold: bool = r.notes[0].kind=="hold" and u<2500
	var label := "CLAW_RESCUE" if rescue else "ARCADE_HOLD_MARK" if hold else "JUDGE_TAP_NOW"
	if not active:
		label = "CLAW_LISTEN" if u<1500 else "CLAW_LOST" if r.state==Claw.State.LOST else "CLAW_GOT"
	for lane in (2 if dual else 1):
		var age: int = t-(pressed_at[lane] if dual else maxi(pressed_at[0],pressed_at[1]))
		var push := (not reduced and age<105) or judge.holding()
		var w := 168 if dual else 272
		var center := Vector2(mid()+((lane*2-1)*91 if dual else 0),row)
		box(Rect2(center-Vector2(w/2,34),Vector2(w,81)),PLUM,36,4)
		center.y += 7 if push else 0
		var color := HONEY if rescue else RED if active else TEAL
		if dual:
			for n in r.notes:
				if not n.missed and n.hit<0:
					color = RED if n.lane==lane else TEAL
					break
		box(Rect2(center-Vector2(w/2,37),Vector2(w,74)),color,34,4)
		rod(center+Vector2(-w*.32,-26),center+Vector2(w*.26,-26),4,Color(LIGHT,.58))
		var title: String = ("CHERRY_LEFT" if lane==0 else "CHERRY_RIGHT") if dual else label
		text(title,center+Vector2.DOWN*3,Cutin.fit(tr(title),w-30,31),LIGHT,INK)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),P.NIGHT)
	if not crane:
		return
	var g := crane.group_of(t)
	var r := crane.rounds[g]
	if r.is_empty():
		return
	var u: int = t-crane.groups[g][0]
	if still or live and t>=crane.ending:
		var middle := size.y*.5
		var got := crane.prizes()
		var double := crane.double_catch()
		var title := "CLAW_END_DOUBLE" if double else tr("CLAW_END_GOT").format({"n":got.size()}) if got else "CLAW_END_NONE"
		text(title,Vector2(mid(),middle-73),Cutin.fit(tr(title),size.x-42,33),HONEY,INK)
		if still:
			rack(middle+6,true)
		else:
			doll(4 if double else got.back() if got else 0,Vector2(mid(),middle+10),104,0,Color.WHITE,true)
			if double:
				doll(0,Vector2(mid()-47,middle+40),55,-.23)
		text(tr("CLAW_SHELF").format({"n":collection.size()}) if still else tr("CLAW_COUNT").format({"n":got.size()}),Vector2(mid(),middle+85),24,LIGHT)
		return
	if not live:
		cabinet(r,u,8,size.y-78)
		rack(size.y-36)
		return
	var row := size.y-176
	var fever := judge.combo>=12
	var listen := u<Claw.CALL
	var label: String = "CLAW_TURN_DOLL" if listen else "CLAW_TURN_YOU"
	if r.state==Claw.State.SLIP:
		label = "CLAW_HURRY"
	elif r.state==Claw.State.SAVED:
		label = "ARCADE_SAY_SAVED"
	elif r.state==Claw.State.GOT:
		label = "CLAW_END_DOUBLE" if r.doll==4 else tr("CLAW_GOT_DOLL").format({"doll":tr(Claw.NAMES[r.doll])})
	elif r.state==Claw.State.LOST:
		label = "ARCADE_SAY_MISS"
	elif r.duet and u>=1500:
		label = "CLAW_BOTH"
	elif u>=1500 and listen:
		label = "CLAW_READY"
	box(Rect2(12,91,size.x-24,65),HONEY if fever else AQUA,24,4)
	text(label,Vector2(mid(),120),Cutin.fit(tr(label),183,27),INK)
	text("%02d / %02d"%[g+1,crane.groups.size()],Vector2(66,120),17,INK)
	var name_tag: String = "ARCADE_FEVER" if fever else Claw.NAMES[r.doll]
	text(name_tag,Vector2(size.x-67,120),Cutin.fit(tr(name_tag),85,17),INK)
	cabinet(r,u,157,row-62)
	rhythm(r,u,row)
	if t>=crane.start:
		controls(r,u,size.y-75)
