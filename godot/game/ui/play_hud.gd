extends RefCounted

const EditionTag = preload("res://game/ui/edition_tag.gd")
const Palette = preload("res://game/palette.gd")
const Catalog = preload("res://game/show_catalog.gd")
const Goals = preload("res://game/goals.gd")
const TurnTag = preload("res://game/ui/turn_tag.gd")
const Beats = preload("res://game/ui/beats.gd")
const CountIn = preload("res://game/ui/count_in.gd")
const BeatRing = preload("res://game/ui/beat_ring.gd")
const Strokes = preload("res://game/strokes.gd")
const Cutin = preload("res://game/cutin.gd")
const Hearts = preload("res://game/arcade/hearts.gd")
const Kitchen = preload("res://game/kitchen.gd")
const Round = preload("res://game/round.gd")
const Records = preload("res://game/records.gd")
const AirButton = preload("res://game/air_button.gd")
const ComboText = preload("res://game/ui/combo_text.gd")
const INK := Palette.INK
const PAPER := Palette.PAPER
const GOLD := Palette.GOLD   # 켜진 상태와 배지
const RED := Palette.RED    # 가장 중요한 단추 하나
const NIGHT := Palette.NIGHT  # 벽, 그리고 카드 위의 제목 글자
const LIGHT := Palette.LIGHT
const EDGE := 36.0  # 방송 선택에서 로고, 제목, 별, 시작 단추가 시작하는 세로선
const SAYS := {"exact":"JUDGE_EXACT", "fast":"JUDGE_FAST", "slow":"JUDGE_SLOW", "extra":"JUDGE_EXTRA", "late":"JUDGE_LATE", "soon":"JUDGE_SOON", "early":"JUDGE_EARLY", "timeout":"JUDGE_TIMEOUT", "wrong":"JUDGE_WRONG"}
const HEART := 24/Hearts.SIDE   # 차례 이름표보다 작게 둔다
const REST := ["", "HUD_REST_HALF", "HUD_REST_1", "HUD_REST_1_HALF", "HUD_REST_2"]

var game: BroadcastGame
var strokes: Strokes   # 편집실과 카메라실의 긋기
const TELL := 650        # 틀린 이유를 읽을 시간(ms)
const REMIND := 2600     # 세 번 이어 틀리면 누르는 법을 다시 알려 주는 시간
var slips := 0           # 이어서 틀린 수
var remind_at := -99999
var down_until := 0      # 목숨이 다 된 뒤 결과로 넘어가는 시각

func _init(owner: BroadcastGame) -> void:
	game = owner
	strokes = Strokes.new(owner)

func allows_ring() -> bool:
	return game.play.allow_guide and not game.cherry_mode and (game.play.continuous or game.picked()<Catalog.REGULAR)

func add_ring() -> void:
	var y: float = game.board.size.y-(156 if game.play.is_studio else 176)
	game.hud.ring = game.kit.put(BeatRing.new(),Rect2(154,y,112,112))
	if game.play.is_studio:
		game.hud.ring.pivot_offset = Vector2(56,56)
		game.hud.ring.scale = Vector2.ONE*0.84
	update_ring(game.stage.t)

func update_ring(ms: int) -> void:
	if game.hud.has("ring"):
		game.hud.ring.room = game.picked()
		game.hud.ring.refresh(game.play,ms,game.stage.reduced,maxi(game.play.start,game.start_ms))

func first_lesson() -> bool:
	return game.play.continuous and game.picked()==Catalog.Track.PUDDING and not game.shorts.active and not game.editions.active and game.play.practice==0 and not game.play.lessons.is_empty() and game.records.best(0)==0

func dots_enabled() -> bool:
	if first_lesson() and game.beat_ring and allows_ring() and not game.guide:
		return false
	return game.play.practice>=0 or (game.guide and game.play.allow_guide)

func add_beats() -> void:
	game.hud.beats = game.kit.put(Beats.new(),Rect2())
	game.hud.beats.visible = dots_enabled()
	game.stage.studio_cast.guide = game.hud.beats.visible

func add_countdown() -> void:
	# 제작실은 모니터 위 빈 칸에 맞춰 말풍선과 손을 비운다.
	if game.play.is_studio and game.play.continuous:
		game.hud.countdown = game.kit.put(CountIn.new(),Rect2(140,4,140,60))
		return
	# 김밥의 집게는 화면 가운데를 오르내린다. 숫자는 오른쪽 벽으로 옮긴다.
	var factory := Catalog.factory_layout(game.stage.active_channel())
	var center := Vector2(318,118) if factory else Vector2(210,118 if dots_enabled() else 88)
	game.hud.countdown = game.kit.put(CountIn.new(),Rect2(center-Vector2(100,60),Vector2(200,120)))

func refresh_countdown(ms: int) -> void:
	# 첫 마디에 쉼이 있으면 ‘준비’를 조금 더 보여 준다.
	var left := mini(game.stage.count_to-ms,game.play.intro_ms)
	game.hud.countdown.refresh(left,game.play.beat_ms,game.stage.reduced)

