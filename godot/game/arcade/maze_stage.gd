extends "res://game/arcade/arcade_stage.gd"

const Maze = preload("res://game/arcade/maze_judge.gd")
const Corridor = preload("res://game/arcade/maze_camera.gd")
var hand_art: Texture2D = load("res://art/arcade/backrooms_hand.png")
var tape_art: Texture2D = load("res://art/arcade/backrooms_tape.svg")
const RADIO := ["MAZE_RADIO_1","MAZE_RADIO_2","MAZE_RADIO_3"]
const VIOLET := Color("efbdff")
const MINT := Palette.MINT
const NIGHT := Palette.NIGHT
const YELLOW := Palette.BEAT_GOLD
const LABELS := ["MAZE_FORWARD","MAZE_LEFT","MAZE_RIGHT"]
var maze: Maze
var section := -1
var route: Array[Dictionary] = []
# 두 칸 전진하고 모퉁이를 돌아 출구까지 세 칸. 두 번째 복도는 좌우를 뒤집는다.
const SHORT_HALL := ["######","#...E#","#.####","#S####","######"]
var corridor := Corridor.new()
var key_style := StyleBoxFlat.new()

func _init() -> void:
	super()
	add_child(corridor)
	key_style.set_corner_radius_all(15)
	key_style.set_border_width_all(2)

func setup(play: Judge) -> void:
	super(play)
	maze = play as Maze
	rewound()

func rewound() -> void:
	super()
	section = -1

func refresh(ms: int) -> void:
	super(ms)
	if judge.games.is_empty():
		return
	var group := judge.group_of(ms)
	if group!=section:
		section = group
		route = judge.notes.filter(func(n): return n.group==group)
		var grid := SHORT_HALL.duplicate()
		if route[2].lane==Maze.LEFT:
			for y in grid.size():
				grid[y] = grid[y].reverse()
		maze = Maze.new({"rooms":[grid],"bpm":60000.0/judge.beat,"start":route[0].at,
			"ending":route[-1].at+judge.beat,"end":judge.groups[group][1]},true)
		maze.tapes.append(0)  # 독립판의 테이프 대신 출구 발자국만 켠다.
	# 카메라는 판정이 끝난 동작까지만 따라간다. 놓쳐도 다음 박의 길은 그대로다.
	while maze.next<route.size():
		var n := route[maze.next]
		if not n.missed and (n.hit<0 or n.hit>ms):
			break
		maze.move_one(maze.notes[maze.next],n.lane,n.hit if n.hit>=0 else ms)
		maze.next += 1
	maze.hurt_at = judge.hurt_at

func button(i: int) -> Rect2:
	return Rect2([151,25,277][i],size.y-118,118,92)

func lane_at(at: Vector2) -> int:
	for i in 3:
		if button(i).grow(4).has_point(at):
			return i
	return -1

