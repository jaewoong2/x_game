extends RefCounted

# 박자 맞추기 화면이다. 소리만 듣고 눌러 어긋난 정도를 재고, 푸딩으로 확인한 뒤 저장한다.
const Tempo = preload("res://game/tempo.gd")
const AirButton = preload("res://game/air_button.gd")
const Round = preload("res://game/round.gd")
var game: BroadcastGame # 화면을 만드는 main.gd
var step := "guide"   # guide 안내, tap 재기, check 확인
var tempo := Tempo.new()
var value := 0
var note := ""
var said := ""
var said_at := 0
var locked_until := 0 # 다 잰 뒤에도 이어서 누른 탭이 다음 화면의 단추를 누르지 않게 한다.
var demo: Round
const LIT := Color(1.04,0.91,0.64)   # 보통 단추색에 곱하면 켜진 노란색이 된다.

func _init(owner: BroadcastGame) -> void:
	game = owner
	# 확인 화면의 푸딩은 본편과 같은 그림이 1초마다 소리에 맞춰 움직인다.
	demo = Round.new({"patterns":"0"},true)
	demo.notes.clear()
	demo.note_times.clear()
	var spec := Round.Note.new()
	spec.demo = true
	for i in 600:
		var at := Tempo.FIRST+i*Tempo.GAP
		demo.note_times.append(at)
		spec.at = at
		demo.notes.append(spec.snapshot(true,demo.bpm))

func open() -> void:
	guide()

func show(next: String) -> void:
	step = next
	game.refresh_ui()

func guide(message := "") -> void:
	game.sound.stop()
	value = game.shift
	note = message
	show("guide")

func measure() -> void:
	tempo = Tempo.new()
	show("tap")
	# 이미 저장한 값을 빼고 잰다. 그래야 다시 재도 같은 값이 나온다.
	listen(0)

func listen(amount: int) -> void:
	if game.muted:
		game.mute()
	game.run_clock(0,amount)
	game.sound.metronome()

func check(amount: int) -> void:
	value = amount
	said = ""
	said_at = -1000
	game.stage.setup(0,demo,false)
	show("check")
	listen(value)

func nudge(amount: int) -> void:
	var next := clampi(amount,Tempo.LOW,Tempo.HIGH)
	game.clock.adjust(next-value)
	value = next
	game.hud.value.text = label(value)

func save() -> void:
	game.sound.stop()
	game.set_shift(value)
	game.tuned()

func close() -> void:
	if step=="guide":
		game.tuned()
	else:
		guide()

static func label(amount: int) -> String:
	return "%s%d ms"%["+" if amount>0 else "",amount]

func tap(ms: int) -> void:
	if step=="tap":
		tempo.add(ms)
		game.hud.count.text = progress()
		game.hud.pad.modulate = LIT
		said_at = ms
		if tempo.ready():
			judge()
	elif step=="check" and ms>=Tempo.FIRST-Tempo.GAP/2:
		var error := posmod(ms-Tempo.FIRST+Tempo.GAP/2,Tempo.GAP)-Tempo.GAP/2
		if absi(error)<=Round.EXACT:
			said = tr("JUDGE_EXACT")
		elif absi(error)<=Round.WINDOW:
			said = tr("TUNER_BIT_FAST") if error<0 else tr("TUNER_BIT_SLOW")
		else:
			said = tr("TUNER_TOO_FAST") if error<0 else tr("TUNER_TOO_SLOW")
		said_at = ms

func judge() -> void:
	locked_until = Time.get_ticks_msec()+1500
	if not tempo.ready():
		guide(tr("TUNER_TAP"))
	elif not tempo.steady():
		guide(tr("TUNER_SHAKY"))
	elif not tempo.fits():
		guide(tr("TUNER_OFF"))
	else:
		check(tempo.offset())

func lock(buttons: Array) -> void:
	game.hud.locks = buttons
	for button in buttons:
		button.disabled = Time.get_ticks_msec()<locked_until

func update(ms: int) -> void:
	if game.hud.has("locks") and game.hud.locks[0].disabled:
		lock(game.hud.locks)
	if step=="tap":
		if ms-said_at>120:
			game.hud.pad.modulate = Color.WHITE
		if tempo.over(ms):
			judge()
	elif step=="check":
		game.stage.refresh(ms,demo.result(ms))
		game.hud.said.text = said if ms-said_at<900 else tr("TUNER_TRY")

func progress() -> String:
	return "%d / %d"%[tempo.count(),Tempo.NEED] if tempo.last>=Tempo.WARM-1 else tr("TUNER_WARM")

func draw_ui() -> void:
	if step=="check":
		check_ui()
		return
	# 제목과 닫기는 설정 카드와 같은 자리다.
	var card = game.panel(Rect2(18,0,384,10),game.PAPER,26,0)
	var heading = game.words(tr("TUNER_TITLE"),game.PAD,48,27,game.INK,42,200)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var wide := 92 if step=="tap" else 72
	game.button(tr("UI_QUIT") if step=="tap" else tr("UI_CLOSE"),Rect2(378-wide,game.PAD,wide,48),close,game.SOFT,18)
	if step=="tap":
		hud_pad()
		game.settle(card,96+300)
		return
	game.words(tr("TUNER_GUIDE"),92,78,18)
	game.words(note if note else tr("TUNER_NOW").format({"shift":label(game.shift)}),182,26,17,game.RED if note else game.NIGHT)
	game.hud.start = game.kit.button_icon(game.button(tr("UI_START_UNMUTE") if game.muted else tr("UI_START"),Rect2(42,220,336,58),measure,game.RED,23),AirButton.Icon.PLAY)
	game.hud.manual = game.button(tr("TUNER_MANUAL_UNMUTE") if game.muted else tr("TUNER_MANUAL"),Rect2(42,290,336,52),check.bind(game.shift),game.SOFT,18)
	lock([game.hud.start,game.hud.manual])
	game.settle(card,342)

func hud_pad() -> void:
	game.hud.pad = game.panel(Rect2(42,96,336,300),game.SOFT,24,0)
	game.words(tr("TUNER_LISTEN"),176,50,34)
	game.hud.count = game.words(progress(),240,34,22,game.NIGHT)

func check_ui() -> void:
	var y: float = game.board.size.y-300
	game.stage.position.y = 0
	game.stage.size.y = y
	game.panel(Rect2(-2,y,424,304),game.PAPER,0)
	game.button(tr("UI_QUIT"),Rect2(314,8,92,48),close,game.SOFT,17)
	game.hud.said = game.words(tr("TUNER_TRY"),y+12,30,20,game.NIGHT)
	var less = game.button("−10",Rect2(42,y+52,80,56),func(): nudge(value-10),game.SOFT,21)
	game.hud.value = game.words(label(value),y+52,56,33)
	var more = game.button("+10",Rect2(298,y+52,80,56),func(): nudge(value+10),game.SOFT,21)
	game.words(tr("TUNER_HINT"),y+116,24,15)
	var zero = game.button(tr("TUNER_ZERO"),Rect2(42,y+152,162,52),func(): nudge(0),game.SOFT,18)
	var again = game.kit.button_icon(game.button(tr("TUNER_AGAIN"),Rect2(216,y+152,162,52),measure,game.SOFT,18),AirButton.Icon.RETRY)
	game.hud.save = game.button(tr("TUNER_SAVE"),Rect2(42,y+216,336,58),save,game.RED,23)
	lock([less,more,zero,again,game.hud.save])