func lesson_controls() -> void:
	var plan := game.play.lessons
	var label := tr("HUD_LESSON") if plan.size()==1 else tr("HUD_LESSON_COUNT").format({"i":int(plan.find(game.play.practice)+1), "n":plan.size()})
	game.kit.lesson_controls(label,game.clock.go_live,52.0 if game.hud.factory else 6.0)

func countdown_ui() -> void:
	# 첫 타를 알리는 원은 실전과 같은 자리에 두고 그 아래에 구간 안내를 둔다.
	var first_ring := game.beat_ring and allows_ring() and game.play.continuous and game.start_ms in game.play.note_times
	var y := game.board.size.y-64
	game.kit.panel(Rect2(12,y,396,56),PAPER,20,3)
	var resume_label := tr("HUD_RESUME_BAR") if game.play.continuous else tr("HUD_RESUME_DEMO")
	if game.shorts.active:
		resume_label = game.shorts.label()
	if game.clock.paused_round:
		resume_label = tr("HUD_WATCH_DEMO")
	if not game.play.lessons.is_empty():
		resume_label = tr("HUD_LESSON_THEN_LIVE") if game.play.practice==game.play.lessons.back() else tr("HUD_LESSON")
	elif game.play.practice>=0:
		resume_label = tr("HUD_PRACTICE_COUNT").format({"i":int(game.play.practice+1), "n":game.play.patterns.size()})
	game.kit.words(resume_label,y+3,24,18,NIGHT)
	add_countdown()
	add_beats()
	layout_cues()
	game.hud.beats.refresh(game.play,game.start_ms-roundi(game.clock.count_beat*game.play.beat_ms),game.stage.reduced,game.start_ms)
	if game.hud.beats.visible and (game.play.practice>=0 or not game.play.lessons.is_empty()):
		var has_hold: bool = game.play.practice>=0 and "down" in game.play.kinds[game.play.practice]
		var legend_text := "HUD_LEGEND_HOLD" if has_hold else "HUD_LEGEND_TAP"
		var lx: float = 200.0 if game.hud.factory else 80.0
		var lw: float = 204.0 if game.hud.factory else 260.0
		var ly: float = maxf(6.0,game.hud.beats.position.y-21.0)
		var col: Color = LIGHT if game.studio_mode else NIGHT
		game.hud.beat_legend = caption(game.kit.words(strokes.say(legend_text,game.play.channel_of(game.start_ms,game.picked())),ly,18,12,col,lx,lw),3)
	game.hud.countdown.refresh(roundi(game.clock.count_beat*game.count_interval()),game.count_interval(),game.stage.reduced)
	if first_ring:
		add_ring()
	# 처음 연습하는 사람은 '내 차례'를 바로 누르라는 말로 읽기 쉽다. 쉬는 박을 먼저 알려 준다.
	var first_time: bool = game.play.practice==0 and game.channel==Catalog.Track.PUDDING and not game.remix_mode and not game.studio_mode and game.records.best(Catalog.Track.PUDDING)==0
	var help: String = (tr("HUD_FIRST_TAP_HELP") if game.play.continuous else tr("HUD_FIRST_NOD_HELP")) if first_time else game.show_data().help
	if first_lesson():
		help = tr("HUD_FIRST_ANYWHERE")
	elif game.play.continuous and game.play.practice>=0 and "down" in game.play.kinds[game.play.practice]:
		if game.play.is_studio:
			help = strokes.say("HUD_HOLD_HELP",game.play.channel_of(game.start_ms,game.picked()))
		elif game.play.channel_of(game.start_ms,game.picked())==Catalog.Track.MOCHI:
			help = tr("HUD_HOLD_EARS")
		else:
			help = tr("HUD_HOLD_RING")
	elif game.cherry_mode:
		help = game.cherry_view.tip(game.play.upcoming(game.start_ms).kind)
	elif game.sound.beat_cues and not game.muted:
		help = strokes.say("HUD_CUE_LONG",game.play.channel_of(game.start_ms,game.picked()))
	if game.shorts.active:
		help = tr(game.shorts.TIPS[game.channel])
	game.kit.words(help,y+27,23,Cutin.fit(help,282,16))
	game.hud.pause = game.kit.air_button(AirButton.Icon.PAUSE,354,game.clock.pause)
	if not game.play.lessons.is_empty():
		lesson_controls()
	elif game.play.practice>=0:
		step_button("back","<",18,y+4,game.play.practice-1)
		step_button("skip",">",354,y+4,game.play.practice+1)

# 연습 구간을 하나씩 옮긴다. 준비 숫자가 나오는 동안에도 이어서 누를 수 있다.
func step_button(key: String, mark: String, x: float, y: float, group: int) -> void:
	if group<0 or group>=game.play.patterns.size():
		return
	var link := game.kit.menu_link(mark,Rect2(x,y,48,48),game.review_view.practice.bind(group),26)
	for state in ["font_color","font_pressed_color","font_hover_color"]:
		link.add_theme_color_override(state,INK)
	link.accessibility_name = tr("HUD_PRACTICE_BAR").format({"n":group+1})
	game.hud[key] = link

func caption(label: Label, strength := 3) -> Label:
	if label.get_theme_color("font_color")!=LIGHT:
		label.add_theme_color_override("font_outline_color",Color(LIGHT,0.86))
		label.add_theme_constant_override("outline_size",strength)
	return label

