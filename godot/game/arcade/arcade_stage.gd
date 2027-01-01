extends Control

# 오락실 무대의 공통 부분. 판정은 judge가 정하고 무대는 읽기만 한다. 가운데는 늘 size.x/2다.
const Palette = preload("res://game/palette.gd")
const CountIn = preload("res://game/ui/count_in.gd")
const Judge = preload("res://game/arcade/judge.gd")
const Toys = preload("res://game/arcade/toys.gd")
const Cutin = preload("res://game/cutin.gd")
const INK := Palette.INK
const PAPER := Palette.PAPER
const GOLD := Palette.GOLD
const RED := Palette.RED
const LIGHT := Palette.LIGHT
const FONT := Palette.FONT
var judge: Judge
var t := 0
var swing_times := {}   # 건반 화음은 칸별로 따로 돌아온다.
var swing_lane := -1
var demo_age := -1    # 시범 타격 후 지난 ms. 판정과 입력 상태는 그대로 둔다.
var reduced := false
var live := false      # 직접 치는 화면이면 참. TV 미리보기와 결과에서는 거짓이다.
var still := false     # 결과의 TV에 놓는 그림
var daylight := Color.TRANSPARENT
var before := {}       # 결과 그림에 쓰는 이번 판의 정보

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func setup(play: Judge) -> void:
	judge = play
	t = 0

func refresh(ms: int) -> void:
	t = ms
	demo_age = -1
	if live and not reduced and judge and not judge.notes.is_empty():
		var left: int = judge.notes[0].at-ms
		if left>0 and left<=roundi(3*judge.beat):
			demo_age = roundi(CountIn.beats_left(left,judge.beat)*judge.beat)-left
	queue_redraw()

func react(_events: Array[Dictionary], _ms: int) -> void:
	pass

func rewound() -> void:
	swing_times.clear()

func stroke(ms: int, lane: int, hit: bool) -> void:
	if judge.watch or judge.lives == 0 or ms >= judge.ending:
		return
	swing_lane = lane
	if hit:
		swing_times.erase(lane)
	else:
		swing_times[lane] = ms

func swing(lane := swing_lane) -> float:
	if not live or not swing_times.has(lane) or t >= judge.ending:
		return 0.0
	var age: int = t - swing_times[lane]
	if age < 0 or age >= 160:
		return 0.0
	if reduced:
		return 0.6 if age < 100 else 0.0
	return (0.6 + 0.4 * smoothstep(0, 38, age)) * (1.0 - smoothstep(50, 160, age))

# 음이 없는 박에도 누를 자리가 살짝 뛰어 박을 세어 준다. 박에서 1, 다음 박 앞에서 0이다.
func on_beat() -> float:
	if reduced or not live or not judge:
		return 0.0
	var left := 1.0-fposmod((t-judge.start)/judge.beat,1.0)
	return left*left

func mid() -> float:
	return size.x/2

func line() -> float:
	return roundf(size.y*0.345)

# 벽은 비율을 지키고 바닥만 화면 높이에 맞춰 늘린다. seam은 원화에서 벽이 끝나는 높이다.
# clean 아래의 벽에는 소품이 없다. TV처럼 낮은 화면에서 소품이 중간에 잘리면 빈 벽만 쓴다.
func room(art: Texture2D, seam: float, clean := INF) -> void:
	var k := size.x/art.get_width()
	var top := line()-seam*k
	if top<0 and -top/k<clean and clean<seam:
		draw_texture_rect_region(art,Rect2(0,0,size.x,line()),Rect2(0,clean,art.get_width(),seam-clean))
		draw_texture_rect_region(art,Rect2(0,line(),size.x,size.y-line()),Rect2(0,seam,art.get_width(),art.get_height()-seam))
		return
	if top>0:
		draw_texture_rect_region(art,Rect2(0,0,size.x,top+1),Rect2(0,0,art.get_width(),6))
	draw_texture_rect_region(art,Rect2(0,top,size.x,seam*k),Rect2(0,0,art.get_width(),seam))
	draw_texture_rect_region(art,Rect2(0,line(),size.x,size.y-line()),Rect2(0,seam,art.get_width(),art.get_height()-seam))

# 어느 배경에서도 보이게 짙은 테두리를 두른 고리.
func ring(at: Vector2, radius: float, color: Color, width := 5.0) -> void:
	draw_circle(at,radius,Color(INK,color.a),false,width+4,true)
	draw_circle(at,radius,color,false,width,true)

func text(value: String, at: Vector2, px: int, color: Color, outline := Color.TRANSPARENT) -> void:
	value = tr(value)
	var wide := FONT.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var from := at+Vector2(-wide/2,px*0.36)
	if outline.a>0:
		draw_string_outline(FONT,from,value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,roundi(px*0.3),outline)
	draw_string(FONT,from,value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

static func luck(value: float) -> float:
	return fposmod(sin(value*12.9898)*43758.5453,1.0)

static func ease_out(u: float) -> float:
	return 1-pow(1-clampf(u,0,1),3)

# 말랑하게 튀는 정도. 0에서 시작해 두어 번 출렁이고 멎는다.
static func wobble(age: float, high: float) -> float:
	return 0.0 if age<0 else high*exp(-age*0.006)*cos(age*0.021)
