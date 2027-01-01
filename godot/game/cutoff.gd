extends Control

# 앙코르에서 목숨을 모두 잃으면 마지막 화면을 흑백으로 멈추고 '강제 종영!!'을 찍는다.
# 결과는 이미 정해져 아래에 준비돼 있다. 여기서는 잠깐 덮어 보여 주고, 급하게 누르던 탭이 결과 단추를 누르지 않게 막는다.
const Cutin = preload("res://game/cutin.gd")
const HOLD := 0.55
const FADE := 0.2
const GREY := Color("8d8b89")
var reduced := false
var age := 0.0
var board := Rect2()   # 화면 안에서 무대가 놓인 자리와 배율
var zoom := 1.0

func setup(game: BroadcastGame) -> void:
	reduced = game.stage.reduced
	board = Rect2(game.board.position,game.board.size*game.board.scale)
	zoom = game.board.scale.x
	size = game.size
	mouse_filter = MOUSE_FILTER_STOP
	if DisplayServer.get_name()=="headless":
		return
	# 방송은 끝났으므로 화면을 한 번 읽어도 박자에 영향을 주지 않는다.
	var shot: Image = game.get_viewport().get_texture().get_image()
	if shot:
		shot.convert(Image.FORMAT_L8)
		var still := TextureRect.new()
		still.texture = ImageTexture.create_from_image(shot)
		still.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		still.size = size
		still.mouse_filter = MOUSE_FILTER_IGNORE
		still.show_behind_parent = true
		add_child(still)

func _process(delta) -> void:
	age += delta
	modulate.a = 1.0-smoothstep(HOLD,HOLD+FADE,age)
	if age>=HOLD+FADE:
		queue_free()
	else:
		queue_redraw()

func _draw() -> void:
	if get_child_count()==0:
		draw_rect(Rect2(Vector2.ZERO,size),GREY)
	draw_rect(Rect2(Vector2.ZERO,size),Color("2b2f4a66"))
	var mid := board.get_center()
	var slam := 0.0 if reduced else 1.0-smoothstep(0.0,0.09,age)
	Cutin.draw(self,Cutin.Kind.BOLT,mid+Vector2(-118,-196)*zoom,112*zoom,-8)
	Cutin.draw(self,Cutin.Kind.BOLT,mid+Vector2(122,-206)*zoom,96*zoom,8)
	Cutin.pile(self,mid+Vector2(0,-52)*zoom,186*zoom*(1.0+0.3*slam),3)
	Cutin.ribbon(self,tr("SHOW_CUTOFF_BANNER"),mid+Vector2(0,104)*zoom,350*zoom*(1.0+0.15*slam),roundi(46*zoom),0 if reduced else -3)