func game_ui() -> void:
	var h := game.board.size.y
	slips = 0
	remind_at = -99999
	game.hud.pause = game.kit.air_button(AirButton.Icon.PAUSE,354,game.clock.pause)
	var dots := dots_enabled()
	if game.beat_ring and allows_ring():
		add_ring()
	game.effects.cut_top = 74.0 if dots else 56.0
	if game.editions.active and game.play.practice<0:
		var view := game.editions
		game.hud.edition = game.kit.put(EditionTag.new(game.play,view.chart,view.bpm(view.speed),view.hard),Rect2(10,14,122,32))
	elif game.shorts.active and not game.play.watch and game.play.practice<0:
		var tag := game.kit.words(game.shorts.label(),16,31,16,LIGHT,14,112)
		tag.add_theme_stylebox_override("normal",game.kit.box(NIGHT,15,0))
		game.hud.take = tag
	elif game.session.is_pro() and not game.encore_mode and game.play.practice<0 and not game.play.watch:
		game.hud.pro = game.kit.pro_badge(EDGE,20)
	game.effects.guide = dots
	var top_ink := LIGHT if game.studio_mode else NIGHT
	add_countdown()
	game.hud.countdown.hide()
	game.hud.turn = game.kit.put(TurnTag.new(),Rect2())
	game.hud.turn.compact = not game.play.continuous and not game.play.watch
	game.hud.turn.small = dots or game.hud.turn.compact
	game.hud.turn.dark = game.studio_mode
	add_beats()
	if game.play.practice>=0 and game.play.lessons.is_empty():
		game.hud.practice_count = caption(game.kit.words(tr("HUD_PRACTICE_COUNT").format({"i":int(game.play.practice+1), "n":game.play.patterns.size()}),64,23,16,top_ink,0,104))
	if game.play.hearts:
		game.hud.hearts = game.kit.put(Hearts.new(),Rect2(18,18,Hearts.STEP*4+Hearts.SIDE,Hearts.SIDE))
		game.hud.hearts.scale = Vector2.ONE*HEART
		game.hud.hearts.reduced = game.stage.reduced
		game.hud.hearts.refresh(game.play.live_result(game.start_ms).lives,-10000,-10000,game.start_ms)
	layout_cues()
	if not game.play.lessons.is_empty():
		lesson_controls()

	game.hud.combo = game.kit.put(ComboText.new(true),Rect2(0,5,0,0))
	game.hud.combo_label = game.kit.put(ComboText.new(false),Rect2(0,9,0,0))
	# 박자 원이 가장 커져도 아래쪽 자막까지 닿지 않도록 한다.
	var row := h-34
	game.hud.judge_y = row-22+(8 if game.play.is_studio and game.hud.has("ring") else 0)
	if first_lesson():
		game.kit.panel(Rect2(22,h-60,376,48),Palette.PAPER,20,0)
		game.hud.judge = game.kit.words("",game.hud.judge_y,44,20,INK,22,376)
	else:
		game.hud.judge = caption(game.kit.words("",game.hud.judge_y,44,22,INK,102,216),5)
	if not game.play.watch and game.play.practice < 0:
		if not game.encore_mode:
			game.kit.reward_sheet(Catalog.art(game.picked(),true),true)
		game.hud.rating_title = caption(game.kit.words(tr("UI_RATING"),row-25,20,15,INK,EDGE,76),4)
		game.hud.rating = caption(game.kit.words("0.0%",row-6,28,23,INK,EDGE,76),5)
		game.hud.live_stars = game.kit.put(Goals.new(-1,false),Rect2(0,row-16,10,32))
		game.hud.live_stars.live = true
		game.hud.live_stars.size.x = game.hud.live_stars.wide()
		game.hud.live_stars.position.x = 420-EDGE-game.hud.live_stars.size.x
		game.hud.live_stars.pivot_offset = game.hud.live_stars.size/2
	game.hud.track = game.kit.put(ColorRect.new(),Rect2(0,h-4,420,4))
	game.hud.track.color = Color(INK,0.14)
	game.hud.meter = game.kit.put(ColorRect.new(),Rect2(0,h-4,0,4))
	game.hud.meter.color = RED
	if game.play.fell_at>=0:
		curtain()

