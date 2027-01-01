extends Control

const Palette = preload("res://game/palette.gd")

# 결과 TV 속 성적표. 다섯 편 연속은 방송별로, 2인 교대는 두 사람을 나란히 보여 준다.
const FONT = Palette.FONT
const Goals = preload("res://game/goals.gd")
const INK := Palette.INK
const FADED := Color("7a5a48")
const HALVES := [Color("e0e5ff"),Color("ffdfeb")]
var rows: Array = []     # [이름, 시청률]
var duo: Dictionary = {} # bar_stats()의 1P, 2P 수

static func rate(stats: Dictionary, player: int) -> int:
	return floori(100.0*stats["p%d_hits"%player]/maxi(1,stats["p%d_total"%player]))

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func line(text: String, at: Vector2, px: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT, wide := 160.0) -> void:
	var from := at.x if align==HORIZONTAL_ALIGNMENT_LEFT else at.x-wide if align==HORIZONTAL_ALIGNMENT_RIGHT else at.x-wide/2
	draw_string(FONT,Vector2(from,at.y+px*0.36),text,align,wide,px,color)

func _draw() -> void:
	if not duo.is_empty():
		for i in 2:
			var x := size.x*(0.25+0.5*i)
			draw_rect(Rect2(size.x/2*i,0,size.x/2,size.y),HALVES[i])
			line("%dP"%(i+1),Vector2(x,size.y*0.27),24,FADED,HORIZONTAL_ALIGNMENT_CENTER)
			line("%d%%"%rate(duo,i+1),Vector2(x,size.y*0.52),42,INK,HORIZONTAL_ALIGNMENT_CENTER)
			line(tr("BOARD_DUO").format({"total":int(duo["p%d_total"%(i+1)]), "hits":int(duo["p%d_hits"%(i+1)])}),Vector2(x,size.y*0.72),16,FADED,HORIZONTAL_ALIGNMENT_CENTER)
		return
	var step := (size.y-28)/rows.size()
	for i in rows.size():
		var y := 14+step*(i+0.5)
		line(rows[i][0],Vector2(36,y),20,INK)
		line("%d%%"%floori(rows[i][1]),Vector2(size.x*0.58,y),16,FADED,HORIZONTAL_ALIGNMENT_RIGHT)
		for j in 3:
			draw_texture_rect_region(Goals.ART,Rect2(size.x-118+j*25,y-15,30,30),Goals.STAR,Goals.WON if j<Goals.earned(rows[i][1]) else Goals.LEFT)
