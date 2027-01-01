extends RefCounted

const Palette = preload("res://game/palette.gd")
const Round = preload("res://game/round.gd")
const INK := Palette.INK
const PAPER := Palette.PAPER
const GOLD := Palette.GOLD   # 켜진 상태와 배지
const RED := Palette.RED    # 가장 중요한 단추 하나
const NIGHT := Palette.NIGHT  # 벽, 그리고 카드 위의 제목 글자
const SOFT := Palette.SOFT   # 카드 위의 보통 단추
const LIGHT := Palette.LIGHT
const PAD := 24.0   # 카드 안쪽 여백
const Session = preload("res://game/session.gd")
const Mode = Session.Mode

var game: BroadcastGame

func _init(owner: BroadcastGame) -> void:
	game = owner

func show_timing(index: int) -> void:
	game.report_index = index
	game.screen = Mode.TIMING
	game.refresh_ui()

func timing_label(value) -> String:
	if value == null:
		return tr("TIMING_NONE")
	if value == 0:
		return "0 ms"
	var amount := str(absi(int(value))) if value == int(value) else str(absf(value))
	return "%s ms %s"%[amount, tr("TIMING_EARLY") if value < 0 else tr("TIMING_LATE")]

func timing_ui() -> void:
	var r = game.scores[game.report_index]
	var data = r.timing
	var index: int = data.channel
	var card = game.kit.panel(Rect2(14,0,392,10),PAPER,26,3)
	game.kit.words(tr("TIMING_TITLE"),PAD+4,40,29,INK,32,160)
	game.kit.button(tr("UI_TO_RESULT"),Rect2(300,PAD,82,48),game.go_back)
	if game.scores.size()==1:
		game.kit.words(game.show_data(index).title,86,34,22,NIGHT)
	else:
		for i in game.scores.size():
			var name_text: String = game.show_data(game.scores[i].timing.channel).short
			game.kit.button(name_text,Rect2(38+70*i,82,64,44),show_timing.bind(i),GOLD if i==game.report_index else SOFT,15)
	game.kit.words(tr("TIMING_MEDIAN"),138,22,16,NIGHT)
	game.hud.median = game.kit.words(timing_label(data.median),162,42,32)
	if game.show_data(index).patterns.contains("("):
		game.kit.words("%s %s  ·  %s %s"%[game.play_hud.strokes.say("TIMING_PRESS"),timing_label(data.press),game.play_hud.strokes.say("TIMING_RELEASE"),timing_label(data.release)],208,24,15)
	else:
		game.kit.words(tr("TIMING_HITS").format({"n":int(r.hits), "total":int(r.total)}),208,24,17)
	timing_chart(data.offsets,248)
	for i in 3:
		var x := 38+i*118
		game.kit.panel(Rect2(x,428,108,76),[Color("d3dcee"),GOLD,Color("f4cdbd")][i],14,1)
		game.kit.words([tr("TIMING_EARLY"),tr("TIMING_EXACT"),tr("TIMING_LATE")][i],436,24,16,INK,x,108)
		game.kit.words(tr("TIMING_TIMES").format({"n":int([data.early,r.exact,data.late][i])}),461,34,24,INK,x,108)
	game.kit.words(tr("TIMING_MISSES").format({"miss":int(r.total-r.hits), "extra":int(data.extras)}),516,26,18)
	game.kit.words(tr("TIMING_NOTE").format({"exact":int(game.play.exact_ms), "window":int(game.play.window_ms)}),550,70,15,NIGHT)
	game.kit.settle(card,620)

func timing_chart(offsets: Array, top: float) -> void:
	var center := top+64
	var band: float = 60.0*game.play.exact_ms/game.play.window_ms
	game.kit.panel(Rect2(84,top,298,128),LIGHT,10,1)
	game.kit.panel(Rect2(85,center-band,296,2*band),Color("f6dfb0"),0,0)
	game.kit.panel(Rect2(85,center,296,1),Color("af8956"),0,0)
	for i in 3:
		game.kit.words([tr("TIMING_EARLY"),"0 ms",tr("TIMING_LATE")][i],center-64+53*i,22,14,INK,32,46)
	for i in offsets.size():
		var x := 92+282.0*i/maxi(1,offsets.size()-1)
		if offsets[i] == null:
			game.kit.panel(Rect2(x-2,top+134,4,6),RED,1,0)
		else:
			var dy: float = clampf(offsets[i]*60.0/game.play.window_ms,-60,60)   # 떼기는 범위가 더 넓다
			game.kit.panel(Rect2(x-2.5,center+dy-2.5,5,5),NIGHT,3,0)
	game.kit.words(tr("TIMING_FIRST"),top+144,21,14,INK,84,40)
	game.kit.words(tr("TIMING_LEGEND"),top+144,21,14,INK,128,204)
	game.kit.words(tr("TIMING_LAST"),top+144,21,14,INK,338,44)