func layout_cues() -> void:
	# 김밥 편에서는 중앙 집게의 축과 양쪽 집게발이 움직이는 자리를 비운다.
	var factory: bool = Catalog.factory_layout(game.stage.active_channel())
	if game.hud.get("factory")==factory:
		return
	game.hud.factory = factory
	# 오른쪽 차례 안내와 피버가 동시에 튀어도 닿지 않게 막대와 글자를 함께 옮긴다.
	if game.hud.has("turn"):
		game.effects.combo_offset = -12.0 if game.hud.turn.compact and not factory else 0.0
		game.hud.combo_count = -1
		game.effects.queue_redraw()
	var turn_top: bool = factory and (not game.play.continuous or game.play.watch)
	if game.hud.has("lesson"):
		game.hud.lesson.position.y = 52 if factory else 6
		game.hud.skip_lessons.position.y = game.hud.lesson.position.y+30
	if game.hud.has("edition"):
		game.hud.edition.position.y = 62 if turn_top else 14
	if game.hud.has("pro"):
		# 공장은 차례 표시가 왼쪽으로 옮겨 오므로 그 아래 칸을 쓴다.
		game.hud.pro.position.y = 64 if turn_top else 20
	if game.hud.has("hearts"):
		# 왼쪽 위 줄에 이름표나 차례 배지가 실제로 있을 때만 아래 칸으로 내린다.
		var tagged: bool = game.hud.has("edition") or game.hud.has("pro") or game.hud.has("take")
		game.hud.hearts.position.y = (98 if turn_top else 52) if tagged else (56 if turn_top else 18)
	var left := 138 if game.hud.has("edition") or game.shorts.active else 110
	game.hud.beats.size = Vector2(100 if factory else 200,24)
	game.hud.beats.position = Vector2(253 if factory else left,50)
	if game.hud.has("practice_count"):
		game.hud.practice_count.position = Vector2(260,8) if factory else Vector2(158,76)
	if game.play.is_studio and game.play.continuous:
		game.hud.beats.position.y = 66
		if game.hud.has("practice_count"):
			game.hud.practice_count.position = Vector2(256,12)

