extends "res://game/store_link.gd"

# 개발용 가짜 광고와 결제. 디버그 빌드에서 흐름을 눈으로 확인할 때만 쓴다. 돈은 나가지 않는다.
# 파일에 남기지 않아 앱을 다시 켜면 처음부터 볼 수 있다.
const Palette = preload("res://game/palette.gd")
const LENGTH := 5
const SKIP := 3
var game: BroadcastGame
var answer := "owned"   # 구매 단추가 돌려줄 결과. 검사와 캡처에서 바꾼다.
var pack_answer := "granted"
var tag := "₩4,400"
var pack_tag := "₩1,000"
var coin_answer := "granted"
var coin_tags := {1:"₩500",10:"₩2,500",20:"₩3,900"}
var bought := false
var screen: Control

func _init(owner: BroadcastGame) -> void:
	game = owner
	keeps = false

func ready(_kind: String) -> bool:
	return true

func sells() -> bool:
	return true

func price() -> String:
	return tag

func pack_price() -> String:
	return pack_tag

func sells_coins() -> bool:
	return true

func coin_price(amount: int) -> String:
	return coin_tags.get(amount,"")

func buy() -> void:
	await game.get_tree().create_timer(0.8).timeout
	bought = bought or answer=="owned"
	purchase_done.emit(answer)

func buy_pack() -> void:
	await game.get_tree().create_timer(0.8).timeout
	pack_done.emit(pack_answer)

func buy_coins(amount: int) -> void:
	await game.get_tree().create_timer(0.8).timeout
	coins_done.emit(coin_answer,amount)

func restore() -> void:
	await game.get_tree().create_timer(0.8).timeout
	purchase_done.emit("owned" if bought else "none")

func show_ad(kind: String) -> void:
	screen = Control.new()
	screen.size = game.board.size
	screen.mouse_filter = Control.MOUSE_FILTER_STOP
	game.board.add_child(screen)
	var back := ColorRect.new()
	back.color = Color("17181f")
	back.position = Vector2(-3000,-3000)
	back.size = Vector2(6420,7000)
	screen.add_child(back)
	var middle := game.board.size.y/2
	label(tr("TEST_AD"),middle-50,30)
	label(tr("TEST_AD_NOTE"),middle,18)
	var close := Button.new()
	close.flat = true
	close.focus_mode = Control.FOCUS_NONE
	close.add_theme_font_override("font",Palette.FONT)
	close.add_theme_font_size_override("font_size",18)
	close.position = Vector2(270,14)
	close.size = Vector2(136,48)
	screen.add_child(close)
	var rewarded := kind in [REVIVE,TICKET]
	var state := {"left":LENGTH if rewarded else SKIP}
	var show_left := func():
		var done: bool = state.left<=0
		close.disabled = not done and not rewarded
		close.text = tr("TEST_AD_CLOSE") if done else (tr("TEST_AD_QUIT") if rewarded else tr("TEST_AD_WAIT"))%state.left
	show_left.call()
	close.pressed.connect(func(): finish(state.left<=0))
	var timer := Timer.new()
	screen.add_child(timer)
	timer.timeout.connect(func():
		state.left -= 1
		show_left.call())
	timer.start(1.0)

func label(value: String, y: float, px: int) -> void:
	var text := Label.new()
	text.text = value
	text.position = Vector2(0,y)
	text.size = Vector2(420,px*1.5)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.add_theme_font_override("font",Palette.FONT)
	text.add_theme_font_size_override("font_size",px)
	screen.add_child(text)

func finish(rewarded: bool) -> void:
	screen.queue_free()
	screen = null
	ad_closed.emit(rewarded)
