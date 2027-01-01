extends RefCounted

const EditionArt = preload("res://game/ui/edition_art.gd")
const Palette = preload("res://game/palette.gd")
const Track = preload("res://game/show_catalog.gd").Track
const Round = preload("res://game/round.gd")
const AirButton = preload("res://game/air_button.gd")
const INK := Palette.INK
const PAPER := Palette.PAPER
const GOLD := Palette.GOLD   # 켜진 상태와 배지
const RED := Palette.RED    # 가장 중요한 단추 하나
const NIGHT := Palette.NIGHT  # 벽, 그리고 카드 위의 제목 글자
const SOFT := Palette.SOFT   # 카드 위의 보통 단추
const PAD := 24.0   # 카드 안쪽 여백
const GAP := 12.0   # 버튼 사이 간격
const Session = preload("res://game/session.gd")
const Mode = Session.Mode

var game: BroadcastGame

func _init(owner: BroadcastGame) -> void:
	game = owner

func practice(group: int) -> void:
	if game.encore_mode or not game.records.unlocked(game.session.record_id(game.channel)) or group<0 or group>=game.show_data().patterns.split(" ").size():
		return
	if not game.clock.available():
		return
	if game.screen==Mode.RESULT:
		game.original_play = game.play
	game.clock.launch(false,group)

func exit_practice() -> void:
	game.sound.stop()
	if game.cherry_mode:
		game.cherry_view.open()
		return
	if game.original_play:
		game.play = game.original_play
		game.original_play = null
		game.screen = Mode.RESULT
		game.refresh_ui()
	else:
		game.menu_view.home(game.picked())

func practice_note(index: int) -> Dictionary:
	return game.play.notes[index if game.play.continuous else game.play.total+index]

func review_notes(offsets: Array, y: float) -> void:
	var width := minf(76,336.0/offsets.size())
	for i in offsets.size():
		var note := practice_note(i)
		var x := 210+width*(i-offsets.size()/2.0)
		var room: int = note.get("ch",-1)
		var caption: String = game.play_hud.strokes.say({"tap":"REVIEW_TAP", "down":"REVIEW_HOLD", "up":"REVIEW_RELEASE"}[note.kind],room) if game.play.is_studio or note.get("ch",game.channel)==Track.MOCHI else tr("REVIEW_NTH").format({"n":i+1})
		if game.cherry_mode:
			caption = tr(Round.Cherry.LABEL[note.kind])
		var mark := tr("REVIEW_EXACT")
		var color := Color("cfe0d3")
		if offsets[i]==null:
			mark = tr("REVIEW_MISS")
			if note.kind=="up":
				if note.has("release_miss"):
					# 칸이 좁으면 짧은 말을 쓴다.
					var early: bool = note.release_miss=="early"
					mark = game.play_hud.strokes.say("REVIEW_EARLY" if early else "REVIEW_OVER",room) if width>=70 else tr("REVIEW_EARLY_SHORT") if early else tr("REVIEW_OVER_SHORT")
			color = Color("f4cdbd")
		elif absi(offsets[i])>note.exact_ms:
			mark = tr("REVIEW_FAST") if offsets[i]<0 else tr("REVIEW_SLOW")
			color = GOLD
		game.kit.panel(Rect2(x+2,y,width-4,54),color,12,1)
		game.kit.words(caption,y+3,21,13 if width<50 else 15,INK,x,width)

		game.kit.words(mark,y+22,28,16 if width<50 else 18,INK,x,width)

func review_ui() -> void:
	var r = game.play.result()
	var data = game.play.timing_report()
	var tip := tr("REVIEW_TIP_PERFECT")
	# 다음 탭이 성공해도 앞서 놓친 떼기의 원인을 연습 결과에 남긴다.
	var release_miss := ""
	for note in game.play.notes:
		if note.has("release_miss"):
			release_miss = note.release_miss
	if game.cherry_mode and r.hits<r.total:
		tip = game.cherry_view.tip(practice_note(data.offsets.find(null)).kind)
	elif release_miss=="early":
		tip = tr("REVIEW_TIP_LONGER")
	elif release_miss=="late":
		tip = tr("REVIEW_TIP_RELEASE")
	elif r.hits<r.total:
		var missed := practice_note(data.offsets.find(null))
		tip = tr("REVIEW_TIP_LINE") if missed.kind in ["down","up"] else (game.show_data().cue if game.studio_mode else game.shows[missed.get("ch",game.channel)].cue)
	elif data.extras:
		tip = tr("REVIEW_TIP_BIG")
	elif data.early or data.late:
		tip = game.show_data().cue if game.play.continuous else tr("REVIEW_TIP_COPY")
		if data.early!=data.late:
			tip = tr("REVIEW_TIP_LATER") if data.early>data.late else tr("REVIEW_TIP_SOONER")
	var kit := game.kit
	kit.panel(Rect2(Vector2.ZERO,game.board.size),Color(NIGHT,0.64),0,0)
	var card := kit.panel(Rect2(18,0,384,10),PAPER,26,0)
	var title: String = tr("CHERRY_SPECIAL") if game.cherry_mode else game.show_data().short
	kit.words(tr("REVIEW_TITLE").format({"name":title, "i":int(game.play.practice+1), "n":game.play.patterns.size()}),PAD,28,21)
	game.play_hud.step_button("back","<",30,PAD-10,game.play.practice-1)
	game.play_hud.step_button("skip",">",342,PAD-10,game.play.practice+1)
	var clear: bool = r.hits==r.total and data.extras==0
	var art := EditionArt.new(game,game.picked(),"",clear,r.hits*2<r.total)
	var score := kit.score_panel(kit.panel(Rect2(42,64,336,156),Palette.LIGHT,18,0),art,tr("REVIEW_HITS"),"%d / %d"%[r.hits,r.total])
	var marks := tr("REVIEW_COUNT_EXACT").format({"n":int(r.exact)})
	if r.total>r.hits:
		marks = tr("REVIEW_COUNT_MISS").format({"exact":marks, "n":r.total-r.hits})
	kit.row_text(score,marks,16)
	review_notes(data.offsets,220+GAP)
	game.hud.tip = kit.words(tip,298,30,20,NIGHT)
	var note := tr("REVIEW_NOT_SAVED")
	if data.extras:
		note = tr_n("REVIEW_EXTRAS","REVIEW_EXTRAS",data.extras).format({"n":data.extras, "note":note})
	kit.words(note,330,22,15,Color(INK,0.72))
	var next: int = (game.play.practice+1)%game.play.patterns.size()
	game.hud.retry = kit.button_icon(kit.button(tr("UI_AGAIN"),Rect2(42,368,162,54),practice.bind(game.play.practice),SOFT if clear else RED,20),AirButton.Icon.RETRY)
	game.hud.next = kit.button_icon(kit.button(tr("REVIEW_NEXT") if next else tr("REVIEW_FIRST"),Rect2(216,368,162,54),practice.bind(next),RED if clear and next else GOLD,20),AirButton.Icon.PLAY)
	game.tickets.attach(kit.button(game.menu_view.start_label(),Rect2(42,422+GAP,336,62),Callable(),RED if clear and not next else SOFT,20),game.begin.bind(false),AirButton.Icon.PLAY)
	var leave := kit.button(tr("REVIEW_TO_RESULT") if game.original_play else (tr("CHERRY_SPECIAL") if game.cherry_mode else tr("UI_CHANNELS")),Rect2(42,496+GAP,336,48),exit_practice)
	leave.add_theme_stylebox_override("normal",kit.empty)
	if not game.original_play:
		kit.button_icon(leave,AirButton.Icon.TV)
	kit.settle(card,556)