func update_play(ms: int) -> void:
	if game.play.cherry and not game.play.watch and ms<game.play.ending_ms:
		game.cherry_view.sensor(ms,Input.get_accelerometer())
		if game.play.fell_at>=0:
			return
	# 자동 보기의 타격음은 스피커로 나가는 시간만큼 먼저 내야 그림과 맞는다.
	var adv: Array[Dictionary] = game.play.advance(mini(ms+game.clock.lead,game.play.end-1) if game.play.watch else ms)
	game.sound.hear(adv)
	var r = game.play.live_result(ms)
	var active_ch: int = game.play.channel_of(ms, game.picked())
	if game.play.is_remix and active_ch != game.last_remix_ch:
		game.last_remix_ch = active_ch
		game.effects.trigger_zap(active_ch, game.show_data(active_ch).short)
	if not adv.is_empty():
		if game.encore.check_encore_damage(adv, ms):
			return
		react(adv,ms)
	if r.combo < Round.FEVER:
		game.voice.fever_tier = 0
		# 기다리는 동안 콤보가 끊기면 축하하지 않는다.
		if game.voice.line in ["fever","super"] or game.voice.line=="cheer" and r.combo==0:
			game.voice.line = ""
	elif not game.play.watch:
		if r.combo >= 25 and game.voice.fever_tier < 2:
			game.voice.fever_tier = 2
			game.voice.say("super",ms)
		elif r.combo >= Round.FEVER and game.voice.fever_tier < 1:
			game.voice.fever_tier = 1
			game.voice.say("fever",ms)
	if r.burst > game.voice.cheered:
		game.voice.cheered = r.burst
		if game.voice.line=="":
			game.voice.say("cheer",ms)
	game.voice.speak(ms+game.clock.lead)
	game.effects.sync(ms, 0 if game.play.watch else r.combo, active_ch)
	game.stage.studio_cast.slide = strokes.slide()
	game.stage.refresh(ms,r)
	if game.hud.has("edition"):
		game.hud.edition.refresh(game.play,ms,game.stage.reduced)
	if game.remix_mode:
		layout_cues()
	update_cues(ms,r)
	if game.hud.has("hearts"):
		game.hud.hearts.refresh(r.lives,r.hurt,r.healed,ms)
		game.hud.hearts.visible = ms<game.play.ending_ms
	var ending: bool = ms>=game.play.ending_ms and not game.encore_mode
	update_combo(r.combo,ending,ms-r.last,ms-r.fever)
	if game.hud.has("live_stars"):
		game.hud.live_stars.visible = not ending
		game.hud.rating.visible = not ending
		game.hud.rating_title.visible = not ending
		if game.hud.get("last_rating",-1)!=r.rating:
			game.hud.last_rating = r.rating
			game.hud.rating.text = "%.1f%%"%r.rating
		var before: int = game.hud.live_stars.stars
		game.hud.live_stars.earn(Goals.earned(r.rating))
		# 이어서 할 때 이미 받은 별은 다시 축하하지 않는다.
		if before>=0 and game.hud.live_stars.stars>before:
			game.stage.star_ms = ms
			game.stage.star_count = game.hud.live_stars.stars
			if not game.stage.reduced:
				var pop = game.hud.live_stars.create_tween()
				pop.tween_property(game.hud.live_stars,"scale",Vector2.ONE*1.25,0.1)
				pop.tween_property(game.hud.live_stars,"scale",Vector2.ONE,0.15)
	game.effects.visible = not ending
	# 피버로 무대가 어두워지면 무대 위에 바로 얹은 글자와 아이콘을 밝게 바꾼다.
	var dim: bool = game.stage.lighting.dark()
	if game.hud.get("dim",false)!=dim:
		game.hud.dim = dim
		game.hud.pause.ink = LIGHT if dim or game.studio_mode else NIGHT
		game.hud.pause.queue_redraw()
		for key in ["judge","rating_title","rating"]:
			if game.hud.has(key):
				game.hud[key].add_theme_color_override("font_color",LIGHT if dim else INK)
				game.hud[key].add_theme_color_override("font_outline_color",NIGHT if dim else Color(LIGHT,0.86))
	game.hud.judge.visible = not ending and game.hud.judge.text!=""
	game.hud.track.visible = not ending
	game.hud.meter.visible = not ending
	game.hud.meter.size.x = game.hud.track.size.x*clampf(float(ms-game.play.start)/(game.play.end-game.play.start),0,1)
	if ending and game.hud.has("take"):
		game.hud.take.hide()
		if not game.hud.has("closing"):
			var note := game.kit.words(game.shorts.cut_title(),game.board.size.y-75,44,21,LIGHT,40,340)
			note.add_theme_stylebox_override("normal",game.kit.box(NIGHT,22,0))
			game.hud.closing = note
	if ms>=game.play.ending_ms and not game.editions.active and not game.shorts.active and not game.play.watch and not game.encore_mode and r.rating>=Records.ENDING and not game.hud.has("special"):
		# 그림 뒤에 남은 상단 버튼이 탭을 받지 않게 한다.
		for node in game.ui.get_children():
			node.hide()
		# 황금 무대를 켜 둔 채 그 위에 기념사진 한 장을 떨어뜨린다.
		game.stage.finale = true
		# 넓은 화면의 양옆까지 덮는다.
		var whole := Rect2(Vector2.ZERO,game.board.size).grow(1200)
		var shade = game.kit.put(ColorRect.new(),whole)
		shade.color = Color(NIGHT,0.45)
		var photo: Panel = game.kit.panel(Rect2(40,game.board.size.y/2-206,340,412),PAPER,10,0)
		var picture = game.kit.picture(Catalog.art(game.picked(),true),Rect2(14,14,312,312),true)
		var title = game.kit.words(tr("RESULT_SPECIAL_ENDING"),330,26,18,RED.darkened(0.16),0,340)
		var name = game.kit.words(game.show_data().ending,354,42,26,INK,0,340)
		for node in [picture,title,name]:
			if node.get_parent()!=photo:
				node.reparent(photo,false)
		# 기울인 그림의 거친 가장자리를 부드러운 종이 테두리로 덮는다.
		var rim: Panel = game.kit.panel(Rect2(11,11,318,318),Color.TRANSPARENT,5,0)
		var line: StyleBoxFlat = rim.get_theme_stylebox("panel")
		line.draw_center = false
		line.set_border_width_all(5)
		line.border_color = PAPER
		line.anti_aliasing_size = 1.5
		rim.reparent(photo,false)
		game.hud.special = photo
		photo.pivot_offset = photo.size/2
		photo.rotation = deg_to_rad(-3)
		if not game.stage.reduced:
			# 사진이 찍히듯 한 번 밝아지고, 크게 떨어져 탁 붙는다. 방송 끝에서는 아래에서 박자에 맞춘다.
			if not game.stage.closing():
				photo.scale = Vector2.ONE*1.5
				photo.rotation = deg_to_rad(9)
				var pop = photo.create_tween().set_parallel()
				pop.tween_property(photo,"scale",Vector2.ONE,0.2).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
				pop.tween_property(photo,"rotation",deg_to_rad(-3),0.2)
				pop.chain().tween_property(photo,"scale",Vector2.ONE*1.035,0.07)
				pop.chain().tween_property(photo,"scale",Vector2.ONE,0.12)
			var flash = game.kit.put(ColorRect.new(),whole)
			flash.color = Color(LIGHT,0.7)
			var fade = flash.create_tween()
			fade.tween_property(flash,"modulate:a",0.0,0.25)
			fade.tween_callback(flash.queue_free)
	if game.hud.has("special") and game.stage.closing() and not game.stage.reduced:
		jiggle(game.hud.special,game.stage.end_beats())
	if game.play.hearts and r.lives==0 and ms<game.play.ending_ms:
		fall(ms)

# 목숨이 다 되면 음악이 멎고 잠깐 뒤 결과로 간다. 그때까지 맞힌 만큼은 기록에 남는다.
func fall(ms: int) -> void:
	game.play.fell_at = ms
	down_until = Time.get_ticks_msec()+Hearts.DOWN_MS
	game.sound.stop()
	game.sound.effect("oops")
	curtain()

func curtain() -> void:
	Hearts.curtain(game)
	if game.hud.has("ring"):
		game.hud.ring.hide()
	for key in ["pause","judge","combo","combo_label","rating_title","rating"]:
		if game.hud.has(key):
			game.hud[key].hide()

func fallen() -> void:
	if Time.get_ticks_msec()<down_until:
		return
	if not game.coins.can_offer():
		game.result_view.finish()
		return
	var group := game.play.fell_group()
	game.sponsor.ask({"group":group,"close":game.result_view.finish,
		"label":tr("OFFER_PART").format({"i":group+1, "n":game.play.patterns.size()}),
		"tip":tr("OFFER_FROM").format({"n":Hearts.COUNT})})

