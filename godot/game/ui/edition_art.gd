extends Control

# 결과 카드 오른쪽에 이번 방송의 무대와 출연진을 다시 놓는다.
# 내려받는 편도 방금 플레이한 무대의 텍스처를 그대로 쓴다.
const Palette = preload("res://game/palette.gd")
const Catalog = preload("res://game/show_catalog.gd")
const Track = Catalog.Track
const Cutin = preload("res://game/cutin.gd")
const Kitchen = preload("res://game/kitchen.gd")
const Flop = preload("res://game/ui/flop.gd")
var room: Texture2D
var kitchen := false
var center_x := 0.75
var actor: Texture2D
var frame: Rect2
var standing := false

func _init(game: BroadcastGame, track: int, special: String, won: bool, failed: bool) -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var cast := game.stage.cast
	if track<=Track.GIMBAP:
		room = game.stage.ROOM if track==Track.PUDDING else cast.scenery
		if failed and Flop.SAD.has(track):
			actor = Flop.SAD[track]
			frame = Rect2(Vector2.ZERO,actor.get_size())
			return
	match special:
		"boss":
			if not won:
				actor = Cutin.SHEET
				frame = Cutin.ART[Cutin.Kind.CROW]
		"wake": pose(cast,"penguin",5 if failed else 3)
		"dub": pose(cast,"baseball",5 if failed else 4)
		_:
			match track:
				Track.PUDDING:
					kitchen = true
					actor = Kitchen.CHEF_CUES
					frame = Kitchen.CHEF_FRAMES[Kitchen.Chef.NOD if failed else Kitchen.Chef.PASS][0]
				Track.OFFICE:
					center_x = 0.73 # 타자의 주먹과 조명탑 사이에 틈을 둔다.
					pose(cast,"baseball",4 if won else 0)
				Track.MOCHI:
					pose(cast,"mochi",5 if failed else 4)
				Track.PENGUIN:
					pose(cast,"penguin",5 if failed else 3 if won else 0)
				Track.BLEEP: pose(cast,"baseball",5 if failed else 4)
				Track.CAPTION: pose(cast,"penguin",5 if failed else 3)
				Track.CUTIN:
					actor = Cutin.SHEET
					frame = Cutin.ART[Cutin.Kind.SOUL if failed else Cutin.Kind.SKULL]
	if not actor:
		actor = game.kit.reward_art(Catalog.art(track,false),false)
		frame = Rect2(Vector2.ZERO,actor.get_size())

func pose(cast, sheet: String, index: int) -> void:
	var box: Array = cast.poses[sheet].boxes[index]
	actor = cast.poses[sheet].tex
	frame = Rect2(box[0],box[1],box[2],box[3])
	standing = sheet in ["baseball","mochi","penguin"]

func _draw() -> void:
	var w := size.x
	var h := size.y
	draw_rect(Rect2(Vector2.ZERO,size),Palette.LIGHT)
	if room:
		# 왼쪽 숫자는 밝은 종이 위에 남기고 오른쪽으로 갈수록 배경이 보인다.
		var start := w*0.44
		var end := w*0.71
		# 주방에서는 오른쪽 카메라가 손에 걸리지 않도록 왼쪽 조리대를 쓴다.
		var k := room.get_width()/(h*1.36)
		if kitchen:
			k = minf(k,room.get_width()*0.67/(w-start))
		var src := Rect2(0 if kitchen else room.get_width()-(w-start)*k,0,(w-start)*k,h*k)
		draw_texture_rect_region(room,Rect2(start,0,w-start,h),src)
		var clear := Color(Palette.LIGHT,0)
		draw_polygon(PackedVector2Array([Vector2(start-1,0),Vector2(end,0),Vector2(end,h),Vector2(start-1,h)]),
			PackedColorArray([Palette.LIGHT,clear,clear,Palette.LIGHT]))
	var dim := frame.size * minf(h*0.86/frame.size.y,w*0.43/frame.size.x)
	var foot := Vector2(w*center_x,h*0.93)
	if standing:
		draw_set_transform(foot-Vector2(0,3),0,Vector2(1,0.13))
		draw_circle(Vector2.ZERO,dim.x*0.42,Color(Palette.INK,0.18),true,-1,true)
		draw_set_transform(Vector2.ZERO)
	else:
		foot.y = (h+dim.y)*0.5
	draw_texture_rect_region(actor,Rect2(foot-Vector2(dim.x*0.5,dim.y),dim),frame)
