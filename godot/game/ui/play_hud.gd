extends RefCounted

const Palette = preload("res://game/palette.gd")
const Catalog = preload("res://game/show_catalog.gd")
const Goals = preload("res://game/goals.gd")
const TurnTag = preload("res://game/ui/turn_tag.gd")
const Beats = preload("res://game/ui/beats.gd")
const Kitchen = preload("res://game/kitchen.gd")
const Round = preload("res://game/round.gd")
const Records = preload("res://game/records.gd")
const AirButton = preload("res://game/air_button.gd")
const FONT = Palette.FONT
const INK := Palette.INK
const PAPER := Palette.PAPER
const GOLD := Palette.GOLD   # 켜진 상태와 배지
const RED := Palette.RED    # 가장 중요한 단추 하나
const NIGHT := Palette.NIGHT  # 벽, 그리고 카드 위의 제목 글자
const LIGHT := Palette.LIGHT
const EDGE := 36.0  # 방송 선택에서 로고, 제목, 별, 시작 단추가 시작하는 세로선
const SAYS := {"exact":"딱 맞아요!", "fast":"살짝 빨라요", "slow":"살짝 늦어요", "extra":"엇!", "early":"일찍 뗐어요", "timeout":"너무 오래 눌렀어요"}
const REST := ["", "반 박 쉬고", "한 박 쉬고", "한 박 반 쉬고", "두 박 쉬고"]

var game: BroadcastGame

func _init(owner: BroadcastGame) -> void:
	game = owner

func countdown_ui() -> void:
	var y := game.board.size.y-163
	game.kit.panel(Rect2(24,y,372,139),PAPER,24,3)
	var resume_label := "구간 처음부터" if game.play.continuous else "시범부터 이어서"
	game.kit.words("연습   %d / %d"%[game.play.practice+1,game.play.patterns.size()] if game.play.practice>=0 else resume_label,y+14,26,19,NIGHT)
	game.hud.countdown = game.kit.words(str(game.clock.count_beat),y+42,52,48,RED)
	# 처음 연습하는 사람은 '내 차례'를 바로 누르라는 말로 읽기 쉽다. 쉬는 박을 먼저 알려 준다.
	var first_time: bool = game.play.practice==0 and game.channel==Catalog.Track.PUDDING and not game.remix_mode and not game.studio_mode and game.records.best(Catalog.Track.PUDDING)==0
	var help: String = "손을 펴면 기다려요. 끄덕일 때 톡!" if first_time else game.show_data().help
	if game.play.continuous:
		help = game.show_data().help
	elif game.cherry_mode:
		help = game.cherry_view.tip(game.play.upcoming(game.start_ms).kind)
	game.kit.words(help,y+99,24,16)
	game.hud.pause = game.kit.air_button(AirButton.Icon.PAUSE,354,game.clock.pause)

func caption(label: Label, strength := 3) -> Label:
	if label.get_theme_color("font_color")!=LIGHT:
		label.add_theme_color_override("font_outline_color",Color(LIGHT,0.86))
		label.add_theme_constant_override("outline_size",strength)
	return label

func game_ui() -> void:
	var h := game.board.size.y
	game.hud.pause = game.kit.air_button(AirButton.Icon.PAUSE,354,game.clock.pause)
	var dots := game.play.practice>=0 or (game.guide and game.play.allow_guide)
	game.effects.cut_top = 66.0 if dots else 56.0
	if game.session.is_pro() and not game.encore_mode and game.play.practice<0 and not game.play.watch:
		game.hud.pro = game.kit.pro_badge(EDGE,20)
	game.stage.studio_cast.guide = dots
	game.effects.guide = dots
	var top_ink := LIGHT if game.studio_mode else NIGHT
	game.hud.turn = game.kit.put(TurnTag.new(),Rect2())
	game.hud.turn.small = dots
	game.hud.turn.dark = game.studio_mode
	game.hud.beats = game.kit.put(Beats.new(),Rect2(151,42,118,20))
	game.hud.beats.visible = dots
	if game.play.practice>=0:
		game.hud.practice_count = caption(game.kit.words("연습   %d / %d"%[game.play.practice+1,game.play.patterns.size()],64,23,16,top_ink,0,104))
	layout_cues()

	game.hud.combo = game.kit.words("",h-75,50,38,INK,EDGE,30)
	game.hud.combo_label = game.kit.words("콤보",h-56,22,16,INK,EDGE,40)
	for part in [game.hud.combo,game.hud.combo_label]:
		part.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		part.add_theme_color_override("font_outline_color",PAPER)
		part.add_theme_constant_override("outline_size",8 if part==game.hud.combo else 5)
	game.hud.judge = caption(game.kit.words("",h-70,44,22,INK,102,216),5)
	if not game.play.watch and game.play.practice < 0:
		if not game.encore_mode:
			game.kit.reward_sheet(Catalog.art(game.picked(),true),true)
		game.hud.live_stars = game.kit.put(Goals.new(-1,false),Rect2(0,h-64,10,32))
		game.hud.live_stars.live = true
		game.hud.live_stars.size.x = game.hud.live_stars.wide()
		game.hud.live_stars.position.x = 420-EDGE-game.hud.live_stars.size.x
		game.hud.live_stars.pivot_offset = game.hud.live_stars.size/2
	game.hud.track = game.kit.put(ColorRect.new(),Rect2(0,h-4,420,4))
	game.hud.track.color = Color(INK,0.14)
	game.hud.meter = game.kit.put(ColorRect.new(),Rect2(0,h-4,0,4))
	game.hud.meter.color = RED

