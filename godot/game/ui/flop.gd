extends Control

# 시청률 50% 미만일 때 결과와 속보 이미지에 넣는 '생방송 대참사' 그림. 그날 출연자의 실루엣 위에 해골과 까마귀를 찍는다.
# 우는 그림이 따로 있는 방송은 실루엣과 해골 대신 그 그림을 제 색으로 보여 준다.
const Cutin = preload("res://game/cutin.gd")
const Track = preload("res://game/show_catalog.gd").Track
const SAD := {Track.OFFICE:preload("res://art/baseball_flop.png")}
const SHADE := Color(0.29,0.2,0.2,0.5)
var art: Texture2D
var sad := false
var headline := tr("RESULT_FLOP_RIBBON")

func setup(picture: Texture2D, track := -1) -> void:
	sad = SAD.has(track)
	art = SAD[track] if sad else picture
	mouse_filter = MOUSE_FILTER_IGNORE

func _draw() -> void:
	var k := size.y/160.0
	var mid := size/2
	if sad:   # 리본이 그림 아래쪽을 가리지 않게 조금 작게 올려 그린다.
		draw_texture_rect(art,Rect2(mid.x-63*k,-2*k,126*k,126*k),false)
	else:
		draw_texture_rect(art,Rect2(mid.x-76*k,0,152*k,152*k),false,SHADE)
	Cutin.draw(self,Cutin.Kind.CROW,mid+Vector2(82,-42)*k,54*k)
	if not sad:
		Cutin.pile(self,mid+Vector2(0,12)*k,56*k,3)
	Cutin.ribbon(self,headline,mid+Vector2(0,56)*k,206*k,roundi(23*k),-2)