func _draw() -> void:
	if not maze:
		return
	var phase := fposmod(t,maze.beat)/maze.beat
	var flash := 0.0 if reduced or still else 1.0-smoothstep(0.0,0.34,phase)
	var area := Rect2(Vector2.ZERO,size)
	corridor.render(maze,t,reduced,flash,size)
	draw_texture_rect(corridor.get_texture(),area,false)
	draw_rect(Rect2(Vector2.ZERO,size),daylight)
	if not live:
		if not still:
			draw_texture_rect(hand_art,Rect2(size.x-132,size.y-126,144,144),false)
		if still and maze.together():
			draw_rect(area,Color(NIGHT,.48))
			var side := size.y*.7
			draw_texture_rect(before.worker,Rect2(mid()-side/2,size.y*.04,side,side),false)
			text(tr("MAZE_TOGETHER"),Vector2(mid(),size.y*.8),34,YELLOW,NIGHT)
			tape_row(Vector2(mid(),size.y*.94))
		elif still:
			text(tr("MAZE_ESCAPED") if maze.escaped else tr("MAZE_FAILED"),Vector2(mid(),size.y*0.75),36,MINT if maze.escaped else LIGHT,NIGHT)
		return
	# 시야 가운데를 비우고 계기와 조작을 위아래에 둔다.
	draw_rect(Rect2(0,0,420,91),Color(Palette.NEWS_NIGHT,0.74))
	if section<0:
		radio()
	elif maze.next<route.size():
		var cue: String = LABELS[route[maze.next].lane]
		draw_rect(Rect2(128,105,164,42),Color(NIGHT,.88))
		text(cue,Vector2(mid(),126),25,YELLOW)
	var bob := 0.0 if reduced else sin(PI*clampf((t-maze.moved_at)/300.0,0.0,1.0))
	var reach := swing()
	var reach_dir := -1 if swing_lane == Maze.LEFT else 1 if swing_lane == Maze.RIGHT else 0
	draw_texture_rect(hand_art,Rect2(288-bob*5+reach_dir*18*reach,size.y-314+bob*9-24*reach,175,175),false)
	draw_rect(Rect2(0,size.y-185,420,185),Palette.NEWS_NIGHT)
	var left := maze.notes.size()-maze.next
	var ready := t>=maze.start-judge.window_ms and not maze.waiting(t) and left>0
	var on_beat := ready and minf(phase,1.0-phase)*maze.beat<=judge.window_ms
	var center := Vector2(mid(),roundf(size.y*.5+78))
	if not maze.waiting(t) and left>0:
		draw_circle(center,3,Color(LIGHT,.75),true,-1,true)
		ring(center,19,Color(MINT,.82) if on_beat else Color(LIGHT,.52),2)
		draw_circle(center,19+25*(1.0-phase),Color(YELLOW,.62),false,2.5+flash*0.8,true)
	if not reduced and t-maze.hurt_at<210:
		draw_rect(area,Color(RED,.24*(1.0-(t-maze.hurt_at)/210.0)))
	if section>=0:
		if left==0 and judge.clean(section):
			text(tr("MAZE_ESCAPED"),center,36,MINT,NIGHT)
	elif maze.lesson and left==0:
		text(tr("MAZE_PRACTICE_DONE"),center,46,MINT,NIGHT)
	elif maze.escaped or left==0:
		text(tr("MAZE_BOTH_OUT") if maze.together() else tr("MAZE_ESCAPED") if maze.escaped else tr("MAZE_TIME_UP"),center,46,MINT if maze.escaped else LIGHT,NIGHT)
	elif maze.waiting(t):
		text(tr("MAZE_NEXT_FLOOR"),center,34,MINT,NIGHT)
	elif t>=maze.start and not maze.watch:
		var idle := t-maxi(maxi(maze.start,maze.door_beat+roundi(2*maze.beat)),maze.moved_at)
		# 시야 옆으로 난 통로를 표시한다. 이미 밟은 쪽은 흐리게 보인다.
		for side in [-1,1]:
			var next_cell: Vector2i = maze.cell+Maze.DIRS[posmod(maze.facing+side,4)]
			if not maze.distance.has(next_cell):
				continue
			var tip := size/2+Vector2(side*188,0)
			var points := PackedVector2Array([tip+Vector2(-11*side,-13),tip,tip+Vector2(-11*side,13)])
			draw_polyline(points,Color(NIGHT,.63),9,true)
			var ink := Color(PAPER,.55) if maze.trail.has(next_cell) else YELLOW
			if maze.room not in maze.tapes and maze.combo>=Maze.TRAIL_COMBO and maze.tape_distance[next_cell]<maze.tape_distance[maze.cell]:
				ink = VIOLET
				draw_texture_rect(tape_art,Rect2(tip-Vector2(18+side*42,12),Vector2(36,24)),false)
			draw_polyline(points,ink,5,true)
		if idle>=2*maze.beat:
			text(tr("MAZE_EXIT_HINT").format({"way":tr(LABELS[maze.direction()])}),Vector2(mid(),size.y-225),22,MINT,NIGHT)
		elif not maze.distance.has(maze.cell+Maze.DIRS[maze.facing]):
			text(tr("MAZE_TURN"),Vector2(mid(),size.y-225),20,LIGHT,NIGHT)
	controls(phase,on_beat,left)

func tape_row(at: Vector2) -> void:
	for i in maze.rooms.size():
		var p := at+Vector2((i-1)*36,0)
		var tint := Color.WHITE if i in maze.tapes else Color(.56,.53,.67)
		draw_texture_rect(tape_art,Rect2(p-Vector2(16,10),Vector2(32,21)),false,tint)

