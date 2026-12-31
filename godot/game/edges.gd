extends Control

# board 뒤에서 배경만 이어 그린다. 안전 영역과 입력 좌표는 main.fit()이 정한 그대로 둔다.
const Cast = preload("res://game/cast.gd")
const StudioCast = preload("res://game/studio_cast.gd")
const MENU := -1
const TITLE := -2
const FADE_WIDTH := 36.0
var channel := MENU
var tint := Color.TRANSPARENT
var shade := Color.TRANSPARENT
var bounds := Rect2()

func _ready():
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	process_priority = 1  # 리믹스가 방송을 바꾼 뒤 같은 프레임에 반영한다.

func _process(_delta):
	var game = get_parent()
	var board: Control = game.board
	if board.scale.x <= 0:
		return
	var screen := Rect2(-board.position / board.scale, game.size / board.scale)
	var next := MENU
	if game.mode=="title":
		next = TITLE
	elif game.stage.visible and game.mode!="home":
		next = game.stage.active_channel()
	var light: Color = game.effects.slot_tint if game.mode=="play" else Color.TRANSPARENT
	var overlay := Color.TRANSPARENT
	if game.mode=="pause":
		overlay = Color("191b2ea8")
	elif game.mode=="review":
		overlay = Color("191b2e88")
	if screen==bounds and size==board.size and scale==board.scale and next==channel and light==tint and overlay==shade:
		return
	position = board.position
	scale = board.scale
	size = board.size
	bounds = screen
	channel = next
	tint = light
	shade = overlay
	queue_redraw()

func _draw():
	# 메뉴의 남색 벽은 프로젝트 바탕색과 같다.
	if channel==MENU:
		return
	# 벽과 바닥만 가장자리에서 반사한다. 인물, 글자, 단추는 포함하지 않는다.
	for x in range(-1,2):
		var margin := -bounds.position.x if x<0 else bounds.end.x-size.x
		if x!=0 and margin<0.001:
			continue
		# 넓은 화면에서는 원화 속 카메라나 벽시계까지 반복되지 않게 끝부분만 쓴다.
		var stretch := clampf(margin/4,1,FADE_WIDTH/4) if x!=0 else 1.0
		for y in [0,-1,1]:
			if (x==0 and y==0) or (y<0 and bounds.position.y>=-0.001) or (y>0 and bounds.end.y<=size.y+0.001):
				continue
			var origin := Vector2(size.x*(1+stretch) if x>0 else 0.0,size.y*2 if y>0 else 0.0)
			draw_set_transform(origin,0,Vector2(1.0 if x==0 else -stretch,1 if y==0 else -1))
			draw_room(y)
		if x!=0 and margin>FADE_WIDTH:
			fade_side(x,margin)

func fade_side(side: int, width: float):
	var night: Color = get_parent().NIGHT
	var clear := Color(night,0)
	var end := FADE_WIDTH
	draw_set_transform(Vector2(size.x if side>0 else 0.0,bounds.position.y),0,Vector2(side,1))
	draw_polygon(PackedVector2Array([Vector2.ZERO,Vector2(end,0),Vector2(end,bounds.size.y),Vector2(0,bounds.size.y)]),
		PackedColorArray([clear,night,night,clear]))
	draw_rect(Rect2(end,0,width-end,bounds.size.y),night)

func draw_room(row: int):
	var game = get_parent()
	var line := size.y*0.32
	match channel:
		TITLE:
			# 위는 원화 첫 줄의 벽, 옆은 조명 줄, 아래는 조리대만 잇는다.
			var counter := size.y*0.70
			var studio: Texture2D = game.TitleStage.STUDIO
			if row<0:
				draw_texture_rect_region(studio,Rect2(Vector2.ZERO,size),Rect2(0,0,841,64))
				return
			if row==0 and game.hud.has("title"):
				var top: float = game.hud.title.tv_top()
				draw_texture_rect_region(studio,Rect2(0,top,420,430),Rect2(0,0,841,860))
				draw_texture_rect_region(studio,Rect2(0,top+430,420,counter-top-430),Rect2(0,860,841,501))
			draw_texture_rect_region(studio,Rect2(0,counter,420,size.y-counter),Rect2(0,1361,841,509))
		0:
			var room: Texture2D = game.Stage.ROOM
			var top := line-237
			if top>0:
				draw_texture_rect_region(room,Rect2(0,0,420,top+1),Rect2(0,0,941,100))
			draw_texture_rect_region(room,Rect2(0,top,420,282),Rect2(0,0,941,630))
			draw_texture_rect_region(room,Rect2(0,line+42,420,size.y-line-42),Rect2(0,628,941,1044))
		6:
			draw_rect(Rect2(0,0,size.x,line),StudioCast.NIGHT)
			draw_rect(Rect2(0,line,size.x,14),Color("c9a982"))
			draw_rect(Rect2(0,line+14,size.x,size.y-line-14),StudioCast.CREAM)
			draw_line(Vector2(0,line),Vector2(size.x,line),StudioCast.INK,3)
		_:
			var cast = game.stage.cast
			Cast.room_art(self,cast.scenery,line,cast.marks)
			Cast.room_front(self,cast.scenery,line,cast.marks)
	if tint.a>0:
		draw_rect(Rect2(0,0,size.x,line),tint)
	if shade.a>0:
		draw_rect(Rect2(Vector2.ZERO,size),shade)