# 기념사진은 두 번째 음에 떨어지고, 음마다 튄다. 푸딩 편에서는 푸딩처럼 더 찰랑거린다.
func jiggle(photo: Control, beats: float) -> void:
	var fall := pow(clampf(beats/Kitchen.KNOCKS[1],0,1),2)
	var soft := Kitchen.jelly(beats,1)*(1.0 if game.stage.pudding_end() else 0.55)
	photo.pivot_offset = Vector2(photo.size.x/2,photo.size.y)
	photo.scale = Vector2(1+0.06*soft,1-0.07*soft)*lerpf(1.5,1,fall)
	photo.rotation = deg_to_rad(lerpf(9,-3,fall)+0.9*Kitchen.sway(beats))

# 정해진 판정에 화면과 소리로 반응한다. 연습에서는 박자에 집중하도록 컷인을 쓰지 않는다.
func react(events: Array[Dictionary], ms: int) -> void:
	if events.any(func(ev): return ev.what in ["miss","extra"]):
		game.stage.mistake_ms = ms
	var last := {}
	for ev in events:
		if ev.what in ["hit","miss","extra"] and not ev.has("same"):
			last = ev
		if ev.what=="hit":
			slips = 0
		elif ev.what in ["miss","extra"] and not ev.has("same"):
			slips += 1
			if slips%3==0:
				remind_at = ms
	# 한 프레임에 여러 판정이 와도 마지막 동작에만 도장과 진동을 함께 준다.
	if not last.is_empty() and not game.play.watch and game.effects.active:
		var hit: bool = last.what=="hit"
		game.hud.beats.stamp(ms,hit,last.note.at if last.note else -1)
		game.effects.haptic(hit,last.why=="exact")
	# 연속 본방에서는 quiet가 이미 배경 예고 한 박을 비운다.
	var guard := 0.0 if game.play.continuous else game.play.step_ms
	var room: bool = game.play.practice<0 and game.play.quiet(ms,roundi(game.effects.CUT*1000*game.encore.encore_speed+guard),true)
	var cut := game.effects.on_events(events,game.play.watch,room)
	if cut=="":
		return
	var length := roundi(game.sound.CUTINS[cut].get_length()*1000*game.encore.encore_speed)
	# 출력이 늦는 이어폰에서는 소리가 다음 예고에 닿을 수 있다. 그때는 그림만 보여 준다.
	if game.voice.calls.free_at(ms+game.clock.lead,length+80) and game.play.quiet(ms+game.clock.lead,length,true):
		game.sound.cutin(cut)
		game.voice.talk_until = maxi(game.voice.talk_until,ms+game.clock.lead+length)
	if cut=="thud":
		game.voice.say("oops",ms,250+length)

func update_cues(ms: int, r: Dictionary) -> void:
	var play := game.play
	update_ring(ms)
	var hud := game.hud
	var beats: Beats = hud.beats
	var tag: TurnTag = hud.turn
	var frame := play.frame_at(ms)
	var mine := frame.responding
	var group := frame.group
	var is_coop: bool = game.coop_mode and not play.watch and play.practice < 0
	var player_tag := ("%dP"%(1 if group % 2 == 0 else 2)) if is_coop and group >= 0 else ""
	var pattern: String = play.patterns[group] if group>=0 else ""
	var first := 0 if pattern.is_empty() else int(pattern[0])
	var local := frame.local
	var waiting: bool = mine and local<first*play.step_ms and r.last<ms-int(local)
	var resting: bool = waiting and beats.visible
	beats.refresh(play,ms,game.stage.reduced,game.start_ms)
	var turn := tr("HUD_COOP_READY").format({"player":player_tag}) if is_coop else tr("HUD_WATCH")
	if ms<play.intro_ms:
		turn = ""
	elif ms>=play.ending_ms:
		turn = tr("HUD_OFF_AIR")
	elif play.watch:
		turn = tr("HUD_AUTO")
	elif play.continuous:
		turn = ""
	elif resting:
		turn = tr(REST[first])
	elif mine:
		turn = tr("HUD_COOP_TURN").format({"player":player_tag}) if is_coop else tr("HUD_YOUR_TURN")
	var my_turn: bool = mine and not play.watch and ms<play.ending_ms and not resting
	if not hud.has("special"):
		refresh_countdown(ms)
		tag.visible = turn!="" and not (play.watch and hud.countdown.visible)
		if hud.has("practice_count"):
			hud.practice_count.visible = not hud.countdown.visible
	tag.show_turn(turn,my_turn,82.0 if hud.factory else 306.0 if tag.compact else 210.0)
	# 차례가 바뀌는 순간에만 짧게 커졌다 돌아온다.
	tag.scale = Vector2.ONE*(1.0 if game.stage.reduced or play.watch or group<0 or ms>=play.ending_ms else 1+0.14*sin(PI*clampf(local/160.0,0,1)))
	var since_break: int = ms-r.broken
	var judge: Label = hud.judge
	var said := judgment(ms,r,mine,waiting,since_break)
	if judge.text!=said:
		judge.text = said
	fit_judge()
	# 타격 직후에만 판정 자막이 살짝 떠오른다. 안내 문장은 움직이지 않는다.
	var age: int = ms-play.feedback_at
	var struck: bool = not game.stage.reduced and age>=0 and age<285 and play.feedback in ["exact","fast","slow"] and not play.watch and play.active<0
	judge.position.y = hud.judge_y + (5.0*(1.0-smoothstep(0,125,age)) if struck else 0.0)

