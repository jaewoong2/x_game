extends Control

const P = preload("res://game/palette.gd")
const Fit = preload("res://game/cutin.gd")
const Judge = preload("res://game/cinema/judge.gd")
const TIPS := {"P":"CINE_TAP_TIP","H":"CINE_HOLD_TIP","L":"CINE_LEFT","U":"CINE_UP","R":"CINE_RIGHT"}
const TITLE := ["CINE_LINES","CINE_ROLL","CINE_SLATE","CINE_PRIZE"]
const LINES := ["CINE_LINE_1","CINE_LINE_2","CINE_LINE_3","CINE_LINE_4","CINE_LINE_5","CINE_LINE_6","CINE_LINE_7","CINE_LINE_8"]
const TINT := [P.GOLD,P.MINT,P.MIST,P.BEAT_GOLD]
# The illustrated rows have slightly different baselines. Keep the neighbouring cell out.
const ROWS := [0,345,741,1060,1448]
const COLS := [0,348,704,1086]
const ROLE_ROWS := [0,358,718,1078,1448]
const ROLE_COLS := [0,352,732,1086]
const ROLE := [0,0,1,0,0,2,3,3]
const LIGHTS := ["567ca3","7d8d82","b38755","516e92","945557","99435d","ca8141","eaac46"]
const CELL := 362.0
var texture: Texture2D
var film := 0
var reduced := false
var preview := false
var round_data: Judge
var ms := 0

func caption(value: String, center: Vector2, px: int, color: Color, width := 360.0) -> void:
	px = Fit.fit(value,width,px)
	draw_string(P.FONT,center+Vector2(-width/2,px*0.34),value,HORIZONTAL_ALIGNMENT_CENTER,width,px,color)

func plate(rect: Rect2, color: Color, radius: int) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	draw_style_box(style,rect)

func actor(pose: int, center: Vector2, height: float, role := 0) -> void:
	var src := Rect2(COLS[pose],ROWS[film],COLS[pose+1]-COLS[pose],ROWS[film+1]-ROWS[film])
	if film==0:
		src = Rect2(ROLE_COLS[pose],ROLE_ROWS[role],ROLE_COLS[pose+1]-ROLE_COLS[pose],ROLE_ROWS[role+1]-ROLE_ROWS[role])
	var extent := src.size*(height/CELL)
	draw_texture_rect_region(texture,Rect2(center-extent/2,extent),src)

func theatre(rect: Rect2) -> void:
	draw_rect(rect,P.NIGHT)
	var tint: Color = TINT[film]
	for side in 2:
		var x := rect.position.x+rect.size.x*side
		var dir := 1-2*side
		var corner := Vector2(x,rect.position.y)
		draw_colored_polygon(PackedVector2Array([corner,corner+Vector2(dir*rect.size.x*0.15,0),
			corner+Vector2(dir*rect.size.x*0.77,rect.size.y),corner+Vector2(dir*rect.size.x*0.23,rect.size.y)]),Color(tint,0.09))
		var w := rect.size.x*0.085
		for fold in 3:
			var span := w*(1-fold*0.29)
			draw_rect(Rect2(x-span*side,rect.position.y,span,rect.size.y),P.RED.darkened(0.36-0.09*fold))
		draw_rect(Rect2(x-w*side,rect.position.y+rect.size.y*.65,w,8),P.GOLD)
	for y in [rect.position.y,rect.end.y-13]:
		draw_rect(Rect2(rect.position.x,y,rect.size.x,13),P.NEWS_NIGHT)
		for i in int(rect.size.x/18):
			draw_rect(Rect2(rect.position.x+5+18*i,y+4,9,5),P.DUSK)

