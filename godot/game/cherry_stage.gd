extends RefCounted

const I18n = preload("res://game/i18n.gd")
const Palette = preload("res://game/palette.gd")
const Kitchen = preload("res://game/kitchen.gd")
const Round = preload("res://game/round.gd")
const Cherry = Round.Cherry
const INK := Palette.INK
const PAPER := Palette.LIGHT

# 접시 아래에서 체리를 움직인다. 안내와 날아가는 체리는 같은 음표의 시각을 읽는다.
static func draw(on, table: float) -> void:
	var play: Round = on.play
	var ms: int = on.t
	var still: bool = on.reduced
	var usable: float = on.size.y-table-98
	var plate := Vector2(210,table+usable*0.47)
	var scale := minf(0.81,usable/485)
	var seat := plate-Vector2(16,152)*scale
	var base := Vector2(210,table+usable*0.88)
	var pose: Dictionary = on.pose()
	Kitchen.dessert(on,play,ms,still,true,false,plate,scale,pose)
	var next := play.cherry_cue(ms)
	var kind: String = next.get("kind","")
	var due: int = next.get("at",ms+2000)-ms
	var accent := Palette.BEAT_GOLD if next.get("demo",true) or play.watch else Palette.MINT
	var last := {}
	for i in range(play.window_start(ms),play.notes.size()):
		var n := play.notes[i]
		if n.at>ms+play.window_ms:
			break
		if n.hit>=0 and n.hit<=ms:
			last = n
	var age: int = ms-last.get("hit",-2000)
	var point := base + play.cherry.offset.clamp(Vector2(-125,-104),Vector2(125,24))
	var tilt := 0.0
	var wide := 0.66
	if not next.is_empty():
		var pulse := clampf(1.0-due/play.beat_ms,0,1)
		var radius := 32.0+(12.0*float(due>play.window_ms) if still else 25*(1-pulse))
		on.draw_circle(base,radius,INK,false,7,true)
		on.draw_circle(base,radius,accent,false,4,true)
		var reach := 93.0 if still else 80+16*pulse
		match kind:
			"left","right":
				var dir := Vector2.LEFT if kind=="left" else Vector2.RIGHT
				arrow(on,base+dir*reach,dir,accent)
			"flick":
				arrow(on,base+Vector2.UP*(reach+10),Vector2.UP,accent)
			"shake":
				for dir in [Vector2.LEFT,Vector2.RIGHT]:
					arrow(on,base+dir*reach,dir,accent)
			"tap":
				on.draw_circle(base,36,accent,true,-1,true)
		if not still and next.get("demo",false) and kind=="shake":
			tilt = 0.25*sin(pulse*TAU*2)
	if age<380:
		var u := 1.0 if still else clampf(age/235.0,0,1)
		match last.kind:
			"flick":
				var start: Vector2 = base+last.get("launch",Vector2(0,-52))
				var bend := clampf((start.x-base.x)*0.65,-42,42)
				# 특집 메뉴의 TV에서는 푸딩이 작아진 만큼 낮게 던져 화면 밖으로 나가지 않는다.
				var arc := 128.0 if on.live else 42.0
				var flight := start.lerp(seat,u)+Vector2(bend,-arc)*4*u*(1-u)
				fruit(on,flight,lerpf(0.64,0.43,u),TAU*(u-1))
				if age<205 and not still:
					sequence(on,play,ms,table)
					return
			"left","right":
				var direction := -1 if last.kind=="left" else 1
				var slide := (1-smoothstep(175,380,age))*(Cherry.DISTANCE+64*(1-pow(1-u,3)))
				point.x = clampf(point.x+direction*slide,52,368)
				tilt = direction*slide*0.008
			"shake":
				if not still:
					point.x += 34*sin(u*TAU*2)*(1-u)
					tilt = 0.6*sin(u*TAU*2)
			"tap":
				wide += 0.17*sin(PI*u)
	var swing: float = on.swing_depth()
	if swing > 0:
		match on.swing_move:
			"left", "right":
				var dir := -1 if on.swing_move == "left" else 1
				point.x = clampf(point.x + dir * 44 * swing, 52, 368)
				tilt = dir * 0.4 * swing
			"flick": point.y -= 50 * swing
			"shake": tilt = 0.5 * swing
			_: wide -= 0.15 * swing
	fruit(on,point,wide,tilt)
	sequence(on,play,ms,table)

static func fruit(on, at: Vector2, scale: float, angle: float) -> void:
	on.draw_set_transform(at-Vector2(76,136).rotated(angle)*scale,angle,Vector2.ONE*scale)
	on.draw_polygon(on.cherry_outline,Kitchen.white,on.cherry_uv,Kitchen.PROPS)
	on.draw_set_transform(Vector2.ZERO)

static func arrow(on: Control, at: Vector2, dir: Vector2, color: Color) -> void:
	var end := at+dir*25
	var a := at+dir.orthogonal()*19
	var b := at-dir.orthogonal()*19
	for width in [15,8]:
		var ink := INK if width==15 else color
		on.draw_line(at-dir*21,end,ink,width,true)
		on.draw_polyline(PackedVector2Array([a,end,b]),ink,width,true)
		for p in [a,b,at-dir*21]:
			on.draw_circle(p,width*0.5,ink,true,-1,true)

# 한 차례 전체를 유지해 2박 교대에서도 다음 손동작을 먼저 볼 수 있다.
static func sequence(on: Control, play: Round, ms: int, table: float) -> void:
	var frame := play.frame_at(ms)
	if frame.group<0:
		return
	var notes := frame.phrase
	if notes.is_empty():
		return
	var width := minf(87,380.0/notes.size())
	var current := false
	for i in notes.size():
		var n: Dictionary = notes[i]
		var at := Vector2(210+(i-(notes.size()-1)*0.5)*width,table-22)
		var hit: bool = n.hit>=0 and n.hit<=ms
		var missed: bool = not hit and ms>=n.get("miss_at",n.at+n.window_ms+1)
		var focus := not hit and not missed and not current
		current = current or focus
		var ink := INK if hit or focus else PAPER
		var color := Palette.NIGHT
		if hit:
			color = Palette.BEAT_GOLD if n.demo or play.watch else Palette.MINT
		elif focus:
			color = PAPER
		elif missed:
			color = Palette.RED
		for extra in [2,0]:
			var bar := width/2-20
			var r: int = 16+extra
			var fill := color if extra==0 else INK
			on.draw_rect(Rect2(at-Vector2(bar,r),Vector2(bar*2,r*2)),fill)
			for side in [-1,1]:
				on.draw_circle(at+Vector2(side*bar,0),r,fill,true,-1,true)
		var label := I18n.t(Cherry.LABEL[n.kind])
		var px := preload("res://game/cutin.gd").fit(label,width-20,18)
		on.draw_string(Palette.FONT,at+Vector2(-width/2,px/3.0),label,HORIZONTAL_ALIGNMENT_CENTER,width,px,ink)