func update_combo(count: int, ending: bool, age := -1, fever_age := -1) -> void:
	var hud := game.hud
	var number: ComboText = hud.combo
	var label: ComboText = hud.combo_label
	number.visible = not ending and not game.play.watch and count>=5
	label.visible = number.visible
	if hud.get("combo_count",-1)!=count or hud.combo_reduced!=game.stage.reduced:
		hud.combo_count = count
		hud.combo_reduced = game.stage.reduced
		number.set_count(count,game.stage.reduced)
		label.set_count(count,game.stage.reduced)
		var center := game.effects.fever_rect().get_center().x
		number.position.x = roundf(center-(number.size.x+label.size.x+8)/2)
		label.position.x = number.position.x+number.size.x+8
	if not number.visible or game.stage.reduced:
		age = -1
		fever_age = -1
	number.animate(count,age,fever_age)
	label.animate(count,age,fever_age)

# 별이 튀는 순간에도 판정 자막과 시청률 사이의 간격을 유지한다.
func fit_judge() -> void:
	var hud := game.hud
	if not hud.has("live_stars"):
		return
	var label: Label = hud.judge
	if hud.get("fit_text")==label.text:
		return
	hud.fit_text = label.text
	var left: float = hud.rating.get_rect().end.x+6
	var room: float = hud.live_stars.position.x-14-left
	var px := Cutin.fit(label.text,room,22)
	label.add_theme_font_size_override("font_size",px)
	label.size.x = room
	label.position.x = left

func judgment(ms: int, r: Dictionary, mine: bool, waiting: bool, since_break: int) -> String:
	if game.picked()==Catalog.Track.STUDIO_REMIX and game.play.continuous and not game.show_data().has("answers"):
		var i := game.play.note_times.bsearch(ms)
		if i>0 and i<game.play.notes.size():
			var n := game.play.notes[i]
			if n.ch!=game.play.notes[i-1].ch and n.at-ms<=800 and ms-game.play.notes[i-1].at>100:
				match n.ch:
					Catalog.Track.EDIT: return tr("HUD_ROOM_EDIT")
					Catalog.Track.CAMERA: return tr("HUD_ROOM_CAMERA")
					_: return tr("HUD_ROOM_HOLD" if n.kind=="down" else "HUD_ROOM_TAP").format({"name":game.show_data(n.ch).short})
	return verdict(ms,r,mine,waiting,since_break)

