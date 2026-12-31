extends Control

const Palette = preload("res://game/palette.gd")

# 방송국의 밤 벽과 채널을 돌리거나 방송을 시작할 때 무대에서 열리는 셔터.
const NIGHT := Palette.NIGHT
const DURATION := 0.18
const DRIFT_SPEED := 14.0
# TV 뒤로 새어 나오는 빛과 선반 위치. 실제 전체 화면 배경은 edges.gd의 backdrop 셰이더가 이음새 없이 그린다.
var tone := Color.TRANSPARENT
var center := Vector2.ZERO
var shelf_y := -1.0
var beat := 0.0
var drift := 0.0
var shutter := false
var age := 0.0

func _init(switching := false) -> void:
	shutter = switching

func _ready() -> void:
	set_process(shutter)

func _process(delta) -> void:
	age += delta
	if age >= DURATION:
		queue_free()
	else:
		queue_redraw()

func _draw() -> void:
	if shutter:
		var h := size.y*0.5*pow(1.0-clampf(age/DURATION,0,1),2)
		var edge := minf(h,4)
		for y in [0.0,size.y-h]:
			draw_rect(Rect2(0,y,size.x,h),NIGHT)
			draw_rect(Rect2(0,h-edge if y==0 else y,size.x,edge),Palette.RED)
		return

func clear() -> void:
	shelf_y = -1.0
	beat = 0.0

func light(color: Color, at: Vector2, shelf := -1.0) -> void:
	tone = color
	center = at
	shelf_y = shelf
	beat = 0.0

func throb(amount: float) -> void:
	beat = amount

func step(delta: float, reduced: bool) -> void:
	if reduced:
		drift = 0.0
		beat = 0.0
	else:
		drift = fmod(drift + delta * DRIFT_SPEED, 64.0)