func layout_cues() -> void:
	# 김밥 편에서는 중앙 집게의 축과 양쪽 집게발이 움직이는 자리를 비운다.
	var factory: bool = Catalog.factory_layout(game.stage.active_channel())
	if game.hud.get("factory")==factory:
		return
	game.hud.factory = factory
	if game.hud.has("pro"):
		# 공장은 차례 표시가 왼쪽으로 옮겨 오므로 그 아래 칸을 쓴다.
		game.hud.pro.position.y = 64 if factory else 20
	game.hud.beats.scale = Vector2.ONE*(0.84 if factory else 1.0)
	game.hud.beats.position = Vector2(253,33 if game.play.practice>=0 else 23) if factory else Vector2(151,42)
	if game.hud.has("practice_count"):
		game.hud.practice_count.position = Vector2(250,8) if factory else Vector2(158,64)

func update_play(ms: int) -> void:
	if game.play.cherry and not game.play.watch and ms<game.play.ending_ms:
		game.cherry_view.sensor(ms,Input.get_accelerometer())
	# 자동 보기의 타격음은 스피커로 나가는 시간만큼 먼저 내야 그림과 맞는다.
	var adv: Array[Dictionary] = game.play.advance(ms+(game.clock.lead if game.play.watch else 0))
	game.sound.hear(adv)
	var r = game.play.live_result(ms)
	var active_ch: int = game.play.channel_of(ms, game.session.track(game.channel))
	if game.play.is_remix and active_ch != game.last_remix_ch:
		game.last_remix_ch = active_ch
		game.effects.trigger_zap(active_ch, game.show_data(active_ch).short)
	if not adv.is_empty():
		if game.encore.check_encore_damage(adv, ms):
			return
		react(adv,ms)
	if r.combo < 15:
		game.voice.fever_tier = 0
		# 기다리는 동안 콤보가 끊기면 축하하지 않는다.
		if game.voice.line in ["fever","super"] or game.voice.line=="cheer" and r.combo==0:
			game.voice.line = ""
	elif not game.play.watch:
		if r.combo >= 25 and game.voice.fever_tier < 2:
			game.voice.fever_tier = 2
			game.voice.say("super",ms)
		elif r.combo >= 15 and game.voice.fever_tier < 1:
			game.voice.fever_tier = 1
			game.voice.say("fever",ms)
	if r.burst > game.voice.cheered:
		game.voice.cheered = r.burst
		if game.voice.line=="":
			game.voice.say("cheer",ms)
	game.voice.speak(ms+game.clock.lead)
	game.effects.sync(ms, 0 if game.play.watch else r.combo, active_ch)
	game.stage.refresh(ms,r)
	if game.remix_mode:
		layout_cues()
	update_cues(ms,r)
	if game.hud.get("combo_count",-1)!=r.combo:
		game.hud.combo_count = r.combo
		game.hud.combo.text = str(r.combo)
		game.hud.combo.size.x = FONT.get_string_size(game.hud.combo.text,HORIZONTAL_ALIGNMENT_LEFT,-1,38).x
		game.hud.combo.pivot_offset = game.hud.combo.size/2
		game.hud.combo_label.position.x = game.hud.combo.get_rect().end.x + 7
		game.hud.combo_label.text = "피버" if r.combo>=15 else "콤보"
		game.hud.combo_label.add_theme_color_override("font_color",RED.darkened(0.16) if r.combo>=15 else INK)
	var ending: bool = ms>=game.play.ending_ms and not game.encore_mode
	if game.hud.has("live_stars"):
		game.hud.live_stars.visible = not ending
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
		game.hud.judge.add_theme_color_override("font_color",LIGHT if dim else INK)
		game.hud.judge.add_theme_color_override("font_outline_color",NIGHT if dim else Color(LIGHT,0.86))
	game.hud.combo.visible = not ending and not game.play.watch and r.combo>=5
	game.hud.combo_label.visible = game.hud.combo.visible
	game.hud.judge.visible = not ending and game.hud.judge.text!=""
	game.hud.track.visible = not ending
	game.hud.meter.visible = not ending
	game.hud.meter.size.x = game.hud.track.size.x*clampf(float(ms-game.play.start)/(game.play.end-game.play.start),0,1)
	if ms>=game.play.ending_ms and not game.play.watch and not game.encore_mode and r.rating>=Records.ENDING and not game.hud.has("special"):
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
		var title = game.kit.words("특별 엔딩",330,26,18,RED.darkened(0.16),0,340)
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
	# 연속 본방에서는 quiet가 이미 요리사 예고 한 박을 비운다.
	var guard := 0.0 if game.play.continuous else game.play.step_ms
	var room: bool = game.play.practice<0 and game.play.quiet(ms,roundi(game.effects.CUT*1000*game.encore.encore_speed+guard),true)
	var cut := game.effects.on_events(events,game.play.watch,room)
	if cut=="":
		return
	var length := roundi(game.sound.CUTINS[cut].get_length()*1000*game.encore.encore_speed)
	# 출력이 늦는 이어폰에서는 소리가 다음 예고에 닿을 수 있다. 그때는 그림만 보여 준다.
	if game.play.quiet(ms+game.clock.lead,length,true):
		game.sound.cutin(cut)
		game.voice.talk_until = maxi(game.voice.talk_until,ms+game.clock.lead+length)
	if cut=="thud":
		game.voice.say("oops",ms,250+length)

