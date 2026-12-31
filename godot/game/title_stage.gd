extends "res://game/stage.gd"

# 메뉴 음악의 두 번째와 네 번째 박에 첫 방송의 숟가락이 닿는다.
const STUDIO = preload("res://art/tv/title_studio.png")
const SHADOW = preload("res://game/title_shadow.gdshader")

func _init():
	super()
	play = Round.new({"patterns":"26"},true)
	t = Round.INTRO
	material = ShaderMaterial.new()
	material.shader = SHADOW

func refresh(song_ms: int, _result: Dictionary = {}):
	t = Round.INTRO + (0 if reduced else posmod(song_ms,4*Round.BEAT))
	queue_redraw()

func tv_top() -> float:
	return (size.y-800)*0.36-52

func logo_rect() -> Rect2:
	return Rect2(60,tv_top()+286-60,300,120)

func _draw():
	var top := tv_top()
	var counter := size.y*0.70
	# TV와 조리대 높이는 따로 맞춘다. 화면이 길면 가운데 벽만 길어진다.
	draw_texture_rect_region(STUDIO,Rect2(0,top,420,430),Rect2(0,0,841,860))
	draw_texture_rect_region(STUDIO,Rect2(0,top+430,420,counter-top-430),Rect2(0,860,841,501))
	draw_chef(Vector2(100,counter+3),minf(210,size.y*0.27),chef_frame())
	draw_texture_rect_region(STUDIO,Rect2(0,counter,420,size.y-counter),Rect2(0,1361,841,509))
	dessert(Vector2(250,counter+30),0.736,pose(),true)
