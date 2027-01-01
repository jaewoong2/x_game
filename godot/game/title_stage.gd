extends Control

const Round = preload("res://game/round.gd")
const Kitchen = preload("res://game/kitchen.gd")
const Logo = preload("res://game/ui/title_logo.gd")
const Palette = preload("res://game/palette.gd")
var play := Round.new({"patterns":"26"},true)
var t := Round.INTRO
var reduced := false

# 메뉴 음악의 두 번째와 네 번째 박에 첫 방송의 숟가락이 닿는다.
static var STUDIO: Texture2D:
	get: return load("res://art/tv/title_studio.png")
var background := STUDIO
var logo: Logo
var prompt: Label
var enter: Button

func mount(sound: Node, action: Callable) -> void:
	logo = Logo.new()
	prompt = Label.new()
	enter = Button.new()
	for node in [logo,prompt,enter]:
		add_child(node)
	prompt.text = tr("TITLE_TAP")
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	prompt.add_theme_font_override("font",Palette.FONT)
	prompt.add_theme_font_size_override("font_size",24)
	prompt.add_theme_color_override("font_color",Palette.LIGHT)
	var key := StyleBoxFlat.new()
	key.bg_color = Palette.RED
	key.border_width_bottom = 5
	key.border_color = Palette.RED.lerp(Palette.INK,0.4)
	key.set_corner_radius_all(26)
	key.shadow_size = 6
	key.shadow_offset = Vector2(0,4)
	key.shadow_color = Color(Palette.NEWS_NIGHT,0.3)
	prompt.add_theme_stylebox_override("normal",key)
	enter.accessibility_name = tr("TITLE_ENTER_A11Y")
	enter.focus_mode = Control.FOCUS_NONE
	var empty := StyleBoxEmpty.new()
	for state in ["normal","hover","pressed","disabled"]:
		enter.add_theme_stylebox_override(state,empty)
	enter.pressed.connect(sound.tap.play)
	enter.pressed.connect(action)
	resized.connect(layout)
	layout()

func layout() -> void:
	logo.position = logo_rect().position
	logo.size = logo_rect().size
	prompt.position = Vector2(72,size.y-114)
	prompt.size = Vector2(size.x-144,62)
	prompt.pivot_offset = prompt.size/2
	enter.size = size

func _init() -> void:
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func pose() -> Dictionary:
	return Kitchen.pose(play,t,reduced)

func chef_frame() -> int:
	return Kitchen.chef_frame(play,t,false)

func refresh(song_ms: int, _result: Dictionary = {}) -> void:
	t = Round.INTRO + (0 if reduced else posmod(song_ms,4*Round.BEAT))
	if prompt:
		var phase := posmod(song_ms-Round.BEAT,Round.BEAT*2)
		prompt.scale = Vector2.ONE*(1.0 if reduced else 1.0+0.042*sin(PI*minf(1.0,phase/260.0)))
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
	draw_texture_rect_region(background,Rect2(0,top,420,430),Rect2(0,0,841,860))
	draw_texture_rect_region(background,Rect2(0,top+430,420,counter-top-430),Rect2(0,860,841,501))
	Kitchen.draw_chef(self,Vector2(100,counter+3),minf(210,size.y*0.27),chef_frame())
	draw_texture_rect_region(background,Rect2(0,counter,420,size.y-counter),Rect2(0,1361,841,509))
	Kitchen.dessert(self,play,t,reduced,false,false,Vector2(250,counter+30),0.736,pose(),true)
