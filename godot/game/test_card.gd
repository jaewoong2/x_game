extends Control

const Palette = preload("res://game/palette.gd")

# 광고 전에 TV에 나오는 화면 조정 줄무늬. 게임의 색만 쓰고 움직이지 않는다.
const BARS := [Palette.LIGHT, Palette.GOLD, Color("a9c7b4"), Color("8fb0c4"), Color("c79bb0"), Palette.RED, Palette.DUSK]

func _init() -> void:
	material = ShaderMaterial.new()
	material.shader = preload("res://game/test_card.gdshader")

func _draw() -> void:
	var wide := size.x/BARS.size()
	var tall := size.y*0.76
	for i in BARS.size():
		draw_rect(Rect2(i*wide,0,wide+1,tall),BARS[i])
	draw_rect(Rect2(0,tall,size.x,size.y-tall),Palette.NIGHT)
	for i in BARS.size():
		if i%2==1:
			draw_rect(Rect2(i*wide,tall,wide+1,size.y*0.08),BARS[-1-i])
	# 색이 번진 경계
	for i in range(1,BARS.size()):
		for s in 5:
			draw_rect(Rect2(i*wide+s*1.6,0,1.6,tall),Color(BARS[i-1],0.75-s*0.15))
