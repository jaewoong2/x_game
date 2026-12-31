extends RefCounted

# 박자 맞추기 화면이다. 소리만 듣고 눌러 어긋난 정도를 재고, 푸딩으로 확인한 뒤 저장한다.
const Tempo = preload("res://game/tempo.gd")
const Round = preload("res://game/round.gd")
var game              # 화면을 만드는 main.gd
var step := "guide"   # guide 안내, tap 재기, check 확인
var tempo = Tempo.new()
var value := 0
var note := ""
var said := ""
var said_at := 0
var locked_until := 0 # 다 잰 뒤에도 이어서 누른 탭이 다음 화면의 단추를 누르지 않게 한다.
var demo

func _init(owner):
	game = owner
	# 확인 화면의 푸딩은 본편과 같은 그림이 1초마다 소리에 맞춰 움직인다.
	demo = Round.new({"patterns":"0"},true)
	demo.notes.clear()
	for i in 600:
		var at := Tempo.FIRST+i*Tempo.GAP
		demo.notes.append({"at":at,"demo":true,"kind":"tap","side":0,"order":0,"hit":at})

func open():
	guide()

func show(next: String):
	step = next
	game.refresh_ui()

func guide(message := ""):
	game.sound.stop()
	value = game.shift
	note = message
	show("guide")

func measure():
	tempo = Tempo.new()
	show("tap")
	# 이미 저장한 값을 빼고 잰다. 그래야 다시 재도 같은 값이 나온다.
	listen(0)

func listen(amount: int):
	if game.muted:
		game.mute()
	game.run_clock(0,amount)
	game.sound.metronome()

func check(amount: int):
	value = amount
	said = ""
	game.stage.setup(0,demo,false)
	show("check")
	listen(value)

func nudge(amount: int):
	var next := clampi(amount,Tempo.LOW,Tempo.HIGH)
	game.start_us += (next-value)*1000
	value = next
	game.hud.value.text = label(value)

func save():
	game.sound.stop()
	game.set_shift(value)
	game.tuned()

func close():
	if step=="guide":
		game.tuned()
	else:
		guide()

static func label(amount: int) -> String:
	return "%s%d ms"%["+" if amount>0 else "",amount]

func tap(ms: int):
	if step=="tap":
		tempo.add(ms)
		game.hud.count.text = progress()
		game.hud.pad.modulate = Color(1,1,1,0.75)
		said_at = ms
		if tempo.ready():
			judge()
	elif step=="check" and ms>=Tempo.FIRST-Tempo.GAP/2:
		var error := posmod(ms-Tempo.FIRST+Tempo.GAP/2,Tempo.GAP)-Tempo.GAP/2
		var side := "빨라요" if error<0 else "늦어요"
		said = "딱 맞아요!" if absi(error)<=Round.EXACT else ("살짝 " if absi(error)<=Round.WINDOW else "많이 ")+side
		said_at = ms

func judge():
	locked_until = Time.get_ticks_msec()+1500
	if not tempo.ready():
		guide("소리가 날 때마다 한 번씩 눌러 주세요.")
	elif not tempo.steady():
		guide("박자가 조금 흔들렸어요. 한 번 더 해 볼까요?")
	elif not tempo.fits():
		guide("소리가 너무 어긋나요. 다시 재거나 직접 조절해 주세요.")
	else:
		check(tempo.offset())

func lock(buttons: Array):
	game.hud.locks = buttons
	for button in buttons:
		button.disabled = Time.get_ticks_msec()<locked_until

func update(ms: int):
	if game.hud.has("locks") and game.hud.locks[0].disabled:
		lock(game.hud.locks)
	if step=="tap":
		if ms-said_at>120:
			game.hud.pad.modulate = Color.WHITE
		if tempo.over(ms):
			judge()
	elif step=="check":
		game.stage.refresh(ms,demo.result(ms))
		game.hud.said.text = said if ms-said_at<900 else "숟가락이 닿을 때 눌러 보세요"

func progress() -> String:
	return "%d / %d"%[tempo.count(),Tempo.NEED] if tempo.last>=Tempo.WARM-1 else "먼저 두 번은 연습"

func draw_ui():
	if step=="check":
		check_ui()
		return
	var size: Vector2 = game.board.size
	game.panel(Rect2(Vector2.ZERO,size),game.NIGHT,0,0)
	var card = game.panel(Rect2(18,0,384,10),game.PAPER,26,3)
	game.words("박자 맞추기",game.PAD+4,40,29,game.INK,42,180)
	game.button("그만두기" if step=="tap" else "닫기",Rect2(286,game.PAD,92,48),close,game.SOFT,17)
	if step=="tap":
		hud_pad()
		game.settle(card,96+300)
		return
	game.words("쓰려는 이어폰이나 스피커로 들으면서\n‘똑’ 소리가 날 때마다 화면을 눌러 주세요.\n처음 두 번은 연습, 다음 여덟 번은 측정이에요.",92,78,18)
	game.words(note if note else "지금 보정  "+label(game.shift),182,26,17,game.RED if note else game.NIGHT)
	game.hud.start = game.button("소리 켜고 시작" if game.muted else "시작하기",Rect2(42,220,336,58),measure,game.RED,23)
	game.hud.manual = game.button("소리 켜고 직접 조절" if game.muted else "직접 조절",Rect2(42,290,336,52),check.bind(game.shift),game.SOFT,18)
	lock([game.hud.start,game.hud.manual])
	game.settle(card,342)

func hud_pad():
	game.hud.pad = game.panel(Rect2(42,96,336,300),game.GOLD,24,2)
	game.words("소리가 나면 톡!",176,50,34)
	game.hud.count = game.words(progress(),240,34,22,game.NIGHT)

func check_ui():
	var y: float = game.board.size.y-300
	game.stage.position.y = 0
	game.stage.size.y = y
	game.panel(Rect2(-2,y,424,304),game.PAPER,0)
	game.button("그만두기",Rect2(314,8,92,48),close,game.SOFT,17)
	game.hud.said = game.words("",y+12,30,21,game.NIGHT)
	var less = game.button("−10",Rect2(42,y+52,80,56),func(): nudge(value-10),game.SOFT,21)
	game.hud.value = game.words(label(value),y+52,56,33)
	var more = game.button("+10",Rect2(298,y+52,80,56),func(): nudge(value+10),game.SOFT,21)
	game.words("그림이 소리보다 먼저면 +, 늦으면 −",y+116,24,16)
	var zero = game.button("0으로",Rect2(42,y+152,162,52),func(): nudge(0),game.SOFT,18)
	var again = game.button("다시 재기",Rect2(216,y+152,162,52),measure,game.SOFT,18)
	game.hud.save = game.button("이대로 저장",Rect2(42,y+216,336,58),save,game.RED,23)
	lock([less,more,zero,again,game.hud.save])