func update_cues(ms: int, r: Dictionary) -> void:
	var frame := game.play.frame_at(ms)
	var mine := frame.responding
	var group := frame.group
	var is_coop: bool = game.coop_mode and not game.play.watch and game.play.practice < 0
	var player_tag := ("%dP "%(1 if group % 2 == 0 else 2)) if is_coop and group >= 0 else ""
	var pattern: String = game.play.patterns[group] if group>=0 else ""
	var actions: PackedStringArray = game.play.kinds[group] if group>=0 else PackedStringArray()
	var first := 0 if pattern.is_empty() else int(pattern[0])
	var slots: int = game.play.bar_steps[group] if group>=0 else 8
	var local := frame.local
	var waiting: bool = mine and local<first*game.play.step_ms and r.last<ms-int(local)
	var resting: bool = waiting and game.hud.beats.visible
	var trace: bool = not mine or game.play.watch or game.play.active>=0
	game.hud.beats.show_pattern(pattern,ms,actions,mine,trace,game.stage.reduced,game.play.step_ms,game.play.intro_ms,slots,local,game.play.window_ms)
	var turn := player_tag+"준비!" if is_coop else "잘 봐요"
	if ms<game.play.intro_ms:
		turn = "준비!"
	elif ms>=game.play.ending_ms:
		turn = "방송 끝!"
	elif game.play.watch:
		turn = "자동 시범"
	elif game.play.continuous:
		turn = ""
	elif resting:
		turn = REST[first]
	elif mine:
		turn = player_tag+"차례!" if is_coop else "내 차례!"
	var my_turn: bool = mine and not game.play.watch and ms<game.play.ending_ms and not resting
	if game.play.continuous and not game.hud.has("special"):
		game.hud.turn.visible = turn!=""
	game.hud.turn.show_turn(turn,my_turn,92.0 if game.hud.factory else 210.0)
	# 차례가 바뀌는 순간에만 짧게 커졌다 돌아온다.
	game.hud.turn.scale = Vector2.ONE*(1.0 if game.stage.reduced or game.play.watch or group<0 or ms>=game.play.ending_ms else 1+0.14*sin(PI*clampf(local/160.0,0,1)))
	var since_hit: int = ms-r.last
	var since_break: int = ms-r.broken
	var bump := 0.0 if game.stage.reduced or r.combo==0 else sin(PI*clampf(since_hit/190.0,0,1))
	game.hud.combo.scale = Vector2.ONE*(1+0.16*bump)
	game.hud.judge.text = judgment(ms,r,mine,waiting,since_break)
	# 타격 직후에만 판정 자막이 살짝 떠오른다. 안내 문장은 움직이지 않는다.
	var age: int = ms-game.play.feedback_at
	var struck: bool = not game.stage.reduced and age>=0 and age<285 and game.play.feedback in ["exact","fast","slow"] and not game.play.watch and game.play.active<0
	game.hud.judge.position.y = game.board.size.y-70 + (5.0*(1.0-smoothstep(0,125,age)) if struck else 0.0)

