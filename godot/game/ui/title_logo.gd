extends Control

# 손으로 쓴 제목. 메뉴 음악의 첫 박에 "쿵"이 내려앉고 다음 박에 "짝"이 튀어 오른다.
# 숟가락이 푸딩에 닿는 박과 "짝"이 같다.
const ART = preload("res://art/tv/logo.png")
const BEAT := 500
# 원본 그림의 영역과 화면에서의 폭, 바닥 가운데 자리. 그림을 바꾸면 다시 잰다.
const PARTS := {
	"channel": [Rect2(449,54,634,284),102.0,Vector2(161,54)],
	"kung": [Rect2(64,417,675,554),130.0,Vector2(94,167)],
	"jjak": [Rect2(824,400,634,533),120.0,Vector2(231,162)],
}
var ms := -1   # -1이면 가만히 있는다.

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE

func refresh(song_ms: int) -> void:
	ms = song_ms
	queue_redraw()

# 박에 닿은 순간 1이고 다음 박 전에 0으로 돌아온다.
func hit(first: int) -> float:
	if ms<0:
		return 0.0
	return pow(maxf(0,1-posmod(ms-first*BEAT,2*BEAT)/float(BEAT)),3)

func _draw() -> void:
	var kung := hit(0)
	var jjak := hit(1)
	part("channel",Vector2.ONE,0)
	part("kung",Vector2(1+0.05*kung,1-0.09*kung),0)
	part("jjak",Vector2(1-0.02*jjak,1+0.05*jjak),-5*jjak)

func part(id: String, stretch: Vector2, rise: float) -> void:
	var region: Rect2 = PARTS[id][0]
	var wide: float = PARTS[id][1]
	var at: Vector2 = PARTS[id][2]
	draw_set_transform(at+Vector2(0,rise),0,stretch)
	draw_texture_rect_region(ART,Rect2(-wide/2,-wide*region.size.y/region.size.x,wide,wide*region.size.y/region.size.x),region)
	draw_set_transform(Vector2.ZERO)
