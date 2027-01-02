extends Control

const Palette = preload("res://game/palette.gd")

const Catalog = preload("res://game/show_catalog.gd")
const Track = Catalog.Track

# board 뒤에서 배경만 이어 그린다. 안전 영역과 입력 좌표는 main.fit()이 정한 그대로 둔다.
const Cast = preload("res://game/cast.gd")
const BACKDROP_SHADER = preload("res://game/backdrop.gdshader")
const MENU := -1
const TITLE := -2
const CINEMA := -3
const ARCADE_BASE := 100
const FADE_WIDTH := 36.0
var channel := MENU
var shade := Color.TRANSPARENT
var bounds := Rect2()
var belt_ms := 0
var belt_transform := Transform2D.IDENTITY
var menu_material: ShaderMaterial
var menu_values := {}

# 같은 값을 다시 보내도 화면이 변경된 것으로 처리된다.
func set_menu_parameter(key: StringName, value: Variant) -> void:
	if menu_values.get(key)!=value:
		menu_values[key] = value
		menu_material.set_shader_parameter(key,value)

func _ready() -> void:
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	menu_material = ShaderMaterial.new()
	menu_material.shader = BACKDROP_SHADER

var stage: Control
var title_top := 0.0

func sync(board: Control, area: Vector2, scene: Control, next: int, overlay: Color, top: float, wall: Control = null, card_glow := false) -> void:
	if board.scale.x <= 0:
		return
	stage = scene
	title_top = top
	var screen := Rect2(-board.position / board.scale, area / board.scale)
	var target_material: Material = menu_material if next == MENU else (null if next==CINEMA or next >= ARCADE_BASE else stage.material)
	if next == MENU and menu_material:
		var has_tv: bool = wall != null and wall.visible and wall.shelf_y > 0.0
		var has_glow: bool = wall != null and (has_tv or card_glow) and wall.tone.a > 0.0
		set_menu_parameter(&"board_size", board.size)
		set_menu_parameter(&"glow_color", Vector3(wall.tone.r, wall.tone.g, wall.tone.b) if has_glow else Vector3(0.95, 0.78, 0.48))
		set_menu_parameter(&"glow_center", wall.center if has_tv else board.size * 0.5)
		set_menu_parameter(&"glow_strength", 1.0 if has_glow else 0.0)
		set_menu_parameter(&"beat", wall.beat if has_tv else 0.0)
		set_menu_parameter(&"shelf_y", wall.shelf_y if has_tv else -1.0)
		set_menu_parameter(&"drift", wall.drift if wall != null else 0.0)
	# 여백이 있는 김밥 무대에서만 벨트의 시간과 타격 확대·흔들림을 따라간다.
	var belt_changed := false
	if Catalog.factory_layout(next) and (screen.position.x < -0.001 or screen.end.x > board.size.x+0.001):
		var ms: int = 0 if stage.reduced else stage.t
		var stage_transform: Transform2D = stage.get_transform()
		belt_changed = ms!=belt_ms or stage_transform!=belt_transform
		belt_ms = ms
		belt_transform = stage_transform
	if not belt_changed and screen==bounds and size==board.size and scale==board.scale and next==channel and material==target_material and overlay==shade:
		return
	position = board.position
	scale = board.scale
	size = board.size
	bounds = screen
	channel = next
	# 메뉴는 스튜디오 배경 셰이더를, 무대는 무대와 같은 조명을 써서 넓은 화면에서도 경계가 이어진다.
	material = target_material
	shade = overlay
	queue_redraw()

func _draw() -> void:
	# 메뉴의 "밤 방송국" 스튜디오 벽지와 선반을 전체 화면에 이음새 없이 그린다.
	if channel==MENU:
		draw_rect(bounds,Color.WHITE)
		return
	# 오락실 플레이 중에는 무대 배색과 이어지는 단색/띠 배경으로 넓은 화면 양옆을 채운다.
	if channel==CINEMA:
		draw_rect(bounds,Palette.NEWS_NIGHT.blend(shade))
		return
	if channel>=ARCADE_BASE:
		draw_arcade(channel-ARCADE_BASE)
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
			var mirror := Transform2D(0,Vector2(1.0 if x==0 else -stretch,1 if y==0 else -1),0,origin)
			draw_room(x,y,mirror)
		if x!=0 and margin>FADE_WIDTH:
			fade_side(x,margin)