func judgment(ms: int, r: Dictionary, mine: bool, waiting: bool, since_break: int) -> String:
	var frame := game.play.frame_at(ms)
	var active_ch := frame.channel if game.play.is_remix else game.session.track(game.channel)
	if game.play.cherry:
		return game.cherry_view.judgment(ms)
	var hold_on := "꾹… 빈 원에서 떼요!" if game.hud.beats.visible else "꾹…"
	if ms>=game.hurried and ms-game.hurried<1200:
		return "먼저 보고 따라 해요"
	if ms<game.play.intro_ms:
		return game.show_data().cue if game.play.continuous else game.show_data().title
	elif ms>=game.play.ending_ms:
		return "수고했어요!"
	elif game.play.active>=0:
		if game.studio_mode:
			# 제작실은 모니터의 말풍선과 진행 막대로만 떼는 시각을 알린다.
			return ""
		var release := game.play.notes[game.play.active+1]
		return "지금 떼요!" if release.at-ms<=release.window_ms else hold_on
	elif ms-game.play.feedback_at<350 and game.play.feedback in ["early","timeout"]:
		return SAYS[game.play.feedback]
	elif since_break<350 and r.combo==0:
		return "콤보 끊김"
	# 첫 박에 바로 누르는 꾹도 앞 마디 끝부터 예고한다.
	if game.play.continuous:
		var next := game.play.note_times.bsearch(ms+1)
		if next < game.play.notes.size():
			var n: Dictionary = game.play.notes[next]
			if n.kind=="down" and n.at-ms<=350 and (n.hit<0 or game.play.watch):
				return "이번엔 꾹!"
	# 같은 박자표에서 시범과 자동 보기의 길게 누르는 구간도 끝까지 안내한다.
	var hold: int = game.hud.beats.kinds.find("down")
	if hold>=0:
		var local := frame.local
		var down: float = int(game.hud.beats.pattern[hold])*game.play.step_ms
		var up: float = int(game.hud.beats.pattern[hold+1])*game.play.step_ms
		if local>=down-350 and local<down and (not mine or game.play.watch or r.last<ms-int(local)+int(down)-game.play.window_ms):
			return "이번엔 꾹!"
		if (not mine or game.play.watch) and local>=down and local<=up+game.play.window_ms:
			if game.studio_mode:
				return ""
			return "톡! 떼요" if up-local<=game.play.window_ms else hold_on
	if not game.play.watch and r.combo and r.combo%5==0 and ms-r.last<380:
		return "%d연속!"%r.combo
	elif ms-game.play.feedback_at<285:
		if r.released and game.play.feedback=="exact":
			return "톡! 딱 맞아요!"
		return "아직 쉬는 박이에요" if waiting and game.play.feedback=="extra" else SAYS[game.play.feedback]
	elif game.play.watch and ms-r.last<240:
		return ""
	if not mine or waiting:
		if game.play.continuous:
			return game.show_data().cue if frame.group==0 else ""
		if "down" in game.hud.beats.kinds and game.hud.beats.visible:
			return "점은 쿵! 선은 꾹!"
		return (game.show_data().cue if game.studio_mode else game.shows[active_ch].cue) if game.hud.beats.visible or frame.group==0 else ""
	for i in range(game.play.window_start(ms), game.play.notes.size()):
		var n: Dictionary = game.play.notes[i]
		if n.at > ms:
			break
		if not n.demo and n.hit<0 and ms-n.at>n.window_ms and ms-n.at<420:
			return "아차!"
	return ""

func press(ms: int, id: int, up: bool, move := "tap") -> void:
	var events: Array[Dictionary] = game.play.tap(ms,id,up,move)
	var combo: int = game.play.live_result(ms).combo if not events.is_empty() and game.play.practice < 0 else 0
	game.sound.hear(events,combo)
	if game.stage.studio_cast.touch(ms,id,up):
		game.sound.lift_key()
	# 연습에서 시범 중에 누르면 고장으로 오해하지 않게 한 번만 알려 준다. 감점은 없다.
	if events.is_empty() and not up and game.play.practice>=0 and not game.play.continuous and game.hurried<0 and not game.play.is_responding(ms):
		game.hurried = ms
	if not events.is_empty():
		if game.encore.check_encore_damage(events, ms):
			return
		react(events,ms)