func verdict(ms: int, r: Dictionary, mine: bool, waiting: bool, since_break: int) -> String:
	var frame := game.play.frame_at(ms)
	var active_ch := frame.channel if game.play.is_remix else game.picked()
	var room := game.play.channel_of(ms,game.picked())   # 편집실과 카메라실은 손동작에 맞는 말로 바꿔 준다.
	if ms<game.play.intro_ms/2 and game.play.after_lessons:
		return tr("HUD_LIVE_NOW")
	if game.play.cherry:
		return game.cherry_view.judgment(ms)
	# 박자 점이 없으면 떡메치기의 떼는 때는 뒤쪽 토끼의 귀가 알려 준다.
	var ears: bool = active_ch==Catalog.Track.MOCHI and not game.studio_mode
	var hold_on := strokes.say("JUDGE_HOLDING_RING" if game.hud.beats.visible else "JUDGE_HOLDING_EARS" if ears else "JUDGE_HOLDING",room)
	if ms>=game.hurried and ms-game.hurried<1200 and not mine:
		return tr("HUD_WATCH_FIRST")
	if ms<game.play.intro_ms:
		if first_lesson():
			return tr("HUD_FIRST_ANYWHERE")
		if game.play.continuous:
			if game.sound.beat_cues and not game.muted and not game.play.watch:
				return strokes.say("HUD_CUE_SHORT",room)
			if game.hud.has("ring") and not game.play.watch:
				return strokes.say("HUD_RING_IF",room)
			return game.show_data().cue
		# 정규 방송은 처음부터 치지만 여기서는 시범이 먼저다.
		return game.show_data().title if game.play.watch or game.encore_mode else tr("HUD_COOP_START") if game.coop_mode else tr("HUD_COPY")
	elif ms>=game.play.ending_ms:
		return tr("HUD_GOOD_WORK")
	elif game.play.active>=0:
		if game.studio_mode:
			# 제작실은 말풍선에 떼기 안내가 있어 하단 문구는 비운다.
			return ""
		var release := game.play.notes[game.play.active+1]
		return tr("JUDGE_RELEASE_NOW") if release.at-ms<=release.window_ms else hold_on
	elif ms-game.play.feedback_at<350 and game.play.feedback in ["early","timeout"]:
		return strokes.say(SAYS[game.play.feedback],room)
	elif game.play.feedback=="extra" and ms-game.play.feedback_at<TELL and ms>=game.play.feedback_at and not game.play.watch:
		# 왜 틀렸는지 먼저 말한다. 가까운 박이 없으면 쉬는 박에 친 것이다.
		var off := game.play.stray(game.play.feedback_at)
		return tr(SAYS.late if off>0 else SAYS.soon if off<0 else "JUDGE_RESTING" if waiting or game.play.continuous else SAYS.extra)
	elif since_break<350 and r.combo==0:
		return tr("JUDGE_COMBO_LOST")
	# 첫 박에 바로 누르는 꾹도 앞 마디 끝부터 예고한다.
	if game.play.continuous:
		var next := game.play.note_times.bsearch(ms+1)
		if next < game.play.notes.size():
			var n: Dictionary = game.play.notes[next]
			if n.kind=="down" and n.at-ms<=350 and (n.hit<0 or game.play.watch):
				return strokes.say("JUDGE_HOLD_NEXT",room)
	# 같은 박자표에서 시범과 자동 보기의 길게 누르는 구간도 끝까지 안내한다.
	var hold: int = game.hud.beats.kinds.find("down")
	if hold>=0:
		var local := frame.local
		var down: float = int(game.hud.beats.pattern[hold])*game.play.step_ms
		var up: float = int(game.hud.beats.pattern[hold+1])*game.play.step_ms
		if local>=down-350 and local<down and (not mine or game.play.watch or r.last<ms-int(local)+int(down)-game.play.window_ms):
			return strokes.say("JUDGE_HOLD_NEXT",room)
		if (not mine or game.play.watch) and local>=down and local<=up+game.play.window_ms:
			if game.studio_mode:
				return ""
			return strokes.say("JUDGE_RELEASE",room) if up-local<=game.play.window_ms else hold_on
	if not game.play.watch and r.combo and r.combo%5==0 and ms-r.last<380:
		return tr("JUDGE_STREAK").format({"n":int(r.combo)})
	elif ms-game.play.feedback_at<285:
		if r.released and game.play.feedback=="exact":
			return strokes.say("JUDGE_RELEASE_EXACT",room)
		return strokes.say(SAYS[game.play.feedback],room)
	elif game.play.watch and ms-r.last<240:
		return ""
	# 한 판에서 처음 나오는 꾹은 앞 구간부터 떼는 때를 알려 준다. 치는 순간에는 읽을 틈이 없다.
	if game.play.continuous and ears and game.play.practice<0:
		var lead: int = game.play.first_hold-ms
		if lead>350 and lead<3000:
			return tr("JUDGE_HOLD_SOON")
	if ms>=remind_at and ms-remind_at<REMIND and mine and not game.play.watch:
		return strokes.say("HUD_RING_WHEN",room) if game.hud.has("ring") else game.show_data(active_ch).cue if game.studio_mode else game.shows[active_ch].cue
	if not mine or waiting:
		if first_lesson():
			return tr("HUD_FIRST_SPOON")
		if game.play.continuous:
			return game.show_data().cue if frame.group==0 else ""
		if "down" in game.hud.beats.kinds and game.hud.beats.visible:
			return strokes.say("HUD_DOT_LINE",room)
		if game.studio_mode and game.play.is_remix and not game.show_data().has("answers"):
			return game.show_data(active_ch).cue
		return (game.show_data().cue if game.studio_mode else game.shows[active_ch].cue) if game.hud.beats.visible or frame.group==0 else ""
	for i in range(game.play.window_start(ms), game.play.notes.size()):
		var n: Dictionary = game.play.notes[i]
		if n.at > ms:
			break
		if not n.demo and n.hit<0 and ms-n.at>n.window_ms and ms-n.at<420:
			return tr("JUDGE_MISS")
	return ""

func press(ms: int, id: int, up: bool, move := "tap") -> void:
	# 시범 중에도 손은 움직인다. 첫 타의 빠른 입력 범위부터 채점한다.
	if game.play.continuous and ms<game.stage.count_to-game.play.window_ms:
		if not up:
			game.stage.swing(ms, move)
		return
	var events: Array[Dictionary] = game.play.tap(ms,id,up,move)
	# 지난 박의 시간 초과가 같은 프레임에 섞일 수 있다.
	if not up:
		if events.any(func(e): return e.what == "hit" and e.note.kind != "up"):
			game.stage.stop_swing()
		else:
			game.stage.swing(ms, move)
	var combo: int = game.play.live_result(ms).combo if not events.is_empty() and game.play.practice < 0 else 0
	game.sound.hear(events,combo)
	if game.stage.studio_cast.touch(ms,id,up):
		game.sound.lift_key()
	# 시범 중에 누르면 고장으로 오해하지 않게 한 번만 알려 준다. 감점은 없다.
	if events.is_empty() and not up and ms>=game.play.intro_ms and ms<game.play.ending_ms and not game.play.continuous and game.hurried<0 and not game.play.is_responding(ms):
		game.hurried = ms
	if not events.is_empty():
		if game.encore.check_encore_damage(events, ms):
			return
		react(events,ms)
		if game.play.hearts and game.hud.has("hearts"):
			var r := game.play.live_result(ms)
			game.hud.hearts.refresh(r.lives,r.hurt,r.healed,ms)
			if r.lives==0:
				fall(ms)
