extends Control

const Palette = preload("res://game/palette.gd")
const I18n = preload("res://game/i18n.gd")
const ART := "res://art/tv/logo_latin.png"   # 한국어에서는 translation_remaps가 telebeat.png로 바꿔 준다.
const PIECES := 4
const BEAT := 500
# 2172×724 원화에서 테두리가 맞닿는 곳의 기울기를 따라 위·아래 x 좌표를 짝지었다. 두 원화의 자리가 같다.
const SOURCE := Vector2(2172,724)
const CUTS := [Vector2(0,0),Vector2(594,545),Vector2(1140,1080),Vector2(1698,1608),Vector2(2172,2172)]

var ms := -1 # 동작 줄이기에서는 네 글자를 모두 정지한다.
var art: Texture2D = load(ART)
var half := -1 # 타이틀은 전체, 헤더는 0(테레) 또는 1(비트).

func _init(header_half := -1) -> void:
	half = header_half
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	accessibility_name = tr("APP_NAME") if half<0 else I18n.chunks("APP_NAME_HALVES",2)[half]

func refresh(song_ms: int) -> void:
	ms = song_ms
	queue_redraw()

# 반주 한 마디에 왼쪽부터 한 글자씩 튄다.
func hit(index: int) -> float:
	if ms<0:
		return 0.0
	var elapsed := posmod(ms-index*BEAT,PIECES*BEAT)
	return pow(maxf(0,1-elapsed/float(BEAT)),3)

func _draw() -> void:
	if half>=0:
		# 두 조각의 기준을 같은 원화에 맞춰 번갈아 뛰어도 간격이 벌어지지 않는다.
		draw_set_transform(Vector2(-half*size.x,0),0,Vector2(2*size.x,size.y)/SOURCE)
		piece(2*half,2*half+2)
		return
	var width := size.x-30
	for i in PIECES:
		var pulse := hit(i)
		var stretch := Vector2(width,101+5*pulse)/SOURCE
		draw_set_transform(Vector2(15,15-11*pulse),0,stretch)
		piece(i,i+1)
	draw_set_transform(Vector2.ZERO)
	draw_string(Palette.FONT,Vector2(0,147),tr("TITLE_BRAND"),HORIZONTAL_ALIGNMENT_CENTER,size.x,23,Palette.NIGHT)

func piece(first: int, end: int) -> void:
	var a: Vector2 = CUTS[first]
	var b: Vector2 = CUTS[end]
	var points := PackedVector2Array([Vector2(a.x,0),Vector2(b.x,0),Vector2(b.y,SOURCE.y),Vector2(a.y,SOURCE.y)])
	var uv := PackedVector2Array()
	for point in points:
		uv.append(point/SOURCE)
	draw_polygon(points,PackedColorArray([Color.WHITE]),uv,art)
