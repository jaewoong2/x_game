extends RefCounted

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

func review_notes(offsets: Array, y: float) -> void:
	var width := minf(76,336.0/offsets.size())
	var actions: PackedStringArray = game.play.kinds[game.play.practice]
	if game.play.continuous:
		actions = actions + actions
	var bar_ch: int = game.play.answer_channels[game.play.practice] if game.play.is_remix else game.channel
	for i in offsets.size():
		var x := 210+width*(i-offsets.size()/2.0)
		var caption: String = {"tap":"쿵", "down":"꾹", "up":"떼기"}[actions[i]] if game.play.is_studio or bar_ch==Track.MOCHI else "%d번째"%(i+1)
		if game.cherry_mode:
			caption = Round.Cherry.LABEL[actions[i]]
		var mark := "정확"
		var color := Color("cfe0d3")
		if offsets[i]==null:
			mark = "놓침"
			if actions[i]=="up":
				var note: Dictionary = game.play.notes[i if game.play.continuous else i+offsets.size()]
				if note.has("release_miss"):
					mark = "일찍 뗌" if note.release_miss=="early" else "시간 초과"
			color = Color("f4cdbd")
		elif absi(offsets[i])>game.play.notes[i if game.play.continuous else i+offsets.size()].exact_ms:
			mark = "빠름" if offsets[i]<0 else "늦음"
			color = GOLD
		game.kit.panel(Rect2(x+2,y,width-4,54),color,12,1)
		game.kit.words(caption,y+3,21,13 if width<50 else 15,INK,x,width)
		if width<70 and mark in ["시간 초과","일찍 뗌"]:
			mark = "초과" if mark=="시간 초과" else "일찍"
		game.kit.words(mark,y+22,28,16 if width<50 else 18,INK,x,width)

func review_ui() -> void:
	var r = game.play.result()
	var data = game.play.timing_report()
	var tip := "모든 박자가 딱 맞았어요!"
	# 다음 탭이 성공해도 앞서 놓친 떼기의 원인을 연습 결과에 남긴다.
	var release_miss := ""
	for note in game.play.notes:
		if note.has("release_miss"):
			release_miss = note.release_miss
	if game.cherry_mode and r.hits<r.total:
		tip = game.cherry_view.tip(game.play.kinds[game.play.practice][data.offsets.find(null)])
	elif release_miss=="early":
		tip = "빈 원까지 조금 더 길게 눌러요"
	elif release_miss=="late":
		tip = "빈 원에 닿으면 바로 떼요"
	elif r.hits<r.total:
		tip = "선을 따라 꾹, 빈 원에서 떼요" if "down" in game.play.kinds[game.play.practice] else (game.show_data().cue if game.studio_mode else game.shows[game.play.answer_channels[game.play.practice] if game.play.is_remix else game.channel].cue)
	elif data.extras:
		tip = "큰 점에만 맞춰 보세요"
	elif data.early or data.late:
		tip = game.show_data().cue if game.play.continuous else "시범의 간격을 따라 해 봐요"
		if data.early!=data.late:
			tip = "조금만 더 늦게 해 봐요" if data.early>data.late else "조금만 더 일찍 해 봐요"
	game.kit.panel(Rect2(Vector2.ZERO,game.board.size),Color("191b2e88"),0,0)
	var card = game.kit.panel(Rect2(22,0,376,10),PAPER,24,3)
	game.kit.words("%s  ·  연습 %d / %d"%["체리 특집" if game.cherry_mode else game.show_data().short,game.play.practice+1,game.play.patterns.size()],PAD,24,18,NIGHT)
	game.play_hud.step_button("back","<",28,PAD-15,game.play.practice-1)
	game.play_hud.step_button("skip",">",344,PAD-15,game.play.practice+1)
	game.kit.words("성공 %d / %d"%[r.hits,r.total],52,48,38)
	var marks_text := "정확 %d회"%r.exact
	if r.total>r.hits:
		marks_text += "  ·  놓침 %d회"%(r.total-r.hits)
	if data.extras:
		marks_text += "  ·  추가 탭 %d회"%data.extras
	game.kit.words(marks_text,104,24,17)
	review_notes(data.offsets,142)
	game.hud.tip = game.kit.words(tip,210,30,21,NIGHT)
	game.kit.words("연습 기록은 저장하지 않아요",242,22,15)
	var clear: bool = r.hits==r.total and data.extras==0
	var next: int = (game.play.practice+1)%game.play.patterns.size()
	game.hud.retry = game.kit.button_icon(game.kit.button("한 번 더",Rect2(46,282,158,52),practice.bind(game.play.practice),SOFT if clear else RED,20),AirButton.Icon.RETRY)
	game.hud.next = game.kit.button_icon(game.kit.button("다음 구간" if next else "첫 구간",Rect2(216,282,158,52),practice.bind(next),RED if clear and next else SOFT,20),AirButton.Icon.PLAY)
	game.kit.button_icon(game.kit.button(game.menu_view.start_label(),Rect2(46,334+GAP,328,52),game.begin.bind(false),RED if clear and not next else SOFT,20),AirButton.Icon.PLAY)
	var leave := game.kit.button("결과로" if game.original_play else ("체리 특집" if game.cherry_mode else "방송 선택"),Rect2(46,398+GAP,328,48),exit_practice)
	if not game.original_play:
		game.kit.button_icon(leave,AirButton.Icon.TV)
	game.kit.settle(card,458)
