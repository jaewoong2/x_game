extends Control

# 방송국의 밤 벽과 채널을 돌리거나 방송을 시작할 때 무대에서 열리는 셔터.
const NIGHT := Color("2b2f4a")
const DURATION := 0.18
var shutter := false
var age := 0.0

func _init(switching := false):
	shutter = switching

func _ready():
	set_process(shutter)

func _process(delta):
	age += delta
	if age >= DURATION:
		queue_free()
	else:
		queue_redraw()

func _draw():
	if shutter:
		var h := size.y*0.5*pow(1.0-clampf(age/DURATION,0,1),2)
		var edge := minf(h,4)
		for y in [0.0,size.y-h]:
			draw_rect(Rect2(0,y,size.x,h),NIGHT)
			draw_rect(Rect2(0,h-edge if y==0 else y,size.x,edge),Color("e2674e"))
		return
	draw_rect(Rect2(Vector2.ZERO,size),NIGHT)