func draw_arcade(act: int) -> void:
	match act:
		6:   # 아슬아슬! 인형뽑기
			draw_rect(bounds,Palette.NIGHT)
		5:   # 날아라! 김밥펭귄 (상·하단 아이보리 + 중앙 하늘)
			var head := 92.0
			var foot := size.y-170.0
			draw_rect(Rect2(bounds.position.x,bounds.position.y,bounds.size.x,head-bounds.position.y),Palette.PAPER)
			draw_rect(Rect2(bounds.position.x,head,bounds.size.x,foot-head),Color("8adbf2"))
			draw_rect(Rect2(bounds.position.x,foot,bounds.size.x,bounds.end.y-foot),Palette.PAPER)
			draw_line(Vector2(bounds.position.x,head),Vector2(bounds.end.x,head),Palette.INK,2)
			draw_line(Vector2(bounds.position.x,foot),Vector2(bounds.end.x,foot),Palette.INK,2)
		2:   # 도전! 한입 타워 (분홍 벽 + 크림 테이블)
			var seam := size.y*0.33
			draw_rect(Rect2(bounds.position.x,bounds.position.y,bounds.size.x,seam-bounds.position.y),Color("f3988e"))
			draw_rect(Rect2(bounds.position.x,seam,bounds.size.x,bounds.end.y-seam),Color("f9dec2"))
		0, 3:   # 말랑 개봉쇼 / 말랑이 조물조물
			var seam := size.y*0.34
			draw_rect(Rect2(bounds.position.x,bounds.position.y,bounds.size.x,seam-bounds.position.y),Color("32375c"))
			draw_rect(Rect2(bounds.position.x,seam,bounds.size.x,bounds.end.y-seam),Color("948dc7"))
			if act==3:
				var tray := size.y-preload("res://game/arcade/toy_picker.gd").BAR+20
				draw_rect(Rect2(bounds.position.x,tray,bounds.size.x,bounds.end.y-tray),Palette.NIGHT)
		_:   # 키캡 콘서트 / 긴급탈출 심야 방송국
			draw_rect(bounds,Color("20243d"))
	if shade.a>0:
		draw_rect(bounds,shade)

func fade_side(side: int, width: float) -> void:
	var night: Color = Palette.NIGHT
	var clear := Color(night,0)
	var end := FADE_WIDTH
	draw_set_transform(Vector2(size.x if side>0 else 0.0,bounds.position.y),0,Vector2(side,1))
	draw_polygon(PackedVector2Array([Vector2.ZERO,Vector2(end,0),Vector2(end,bounds.size.y),Vector2(0,bounds.size.y)]),
		PackedColorArray([clear,night,night,clear]))
	draw_rect(Rect2(end,0,width-end,bounds.size.y),night)

func draw_room(side: int, row: int, mirror: Transform2D) -> void:
	if Catalog.factory_layout(channel) and row==0:
		# 타격 확대 중에도 벨트 아래 턱의 높이가 무대와 맞아야 한다.
		mirror.origin.y = belt_transform.origin.y
		mirror.y.y = belt_transform.y.y
	draw_set_transform_matrix(mirror)
	var line := size.y*0.32
	match channel:
		TITLE:
			# 위는 원화 첫 줄의 벽, 옆은 조명 줄, 아래는 조리대만 잇는다.
			var counter := size.y*0.70
			var studio: Texture2D = preload("res://game/title_stage.gd").STUDIO
			if row<0:
				draw_texture_rect_region(studio,Rect2(Vector2.ZERO,size),Rect2(0,0,841,64))
				return
			if row==0:
				var top: float = title_top
				draw_texture_rect_region(studio,Rect2(0,top,420,430),Rect2(0,0,841,860))
				draw_texture_rect_region(studio,Rect2(0,top+430,420,counter-top-430),Rect2(0,860,841,501))
			draw_texture_rect_region(studio,Rect2(0,counter,420,size.y-counter),Rect2(0,1361,841,509))
		Track.PUDDING:
			var room: Texture2D = stage.ROOM
			var top := line-237
			if top>0:
				draw_texture_rect_region(room,Rect2(0,0,420,top+1),Rect2(0,0,941,100),Cast.WALL)
			draw_texture_rect_region(room,Rect2(0,top,420,237),Rect2(0,0,941,529.5),Cast.WALL)
			draw_texture_rect_region(room,Rect2(0,line,420,45),Rect2(0,529.5,941,100.5),Cast.LEDGE)
			draw_texture_rect_region(room,Rect2(0,line+42,420,size.y-line-42),Rect2(0,628,941,1044),Cast.FLOOR)
		Track.BLEEP:
			line = stage.studio_cast.layout(size,stage.play,true).line
			draw_rect(Rect2(0,0,size.x,line),Cast.WALL)
			draw_rect(Rect2(0,line,size.x,14),Color("c9a982"))
			stage.StudioCast.draw_desk(self,size,line)
			draw_line(Vector2(0,line),Vector2(size.x,line),stage.StudioCast.INK,3)
		_:
			var cast = stage.cast
			Cast.room_art(self,cast.scenery,line,cast.marks)
			if Catalog.factory_layout(channel) and row==0:
				# 벽의 좌우 반전과 늘리기를 벨트에 적용하면 경계에서 거꾸로 흐른다.
				var frame := belt_transform*Cast.backdrop_frame(line)
				draw_set_transform_matrix(frame)
				# 흔들릴 때도 여백 그림이 420 안쪽으로 들어오지 않게 원화도 함께 자른다.
				var edge := ((size.x if side>0 else 0.0)-frame.origin.x)/frame.x.x
				cast.draw_belt(self,belt_ms/1000.0,edge if side>0 else -INF,edge if side<0 else INF)
				draw_set_transform_matrix(mirror)
			Cast.room_front(self,cast.scenery,line,cast.marks)
	if shade.a>0:
		draw_rect(Rect2(Vector2.ZERO,size),shade)
