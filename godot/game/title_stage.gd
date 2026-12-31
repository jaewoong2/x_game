extends Control

const Round = preload("res://game/round.gd")
const Kitchen = preload("res://game/kitchen.gd")
var play := Round.new({"patterns":"26"},true)
var t := Round.INTRO
var reduced := false

# 메뉴 음악의 두 번째와 네 번째 박에 첫 방송의 숟가락이 닿는다.
const STUDIO = preload("res://art/tv/title_studio.png")

func _init() -> void:
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func pose() -> Dictionary:
	return Kitchen.pose(play,t,reduced)

func chef_frame() -> int:
	return Kitchen.chef_frame(play,t,false)

func refresh(song_ms: int, _result: Dictionary = {}) -> void:
	t = Round.INTRO + (0 if reduced else posmod(song_ms,4*Round.BEAT))
	queue_redraw()

func tv_top() -> float:
	return (size.y-800)*0.36-52

# TV 화면의 안쪽.
func logo_rect() -> Rect2:
	return Rect2(48,tv_top()+197,322,176)

func _draw() -> void:
	var top := tv_top()
	var counter := size.y*0.70
	# TV와 조리대 높이는 따로 맞춘다. 화면이 길면 가운데 벽만 길어진다.
	draw_texture_rect_region(STUDIO,Rect2(0,top,420,430),Rect2(0,0,841,860))
	draw_texture_rect_region(STUDIO,Rect2(0,top+430,420,counter-top-430),Rect2(0,860,841,501))
	Kitchen.draw_chef(self,Vector2(100,counter+3),minf(210,size.y*0.27),chef_frame())
	draw_texture_rect_region(STUDIO,Rect2(0,counter,420,size.y-counter),Rect2(0,1361,841,509))
	Kitchen.dessert(self,play,t,reduced,false,false,Vector2(250,counter+30),0.736,pose(),true)
