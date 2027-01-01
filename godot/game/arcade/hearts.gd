extends Control

const I18n = preload("res://game/i18n.gd")
# 목숨. 틀리면 하나가 비면서 떨리고, 피버에 들어가면 하나가 부풀며 돌아온다. 방송과 오락실이 함께 쓴다.
const ART = preload("res://art/arcade/heart.png")
const Palette = preload("res://game/palette.gd")
const COUNT := 5
const SIDE := 28.0
const STEP := 24.0
const LAST := 420.0
const DOWN_MS := 1300    # 목숨이 다 된 뒤 결과로 넘어갈 때까지
var lives := COUNT
var since := 9999.0      # 마지막으로 바뀐 뒤 지난 시간(ms)
var better := false
var reduced := false

func _init() -> void:
	size = Vector2(STEP*(COUNT-1)+SIDE,SIDE)
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	accessibility_name = tr_n("A11Y_LIVES","A11Y_LIVES",int(lives)).format({"n":int(lives)})

func refresh(left: int, hurt_at: int, healed_at: int, ms: int) -> void:
	better = healed_at>hurt_at
	var now := float(ms-maxi(healed_at,hurt_at))
	if lives==left and now>LAST and since>LAST:
		return
	if lives!=left:
		lives = left
		accessibility_name = tr_n("A11Y_LIVES","A11Y_LIVES",int(lives)).format({"n":int(lives)})
	since = now
	queue_redraw()

func _draw() -> void:
	for i in COUNT:
		var box := Rect2(i*STEP,0,SIDE,SIDE)
		# 막 바뀐 하트 하나만 움직인다.
		if not reduced and since>=0 and since<LAST and i==(lives-1 if better else lives):
			var u := since/LAST
			if better:
				box = box.grow(9*sin(PI*u))
			else:
				box.position.x += 5*sin(u*30)*(1-u)
				box = box.grow(7*(1-u))
		stamp(self,box,i<lives)

static func stamp(on: CanvasItem, box: Rect2, full: bool) -> void:
	on.draw_texture_rect_region(ART,box,Rect2(0 if full else 256,0,256,256))

# 목숨이 다 된 순간의 화면을 어둡게 덮고 크게 알린다.
static func curtain(game: BroadcastGame) -> void:
	var shade = game.kit.put(ColorRect.new(),Rect2(Vector2.ZERO,game.board.size).grow(1200))
	shade.color = Color("191b2e88")
	game.ui.move_child(shade,0)
	game.hud.down = game.kit.words(I18n.t("HEARTS_DOWN"),game.board.size.y*0.4,70,50,Palette.RED)
	game.hud.down.add_theme_color_override("font_outline_color",Palette.LIGHT)
	game.hud.down.add_theme_constant_override("outline_size",14)
