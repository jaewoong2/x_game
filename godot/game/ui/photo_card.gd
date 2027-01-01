extends Control

const P = preload("res://game/palette.gd")
const A = preload("res://game/achievements.gd")
const Cutin = preload("res://game/cutin.gd")
const GOALS := {1:"PHOTO_MINI_1",4:"PHOTO_MINI_4",7:"PHOTO_MINI_7",8:"PHOTO_MINI_8",9:"PHOTO_MINI_9",10:"PHOTO_MINI_10",
	13:"PHOTO_MINI_13",19:"PHOTO_MINI_19",20:"PHOTO_MINI_20",26:"PHOTO_MINI_26",28:"PHOTO_MINI_28",
	30:"PHOTO_MINI_30",31:"PHOTO_MINI_31",32:"PHOTO_MINI_32",33:"PHOTO_MINI_33",34:"PHOTO_MINI_34",35:"PHOTO_MINI_35",36:"PHOTO_MINI_36",37:"PHOTO_MINI_37",38:"PHOTO_MINI_38"}
const LARGE := Vector2(344,410)
var id: int
var art: Texture2D
var large := false
var unread := false
var current := 0
var stamp := ""

static func texture(index: int) -> Texture2D:
	if index==38:
		return load("res://art/achievements_claw.png")
	if index==A.Book.BONUS:
		return load("res://art/achievements_ex.png")
	index = A.print_number(index)
	var cell := (index-1)%6
	var result := AtlasTexture.new()
	result.atlas = load("res://art/achievements%d.png"%[1+(index-1)/6])
	result.region = Rect2(cell%3*512,cell/3*512,512,512).grow(-3)
	result.filter_clip = true
	return result

func setup(records, index: int, value: int, full := false) -> void:
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	id = index
	current = value
	large = full
	mouse_filter = MOUSE_FILTER_IGNORE
	size = LARGE if large else Vector2(108,136)
	var date := A.Book.date(records,id)
	if date:
		art = texture(id)
		unread = A.Book.unread(records,id)
		stamp = "%04d.%02d.%02d"%[date/10000,date/100%100,date%100]

func label(value: String, rect: Rect2, px: int, color: Color) -> void:
	# 2열 카드와 저장용 PNG에 맞는 크기로 글자를 그린다.
	value = tr(value)
	rect = Rect2(rect.position*scale,rect.size*scale)
	px = Cutin.fit(value,rect.size.x,roundi(px*scale.x))
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE/scale)
	draw_string(P.FONT,Vector2(rect.position.x,rect.get_center().y+px*0.34),value,HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,px,color)
	draw_set_transform(Vector2.ZERO,0)

func _draw() -> void:
	var info: Dictionary = A.photos[id]
	var secret: bool = not art and not info.hint.is_empty()
	var frame := Rect2(Vector2.ZERO,size)
	draw_rect(frame,P.LIGHT)
	if art and (info.group==2 or id==A.Book.BONUS):
		draw_rect(frame.grow(-2),P.GOLD,false,4)
	var box := Rect2(12,12,320,320) if large else Rect2(6,6,96,96)
	if art:
		draw_texture_rect(art,box,false)
	else:
		film(box,secret)
	if large:
		var title := tr(info.hint if secret else info.title)
		label(A.number(id)+"   "+title,Rect2(10,337,324,34),23,P.INK)
		label(tr("APP_NAME")+"   ·   "+stamp if art else tr("PHOTO_UNDEVELOPED").format({"group":tr(A.FILTERS[info.group])}),Rect2(10,370,324,28),16,P.DUSK)
		return
	draw_rect(Rect2(6,6,32,20),P.NIGHT)
	label(A.number(id),Rect2(6,6,32,20),14,P.LIGHT)
	if unread:
		draw_rect(Rect2(65,6,37,20),P.BEAT_GOLD)
		label("NEW",Rect2(65,6,37,20),14,P.INK)
	label(info.hint if secret else info.short,Rect2(4,104,100,28),16,P.INK)

func film(box: Rect2, secret: bool) -> void:
	draw_rect(box,P.NIGHT if secret else P.DUSK)
	draw_set_transform(box.position,0,Vector2.ONE*box.size.x/96)
	for x in [8,83]:
		for j in 7:
			draw_rect(Rect2(x,9+12*j,5,7),Color(P.MIST,0.3))
	var center := Vector2(48,44)
	if secret:
		draw_rect(Rect2(27,31,42,28),P.GOLD)
		draw_polyline(PackedVector2Array([Vector2(27,31),Vector2(48,47),Vector2(69,31)]),P.NIGHT,2,true)
		draw_circle(Vector2(48,47),4,P.LIGHT)
	else:
		draw_circle(center,15,P.MIST,false,2,true)
		draw_circle(center,9,P.MIST,false,2,true)
		draw_circle(center-Vector2(3,3),3,P.LIGHT)
		for i in [-1,1]:
			for j in [-1,1]:
				var tip := center+Vector2(24*i,19*j)
				draw_polyline(PackedVector2Array([tip-Vector2(0,8*j),tip,tip-Vector2(8*i,0)]),P.GOLD,2)
	draw_set_transform(Vector2.ZERO,0)
	var target: int = A.photos[id].target
	if not large and GOALS.has(id):
		label(GOALS[id],Rect2(18,71,72,24),14,P.LIGHT)
	if not large and target>1:
		label("%d / %d"%[current,target],Rect2(20,72,68,19),15,P.LIGHT)
		draw_rect(Rect2(24,92,60,4),Color(P.MIST,0.35))
		draw_rect(Rect2(24,92,60.0*current/target,4),P.GOLD)
