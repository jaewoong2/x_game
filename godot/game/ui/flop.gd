extends Control

# 시청률 50% 미만일 때 결과와 속보 이미지에 넣는 '생방송 대참사' 그림. 그날 출연자의 실루엣 위에 해골과 까마귀를 찍는다.
const Cutin = preload("res://game/cutin.gd")
const SHADE := Color(0.29,0.2,0.2,0.5)
var art: Texture2D
var headline := "생방송 대참사"

func setup(picture: Texture2D) -> void:
	art = picture
	mouse_filter = MOUSE_FILTER_IGNORE

func _draw() -> void:
	var k := size.y/160.0
	var mid := size/2
	draw_texture_rect(art,Rect2(mid.x-76*k,0,152*k,152*k),false,SHADE)
	Cutin.draw(self,Cutin.Kind.CROW,mid+Vector2(82,-42)*k,54*k)
	Cutin.pile(self,mid+Vector2(0,12)*k,56*k,3)
	Cutin.ribbon(self,headline,mid+Vector2(0,56)*k,206*k,roundi(23*k),-2)
