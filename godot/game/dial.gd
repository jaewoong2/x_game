extends Control

# TV의 채널 다이얼. 끌어서 돌리면 60도마다 걸리고, 톡 누르면 다음 채널로 간다. 마지막 칸은 특집 리믹스다.
signal turned(channel: int)
const CHANNELS := 6
const STEP := TAU/CHANNELS
const KNOB := 0.94      # 다이얼 전체 반지름에 대한 손잡이 크기
var knob: Texture2D
var value := 0
var still := false      # 동작 줄이기
var shown := 0.0        # 지금 그리는 손잡이 각도
var finger := -100      # 돌리고 있는 손가락. 없으면 -100
const REACH := 12.0     # 가운데에서 이보다 가까우면 각도를 믿지 않는다
var held := Vector2.ZERO # 직전 손가락 자리. 가운데에서 본 값이다.
var down := Vector2.ZERO # 처음 누른 자리
var twist := 0.0        # 마지막으로 걸린 칸에서 더 돌린 각도
var travel := 0.0       # 누른 자리에서 가장 멀리 간 거리. 작으면 톡 누른 것이다.

func _init():
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func center() -> Vector2:
	return size/2

func choose(index: int, animate := true):
	value = index
	if still or not animate:
		shown = value*STEP
	queue_redraw()

func press(id: int, at: Vector2) -> bool:
	if finger!=-100 or at.distance_to(center())>size.x/2+10:
		return false
	finger = id
	held = at-center()
	down = held
	twist = 0
	travel = 0
	return true

func drag(id: int, at: Vector2):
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
	while absf(twist)>STEP*0.6:
		var way := 1 if twist>0 else -1
		twist -= way*STEP
		value = posmod(value+way,CHANNELS)
		travel = INF   # 한 번이라도 돌렸으면 톡 누른 것이 아니다.
		turned.emit(value)
	queue_redraw()

func release(id: int, at: Vector2, canceled := false):
	if id!=finger:
		return
	finger = -100
	twist = 0
	queue_redraw()
	if canceled or maxf(travel,(at-center()).distance_to(down))>REACH:
		return
	value = posmod(value+1,CHANNELS)
	turned.emit(value)

func let_go():
	finger = -100
	twist = 0
	queue_redraw()

func _process(delta):
	var goal := value*STEP+(twist if finger!=-100 else 0.0)
	var gap := angle_difference(shown,goal)
	if absf(gap)<0.002:
		return
	shown = goal if still else shown+gap*minf(1,delta*24)
	queue_redraw()

func _draw():
	draw_set_transform(center(),shown)
	var wide := size.x/2*KNOB
	draw_texture_rect(knob,Rect2(-wide,-wide,2*wide,2*wide),false)
	draw_set_transform(Vector2.ZERO)
