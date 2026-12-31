extends Control

# 채널을 돌리는 동안 TV 화면에만 잠깐 나오는 지지직. 번쩍이지 않게 한 번에 옅어지기만 한다.
const DURATION := 0.22
var age := 0.0

func _process(delta):
	age += delta
	if age>=DURATION:
		queue_free()
	else:
		queue_redraw()

func _draw():
	var fade := 1.0-age/DURATION
	draw_rect(Rect2(Vector2.ZERO,size),Color(0.12,0.16,0.17,0.85*fade))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(age*30)
	for i in 260:
		var w := rng.randf_range(3,16)
		var p := Vector2(rng.randf()*(size.x-w),rng.randf()*(size.y-3))
		draw_rect(Rect2(p,Vector2(w,rng.randf_range(1.5,3))),Color(1,0.98,0.92,rng.randf_range(0.2,0.75)*fade))
	# 화면이 위에서 아래로 한 번 흐른다.
	draw_rect(Rect2(0,size.y*(1-fade)-14,size.x,28),Color(1,1,1,0.18*fade))
