extends Control

const Catalog = preload("res://game/show_catalog.gd")

const Palette = preload("res://game/palette.gd")

# 각 밴드의 칸 수에 따라 눈금 간격을 나눈다. 마지막 칸은 각 밴드의 리믹스다.
signal turned(channel: int)
signal tap_hint(slot: int)
const CHANNELS := Catalog.CHANNELS
const Goals = preload("res://game/goals.gd")
var slots := CHANNELS
var step := TAU/CHANNELS
var marks: Array[Color] = []
var crowns: Array[bool] = []
var locks: Array[bool] = []
var star := true       # 마지막 칸이 리믹스인 밴드에만 별을 그린다.
const INK := Palette.INK
const RED := Palette.RED
var knob: Texture2D = preload("res://art/tv/selector.svg")
var value := 0
var still := false      # 동작 줄이기
var shown := 0.0        # 지금 그리는 손잡이 각도
var finger := -100      # 돌리고 있는 손가락. 없으면 -100
const RIM := 62.0/172.0   # 손잡이 바깥, 눈금이 있는 자리
const REACH := 12.0     # 가운데에서 이보다 가까우면 각도를 믿지 않는다
var held := Vector2.ZERO # 직전 손가락 자리. 가운데에서 본 값이다.
var down := Vector2.ZERO # 처음 누른 자리
var twist := 0.0        # 마지막으로 걸린 칸에서 더 돌린 각도
var travel := 0.0       # 누른 자리에서 가장 멀리 간 거리. 작으면 톡 누른 것이다.

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func center() -> Vector2:
	return size/2

func band(studio: bool, records) -> void:
	var count := Catalog.DESKS if studio else CHANNELS
	if count!=slots:
		let_go()
		slots = count
		step = TAU/slots
	star = true
	marks.clear()
	crowns.clear()
	locks.clear()
	for i in slots:
		var id := Catalog.record(Catalog.desk_track(i)) if studio else i
		var open: bool = records.unlocked(id)
		locks.append(not open)
		var gold: bool = records.best(id)>=records.ENDING
		marks.append(Palette.GOLD if gold else Color(INK,0.65 if open else 0.22))
		crowns.append(bool(records.best(id,"crown")))

# 오락실처럼 방송 기록과 관계없는 칸을 건다.
func custom(colors: Array[Color], crowned: Array[bool], remix := false) -> void:
	if star!=remix or slots!=colors.size():
		let_go()
	star = remix
	slots = colors.size()
	step = TAU/slots
	locks.clear()
	marks = colors
	crowns = crowned

func choose(index: int, animate := true) -> void:
	value = index
	if still or not animate:
		shown = value*step
	queue_redraw()

func press(id: int, at: Vector2) -> bool:
	if finger!=-100 or at.distance_to(center())>size.x/2+10:
		return false
	finger = id
	held = at-center()
	down = held
	twist = 0
	travel = 0
	tap_hint.emit(tap_slot(held))
	queue_redraw()
	return true

func drag(id: int, at: Vector2) -> void:
	if id!=finger:
		return
	var before := held
	held = at-center()
	travel = maxf(travel,held.distance_to(down))
	# 가운데를 지나면 각도가 크게 튀므로 돌리지 않고, 벗어난 자리에서 다시 잡는다.
	if Geometry2D.get_closest_point_to_segment(Vector2.ZERO,before,held).length()<REACH:
		return
	twist += before.angle_to(held)
	# 칸의 60%를 넘겨야 걸려서 경계에서 두 채널을 오가지 않는다.
	while absf(twist)>step*0.6:
		var way := 1 if twist>0 else -1
		twist -= way*step
		value = posmod(value+way,slots)
		travel = INF   # 한 번이라도 돌렸으면 톡 누른 것이 아니다.
		turned.emit(value)
	queue_redraw()

# 손잡이는 다음 칸, 둘레의 눈금은 해당 칸이다. 미리 읽기와 실제 선택에 같은 기준을 쓴다.
func tap_slot(spot: Vector2) -> int:
	if spot.length()>size.x*RIM:
		return posmod(roundi(Vector2.UP.angle_to(spot)/step),slots)
	return posmod(value+1,slots)

func release(id: int, at: Vector2, canceled := false) -> void:
	if id!=finger:
		return
	var spot := at-center()
	var tap := not canceled and maxf(travel,spot.distance_to(down))<=REACH
	finger = -100
	twist = 0
	queue_redraw()
	var next := tap_slot(spot) if tap else value
	if next!=value:
		value = next
		turned.emit(value)
	tap_hint.emit(-1)

func let_go() -> void:
	if finger!=-100:
		tap_hint.emit(-1)
	finger = -100
	twist = 0
	queue_redraw()

func _process(delta) -> void:
	var goal := value*step+(twist if finger!=-100 else 0.0)
	var gap := angle_difference(shown,goal)
	if absf(gap)<0.002:
		return
	shown = goal if still else shown+gap*minf(1,delta*24)
	queue_redraw()

func _draw() -> void:
	# 눈금과 빛은 TV에 고정하고 손잡이만 돌린다.
	var scale_by := Vector2.ONE * size.x / 172.0
	draw_set_transform(center(),0,scale_by)
	for i in marks.size():
		var point := Vector2.UP.rotated(i*step)*74
		var tint := marks[i]
		var locked := i<locks.size() and locks[i]
		if i==value:
			draw_circle(point,12 if locked else 10,RED,false,2.5,true)
		if locked:
			var muted := Color(INK,0.58)
			draw_arc(point+Vector2(0,-2),4.2,PI,TAU,10,muted,2.6,true)
			draw_rect(Rect2(point-Vector2(6,2),Vector2(12,9)),muted)
			draw_circle(point+Vector2(0,2),1.5,Palette.PAPER,true,-1,true)
		elif star and i==slots-1:
			draw_texture_rect_region(Goals.ART,Rect2(point-Vector2.ONE*9,Vector2.ONE*18),Goals.STAR,tint)
		else:
			if tint.a==1:
				draw_circle(point,5.4,INK,true,-1,true)
			draw_circle(point,4.0,tint,true,-1,true)
		if crowns[i]:
			var spark := point+Vector2(11,-6)
			draw_line(spark-Vector2(0,4),spark+Vector2(0,4),INK,2,true)
			draw_line(spark-Vector2(3,0),spark+Vector2(3,0),INK,2,true)
	draw_circle(Vector2(0,3),59,INK,true,-1,true)
	draw_circle(Vector2(0,3),55,Color("d7af83"),true,-1,true)
	var face := Vector2(0,0 if still or finger==-100 else 2)
	draw_circle(face,58,INK,true,-1,true)
	draw_circle(face,54,Palette.LIGHT,true,-1,true)
	draw_arc(face,50,0.3,1.8,40,Palette.PAPER,6,true)
	draw_set_transform(center()+face*scale_by,shown,scale_by)
	draw_texture_rect(knob,Rect2(-56,-56,112,112),false)
	draw_set_transform(Vector2.ZERO)