# 갈림길에 닿기 전부터 양쪽 목적지를 읽을 시간을 준다. 지나친 길은 재촉하지 않는다.
func fork_hint() -> String:
	var at := maze.cell
	var behind := posmod(maze.facing+2,4)
	for ahead in 3:
		var tape := maze.next_side(at,maze.tape_distance)
		var exit_side := maze.next_side(at,maze.distance)
		if tape<0 or exit_side<0 or tape==behind or exit_side==behind:
			break
		if tape!=exit_side:
			if ahead==0:
				return tr("MAZE_FORK").format({"exit":tr(LABELS[maze.direction()]), "tape":tr(LABELS[maze.direction(true)])})
			var turn: String = [tr("MAZE_TAPE_AHEAD"),tr("MAZE_TAPE_RIGHT"),"",tr("MAZE_TAPE_LEFT")][posmod(tape-maze.facing,4)]
			return tr("MAZE_FORK_AHEAD").format({"n":int(ahead), "side":turn})
		if tape!=maze.facing:
			break
		at += Maze.DIRS[tape]
	return ""

func radio() -> void:
	var age := t-maze.picked_at
	var playing := age>=0 and age<3*maze.beat
	var message := ""
	if playing:
		message = RADIO[maze.tapes.size()-1]
	elif t<maze.start:
		message = tr("MAZE_TIP_TAPES")
	elif maze.tapes.size()==maze.rooms.size() and not maze.escaped:
		message = tr("MAZE_TIP_EXIT")
	elif maze.room not in maze.tapes and not maze.waiting(t):
		if maze.combo<Maze.TRAIL_COMBO:
			message = tr("MAZE_TIP_COMBO")
		else:
			message = fork_hint()
			if not message and maze.combo==Maze.TRAIL_COMBO:
				message = tr("MAZE_TIP_TRAIL")
	var width := 380 if message else 124
	draw_rect(Rect2(20,102,width,38),Color(NIGHT,.85))
	tape_row(Vector2(82,121))
	if message:
		draw_rect(Rect2(142,110,2,22),Color(LIGHT,.25))
		text(message,Vector2(272,121),18,VIOLET if not playing else LIGHT)
	if playing and not reduced and age<460:
		var u := float(age)/460
		var p := Vector2(82+(maze.tapes.back()-1)*36,121)
		draw_circle(p,15+u*21,Color(YELLOW,1-u),false,4,true)
		for i in 6:
			var ray := Vector2.RIGHT.rotated(TAU*i/6)
			draw_line(p+ray*(21+u*22),p+ray*(29+u*23),Color(LIGHT,1-u),3,true)

func controls(phase: float, on_beat: bool, left: int) -> void:
	var middle := Vector2(mid(),size.y-152)
	text(tr("MAZE_SIGN") if section>=0 else "B%02d / 03"%(maze.room+1),Vector2(77,middle.y),20,YELLOW)
	text(tr_n("MAZE_LEFT_BEATS","MAZE_LEFT_BEATS",int(left)).format({"n":int(left)}),Vector2(340,middle.y),20,RED if left<=12 else LIGHT)
	for side in [-1,1]:
		var end := middle+Vector2(side*67,0)
		draw_line(middle,end,Color(LIGHT,.33),2)
		draw_circle(middle.lerp(end,1.0-phase),5,YELLOW,true,-1,true)
	draw_circle(middle,16,MINT if on_beat else NIGHT,true,-1,true)
	draw_circle(middle,16,LIGHT,false,2,true)
	text(tr("MAZE_TAP") if on_beat else "·",middle,19,NIGHT if on_beat else LIGHT)
	for i in 3:
		var rect := button(i)
		var tapped := maze.lane_used==i and t>=maze.moved_at and t-maze.moved_at<210
		if tapped and not reduced:
			rect.position.y += 4
		elif i == swing_lane:
			rect.position.y += 9 * swing()
		var target: bool = i==Maze.FORWARD if section<0 else left>0 and i==route[maze.next].lane
		var ink := NIGHT if tapped or target else PAPER
		key_style.bg_color = MINT if tapped else YELLOW if target else Color(NIGHT,.72)
		key_style.border_color = MINT if tapped else YELLOW if target else Color(PAPER,.78)
		draw_style_box(key_style,rect)
		var tip := rect.get_center()+Vector2(0,-14)
		var dir := [Vector2.UP,Vector2.LEFT,Vector2.RIGHT][i] as Vector2
		var base := tip-dir*15
		var point := tip+dir*15
		if i!=Maze.FORWARD:
			base.y += 14
			tip.y -= 6
			point.y -= 6
		draw_polyline(PackedVector2Array([base,tip-dir*15,point]),ink,5,true)
		draw_polyline(PackedVector2Array([point-dir*13+dir.orthogonal()*13,point,point-dir*13-dir.orthogonal()*13]),ink,5,true)
		text(LABELS[i],rect.get_center()+Vector2(0,23),20,ink)