func _draw() -> void:
	if preview:
		theatre(Rect2(Vector2.ZERO,size))
		var pose := 1 if reduced or ms%2000>=1250 else 0
		if round_data:
			pose = 1 if round_data.rating()>=50 else 2
		var role := 3 if round_data else 0 if reduced else posmod(int(ms/2000),4)
		actor(pose,size/2,minf(size.y-34,size.x*.79),role)
		return
	var j := round_data
	var rail := roundf(size.y*0.67)
	draw_rect(Rect2(Vector2.ZERO,size),P.NEWS_NIGHT)
	caption(tr(TITLE[film]) if not j.watch else tr("UI_AUTO_WATCH"),Vector2(210,31),22,P.LIGHT,258)
	plate(Rect2(22,68,376,6),P.DUSK,3)
	plate(Rect2(22,68,376*clampf(float(ms)/j.end,0,1),6),TINT[film],3)
	var screen := Rect2(12,96,396,rail-198)
	theatre(screen)
	var frame := ms-j.last_ms
	var reacting := frame>=0 and frame<minf(j.beat*0.68,360)
	var holding := j.finger!=Judge.FREE
	var pose := (1 if j.success else 2) if reacting else 0
	if j.index==j.notes.size() and not reacting:
		pose = 1 if j.rating()>=50 else 2
	var scene := mini(7,int((j.last_index if reacting and j.last_index>=0 else j.index)/5))
	var delta := Vector2.ZERO
	if holding and j.current().kind!="H":
		delta = j.offset.limit_length(24)
	elif reacting and j.success and not reduced:
		var axis: Vector2 = Judge.AXES.get(j.notes[j.last_index].kind,Vector2.ZERO)
		delta = axis*24*maxf(0,1-frame/340.0)
	if not reduced and not holding and j.index<j.notes.size():
		var until := float(j.current().at-ms)/j.beat
		if until>0 and until<0.5:
			delta.y += 6*sin(until*TAU)
	if reduced:
		delta *= 0.3
	var height := minf(234,screen.size.y-116)
	var center := screen.get_center()-Vector2(0,16)
	if film==0:
		dialogue(screen,pose,delta)
	elif film==1:
		credits(screen,pose,delta)
	else:
		actor(pose,center+delta,height)
		var line_y := screen.end.y-48
		if film==2:
			caption("TAKE   %02d   /   08"%(scene+1),Vector2(210,line_y),23,P.LIGHT)
		else:
			caption(tr("CINE_CAST").get_slice("|",scene),Vector2(210,line_y),24,P.GOLD,280)
	var feedback := tr(j.message) if frame<430 else ""
	if ms<int(j.notes[0].at):
		feedback = str(ceili((j.notes[0].at-ms)/j.beat))
	if holding:
		feedback = "" if j.current().kind=="H" else tr("CINE_DRAG")
	caption(feedback,Vector2(210,rail-72),24,P.MINT if holding or j.success else P.GOLD)
	track(rail)
	var tip := tr("CINE_GUIDE")
	if j.index>=j.notes.size():
		tip = "FIN"
	elif holding:
		tip = tr("CINE_KEEP" if j.current().kind=="H" else TIPS[j.current().kind])
	elif ms>j.beat*2:
		tip = tr(TIPS[j.current().kind])
	caption(tip,Vector2(210,rail+84),28,P.LIGHT)
	var bottom := size.y-58
	plate(Rect2(32,bottom-26,356,52),P.NIGHT,22)
	caption("%02d / %02d"%[j.hits,j.notes.size()],Vector2(119,bottom),21,P.MIST,145)
	caption("%d  COMBO"%j.combo,Vector2(294,bottom),21,P.BEAT_GOLD if j.combo>=10 else P.MINT,150)

