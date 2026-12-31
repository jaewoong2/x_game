extends Control

const Palette = preload("res://game/palette.gd")

# 시청률 100%에서만 한 번 내리는 금빛 종이. 입력을 막지 않고 다 내리면 사라진다.
const COLORS := [Palette.GOLD,Palette.LIGHT,Palette.RED]
const LENGTH := 2.4
var age := 0.0

var rng := RandomNumberGenerator.new()

func _process(delta) -> void:
	age += delta
	if age>=LENGTH:
		queue_free()
	else:
		queue_redraw()

func _draw() -> void:
	rng.seed = 7
	for i in 46:
		var from := rng.randf()
		var u := (age-rng.randf()*0.6)/1.7
		if u<=0 or u>=1:
			continue
		var x := size.x*from+16*sin(u*7+i)
		draw_set_transform(Vector2(x,lerpf(-16,size.y*0.92,u)),i+u*8,Vector2(1,0.35+0.65*absf(cos(u*11+i))))
		draw_rect(Rect2(-4,-8,8,16),Color(COLORS[0 if i%4<2 else i%4-1],1-smoothstep(0.8,1.0,u)))
	draw_set_transform(Vector2.ZERO)
