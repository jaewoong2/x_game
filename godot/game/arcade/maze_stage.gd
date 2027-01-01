extends "res://game/arcade/arcade_stage.gd"

const Maze = preload("res://game/arcade/maze_judge.gd")
const Corridor = preload("res://game/arcade/maze_camera.gd")
const HAND = preload("res://art/arcade/backrooms_hand.png")
const MINT := Palette.MINT
const NIGHT := Palette.NIGHT
const YELLOW := Palette.BEAT_GOLD
const LABELS := ["전진","좌회전","우회전"]
var maze: Maze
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
	if not live:
		if still:
			text("탈출 성공!" if maze.escaped else "탈출 실패",Vector2(mid(),size.y*0.75),36,MINT if maze.escaped else LIGHT,NIGHT)
		return
	# 시야 가운데를 비우고 계기와 조작을 위아래에 둔다.
	draw_rect(Rect2(0,0,420,91),Color(Palette.NEWS_NIGHT,0.74))
	var bob := 0.0 if reduced else sin(PI*clampf((t-maze.moved_at)/300.0,0.0,1.0))
	draw_texture_rect(HAND,Rect2(288-bob*5,size.y-314+bob*9,175,175),false)
	draw_rect(Rect2(0,size.y-185,420,185),Palette.NEWS_NIGHT)
	var left := maze.notes.size()-maze.next
	var ready := t>=maze.start-maze.WINDOW and not maze.waiting(t) and left>0
	var on_beat := ready and minf(phase,1.0-phase)*maze.beat<=maze.WINDOW
	var center := Vector2(mid(),roundf(size.y*.5+78))
	if not maze.waiting(t) and left>0:
		draw_circle(center,3,LIGHT,true,-1,true)
		ring(center,19,MINT if on_beat else Color(LIGHT,.74),2)
		draw_circle(center,19+25*(1.0-phase),YELLOW,false,3+flash,true)
	if not reduced and t-maze.hurt_at<210:
		draw_rect(area,Color(RED,.24*(1.0-(t-maze.hurt_at)/210.0)))
	if maze.escaped or left==0:
		text("탈출 성공!" if maze.escaped else "시간 끝!",center,46,MINT if maze.escaped else LIGHT,NIGHT)
	elif maze.waiting(t):
		text("다음 층으로!",center,34,MINT,NIGHT)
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
			draw_polyline(points,Color(PAPER,.55) if maze.trail.has(next_cell) else YELLOW,5,true)
		if idle>=2*maze.beat:
			text("출구 힌트  ·  "+LABELS[maze.direction()],Vector2(mid(),size.y-225),22,MINT,NIGHT)
		elif not maze.distance.has(maze.cell+Maze.DIRS[maze.facing]):
			text("방향을 돌려요",Vector2(mid(),size.y-225),20,LIGHT,NIGHT)
	controls(phase,on_beat,left)

func controls(phase: float, on_beat: bool, left: int) -> void:
	var middle := Vector2(mid(),size.y-152)
	text("B%02d / 03"%(maze.room+1),Vector2(77,middle.y),20,YELLOW)
	text("남은 %d박"%left,Vector2(340,middle.y),20,RED if left<=12 else LIGHT)
	for side in [-1,1]:
		var end := middle+Vector2(side*67,0)
		draw_line(middle,end,Color(LIGHT,.33),2)
		draw_circle(middle.lerp(end,1.0-phase),5,YELLOW,true,-1,true)
	draw_circle(middle,16,MINT if on_beat else NIGHT,true,-1,true)
	draw_circle(middle,16,LIGHT,false,2,true)
	text("톡" if on_beat else "·",middle,19,NIGHT if on_beat else LIGHT)
	for i in 3:
		var rect := button(i)
		var tapped := maze.lane_used==i and t>=maze.moved_at and t-maze.moved_at<210
		if tapped and not reduced:
			rect.position.y += 4
		var ink := NIGHT if tapped or i==Maze.FORWARD else PAPER
		key_style.bg_color = MINT if tapped else YELLOW if i==Maze.FORWARD else Color(NIGHT,.72)
		key_style.border_color = MINT if tapped else YELLOW if i==Maze.FORWARD else Color(PAPER,.78)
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