# The audible phrase sets the shot, including when replaying two beats after a pause.
func dialogue(screen: Rect2, pose: int, delta: Vector2) -> void:
	var j := round_data
	var active := 0
	while active+1<j.notes.size() and ms>=int(j.notes[active+1].at)-170:
		active += 1
	if j.last_index>=0 and ms>=j.last_ms and ms-j.last_ms<100:
		active = j.last_index
	var scene := int(active/5)
	var age := ms-j.last_ms
	var punch := j.success and j.last_index>=0 and j.last_index%5==4 and age>=0 and age<560
	var holding: bool = j.finger!=Judge.FREE and j.current().kind=="H"
	var power := maxf(0.0,1.0-age/560.0) if punch and not reduced else 0.0
	var light := Color(LIGHTS[scene])
	var y := screen.end.y-47
	var height := minf(254,screen.size.y-116)
	var base := Vector2(210,y-26)
	var center := base-Vector2(0,height*.485)
	var radius := minf(height*.47,144)
	for i in 4:
		draw_circle(center,radius*(1-i*.18),Color(light,.13+power*.09),true,-1,true)
	caption("%02d   ·   %s"%[scene+1,tr("CINE_FILMS").get_slice("|",scene)],Vector2(210,screen.position.y+32),18,P.GOLD,298)
	var zoom := .93+.07*power
	if holding or punch:
		pose = 1
	elif pose==1 and (j.last_index%5<2 or scene==3):
		pose = 0
	if not reduced:
		delta *= .48
		if age>=0 and age<170 and j.success:
			delta.y -= 6*sin(PI*age/170.0)
	actor(pose,base-Vector2(0,height*zoom*.47)+delta,height*zoom,ROLE[scene])
	draw_rect(Rect2(46,y-28,328,62),Color("17192b"))
	var line := tr(LINES[scene]).split("|")
	var px := Fit.fit("".join(line),300,30)
	var x := 210.0
	for word in line:
		x -= P.FONT.get_string_size(word,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x/2
	for i in line.size():
		var w := P.FONT.get_string_size(line[i],HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
		var id := scene*5+i
		var ink := P.LIGHT
		if id<j.grades.size():
			ink = P.MINT if j.grades[id]>0 else P.RED
		elif id==active:
			ink = P.BEAT_GOLD
		var lift := 0.0
		if id==active:
			draw_line(Vector2(x,y+px*.73),Vector2(x+w,y+px*.73),ink,3,true)
			lift = 4*power
		draw_string(P.FONT,Vector2(x,y+px*.34-lift),line[i],HORIZONTAL_ALIGNMENT_LEFT,-1,px,ink)
		x += w

func credits(screen: Rect2, pose: int, delta: Vector2) -> void:
	var j := round_data
	var roles := tr("CINE_ROLES").split("|")
	var names := tr("CINE_CAST").split("|")
	var base := screen.get_center().y
	actor(pose,Vector2(126,base)+delta*.68,147)
	var shift := 0.0
	if not reduced:
		if j.finger!=Judge.FREE and j.current().kind=="U":
			shift = clampf(-j.offset.y/Judge.DISTANCE,0,1)*0.65
		elif j.success and ms-j.last_ms<240:
			var tail := 0.35 if j.notes[j.last_index].kind=="U" else 1.0
			shift = -tail*pow(1-(ms-j.last_ms)/240.0,2)
	for i in range(-1,3):
		if j.hits+i<0 or j.hits+i>=j.notes.size():
			continue
		var idx := posmod(j.hits+i,8)
		var dist := i-shift
		var alpha := clampf(1-absf(dist)*.64,0,1)
		if alpha>0:
			var pos := Vector2(282,base+dist*78)
			caption(roles[idx],pos-Vector2(0,14),16,Color(P.GOLD,alpha),148)
			caption(names[idx],pos+Vector2(0,12),21,Color(P.LIGHT,alpha),148)

func track(y: float) -> void:
	var j := round_data
	var target := Vector2(80,y)
	var speed := 140.0/j.beat
	draw_line(target,Vector2(420,y),P.DUSK,6,true)
	for k in range(4):
		var x := 80+140*(k+1-fposmod(ms/j.beat,1.0))
		if x<420:
			draw_circle(Vector2(x,y),5,P.MIST)
	draw_circle(target,46,P.NIGHT)
	draw_arc(target,46,0,TAU,64,P.BEAT_GOLD,5,true)
	var age := ms-j.last_ms
	if age>=0 and age<175 and j.finger==Judge.FREE:
		var ink := P.MINT if j.success else P.RED
		draw_circle(target,28,ink,true,-1,true)
		if j.success:
			draw_polyline(PackedVector2Array([target+Vector2(-13,0),target+Vector2(-3,10),target+Vector2(14,-10)]),P.NIGHT,5,true)
		else:
			for d in [Vector2(10,10),Vector2(-10,10)]:
				draw_line(target-d,target+d,P.NIGHT,5,true)
		if not reduced:
			draw_arc(target,46+age*.06,0,TAU,48,Color(ink,1-age/175.0),4,true)
	for i in range(j.index,mini(j.index+6,j.notes.size())):
		var n: Dictionary = j.notes[i]
		var x := maxf(target.x,target.x+(int(n.at)-ms)*speed)
		if x>465:
			break
		if n.kind=="H":
			var end := maxf(x,target.x+(int(n.end)-ms)*speed)
			draw_line(Vector2(x,y),Vector2(end,y),P.GOLD,20,true)
			draw_circle(Vector2(end,y),10,P.GOLD)
		var pos := Vector2(x,y)
		var color := P.PAPER if n.kind=="P" else P.GOLD if n.kind=="H" else P.MINT
		draw_circle(pos,32,P.NEWS_NIGHT,true,-1,true)
		draw_circle(pos,29,color,true,-1,true)
		if n.kind in Judge.AXES:
			var axis: Vector2 = Judge.AXES[n.kind]
			var side := axis.orthogonal()*11
			var tip := pos+axis*15
			draw_line(pos-axis*14,tip,P.NIGHT,5,true)
			draw_polyline(PackedVector2Array([pos+side,tip,pos-side]),P.NIGHT,5,true)
		else:
			caption(tr("CINE_TAP" if n.kind=="P" else "CINE_HOLD"),pos,19,P.NIGHT,52)
	if j.finger!=Judge.FREE:
		var n := j.current()
		var progress := clampf(float(ms-n.at)/(n.end-n.at),0,1) if n.kind=="H" else minf(j.offset.length()/Judge.DISTANCE,1)
		draw_arc(target,39,-PI/2,TAU*progress-PI/2,64,P.MINT,5,true)
