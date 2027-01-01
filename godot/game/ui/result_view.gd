extends RefCounted

const Palette = preload("res://game/palette.gd")
const Catalog = preload("res://game/show_catalog.gd")
const Track = Catalog.Track
const Stars = preload("res://game/stars.gd")
const Goals = preload("res://game/goals.gd")
const ResultBoard = preload("res://game/result_board.gd")
const Round = preload("res://game/round.gd")
const Records = preload("res://game/records.gd")
const AirButton = preload("res://game/air_button.gd")
const Reveal = preload("res://game/ui/reveal.gd")
const Graph = preload("res://game/graph.gd")
const EditionArt = preload("res://game/ui/edition_art.gd")
const Cutoff = preload("res://game/cutoff.gd")
const Flop = preload("res://game/ui/flop.gd")
const FONT = Palette.FONT
const INK := Palette.INK
const PAPER := Palette.PAPER
const RED := Palette.RED    # 가장 중요한 단추 하나
const MIST := Palette.MIST   # 벽 위의 작은 글자와 아이콘
const EDGE := 36.0  # 방송 선택에서 로고, 제목, 별, 시작 단추가 시작하는 세로선
const PAD := 24.0   # 카드 안쪽 여백
const GAP := 12.0   # 버튼 사이 간격
const Tempo = preload("res://game/tempo.gd")
const Session = preload("res://game/session.gd")
const Mode = Session.Mode

# 손이 늘 같은 쪽으로 이만큼 치우치면 그만큼 시계를 옮기자고 권한다. 더 크게 어긋나면 박자 맞추기로 보낸다.
const LEAN := 25
const LEAN_HITS := 20
var lean := 0          # 이번 판에서 늦은(+) 정도(ms). 0이면 권하지 않는다.
var unlocked_track := -1
var leaned := false    # 이미 눌러서 맞췄는지

var game: BroadcastGame

func _init(owner: BroadcastGame) -> void:
	game = owner

# 다섯 편을 이어서 하면 화면과 결과 음악 모두 평균을 쓴다.
func average(key: String) -> float:
	var sum := 0.0
	for entry in game.scores:
		sum += entry[key]
	return sum/game.scores.size()

func accuracy() -> int:
	var sum := 0
	for item in game.scores:
		sum += Stars.accuracy(item)
	return roundi(sum/float(game.scores.size()))

func finish() -> void:
	if game.screen!=Mode.PLAY:
		return
	game.sound.stop()
	game.effects.clear()
	if not game.play.lessons.is_empty():
		game.clock.next_lesson()
		return
	if game.shorts.active:
		game.shorts.finish()
		return
	if game.editions.active:
		game.editions.finish()
		return
	if game.play.practice>=0:
		game.play.advance(game.play.end)
		game.screen = Mode.REVIEW
		game.refresh_ui()
		if game.play.result().hits==game.play.total and game.play.penalties.is_empty():
			game.sound.ending("fine")
		return
	if game.cherry_mode:
		game.cherry_view.finish()
		return
	game.result_details = false
	var r = game.play.result()
	var id := game.session.record_id(game.channel)
	var old_count := game.records.count()
	var old_best: float = game.records.best(id)
	var next := game.channel+1
	var open := game.records.unlocked(next)
	var view := game.editions
	if not game.encore_mode:
		view.sync(game.picked())
	var steps := view.max_speed()+int(view.hard_open())
	if game.encore_mode:
		if not game.play.watch:
			game.records.record_encore(game.encore.encore_bars,game.encore.encore_wave)
	else:
		game.Achievements.restrict_options(game)
		game.Achievements.take(game.records,game.play,r,game.coop_mode)
	if not game.encore_mode and not game.coop_mode:
		game.records.record(id,game.play,game.session.is_pro())
		if view.max_speed()+int(view.hard_open())>steps:
			view.glow = view.track
	r.bar_stats = game.play.bar_stats()
	var timing: Dictionary[String, Variant] = {}
	if not game.encore_mode:
		timing = game.play.timing_report()
	if OS.is_debug_build() and not game.play.watch and not game.encore_mode:
		r.timing = timing
		r.timing.channel = game.session.track(game.channel)
	game.show_finale = game.show_finale or (old_count<Catalog.REGULAR and game.records.count()==Catalog.REGULAR)
	game.scores.append(r)
	if game.remaining>0:
		game.remaining -= 1
		game.channel = next%Catalog.REGULAR
		game.clock.launch(game.play.watch)
		return
	if game.encore_mode:
		game.news = tr("NEWS_ENCORE_BEST").format({"n":int(game.records.best(Catalog.ENCORE,"bars"))})
	elif not game.play.watch and game.scores.size()==1 and (game.coop_mode or game.studio_mode or game.remix_mode or game.records.best(id)>=Records.ENDING):
		game.news = Graph.headline(game.show_data().short, r, r.bar_stats.worst_bar, game.coop_mode, r.bar_stats)
	elif game.remix_mode:
		game.news = tr("NEWS_REMIX_DONE").format({"pct":"%.1f"%r.rating})
	else:
		game.news = game.menu_view.goal(game.channel)
	unlocked_track = -1
	if not open and game.records.unlocked(next) and not game.play.watch and not game.coop_mode and game.scores.size()==1 and game.session.kind==Session.Kind.STANDARD:
		unlocked_track = next
	var usual := game.news
	if not game.play.watch and not game.coop_mode and not game.studio_mode and not game.remix_mode and game.scores.size()==1:
		if old_best<Records.ENDING and r.rating>=Records.ENDING:
			game.news = tr("NEWS_ENDING_OPEN").format({"name":game.shows[game.channel].short})
		elif old_best<Records.STICKER and r.rating>=Records.STICKER:
			game.news = tr("NEWS_STICKER_GOT").format({"name":game.shows[game.channel].short})
	# 누르긴 했는데 거의 안 맞거나, 맞힌 탭의 가운데가 정확 범위를 벗어나면 기기 지연일 수 있다.
	var middle = timing.get("median")
	game.offbeat = false
	if not game.coop_mode and not game.encore_mode and (r.hits*3<r.total and (r.hits+game.play.penalties.size())*2>=r.total or middle!=null and r.hits>=8 and absf(middle)>game.play.exact_ms):
		game.news = tr("NEWS_OFFBEAT")
		game.offbeat = not game.play.watch and game.scores.size()==1
	lean = 0
	leaned = false
	if not game.offbeat and not game.play.watch and not game.coop_mode and not game.encore_mode and game.scores.size()==1:
		lean = leaning(timing.offsets)
	if not game.offbeat and not game.encore_mode and not game.studio_mode and not game.remix_mode and not open and game.records.unlocked(next) and r.rating<Records.STICKER:
		game.news = tr("NEWS_SHOW_OPEN").format({"name":game.show_data(next).short})
	if not game.offbeat and not game.coop_mode and not game.play.watch and game.scores.size()==1 and old_best<Records.NEXT and r.rating>=Records.NEXT:
		match id:
			Track.MOCHI: game.news = tr("NEWS_MOCHI_OPEN")
			Track.GIMBAP: game.news = tr("NEWS_REMIX_OPEN")
			Track.REMIX: game.news = tr("NEWS_ENCORE_OPEN")
			_ when opened_desk(id)>=0: game.news = tr("NEWS_ROOM_OPEN").format({"name":game.show_data(opened_desk(id)).short})
	game.fresh = game.news if not game.offbeat and not game.play.watch and game.scores.size()==1 and game.news!=usual and game.news!=tr("NEWS_OFFBEAT") else ""
	if game.scores.size()>1:
		game.news = tr("NEWS_SERIES_DONE")
	if game.play.watch:
		game.news = tr("NEWS_TRY_IT") if game.records.unlocked(game.session.record_id(game.channel)) else game.menu_view.goal(game.picked())
	elif not game.coop_mode and game.records.save_error:
		game.news = tr("NEWS_SAVE_FAIL")
	var cutoff: Control = null
	if game.encore_mode and game.encore_failed:
		cutoff = game.sponsor.take_still()
		if not cutoff:
			cutoff = Cutoff.new()
			cutoff.setup(game)   # 결과를 그리기 전에 마지막 화면을 잡아 둔다.
	var fresh: Array[int] = []
	if not game.play.watch:
		if game.scores.size()==Catalog.REGULAR:
			var tenths := 0
			for score in game.scores:
				tenths += roundi(score.rating*10)
			game.PhotoBook.keep(game.records,"series",tenths/Catalog.REGULAR)
		if game.coop_mode or game.scores.size()==Catalog.REGULAR:
			game.records.save()
		fresh = game.photos.evaluate()
	game.sponsor.finished(not fresh.is_empty())
	game.screen = Mode.RESULT
	game.refresh_ui()
	if cutoff:
		game.add_child(cutoff)
		game.sound.cue("oops",-2.0)
	if not game.play.watch:
		var rating := average("rating")
		var fell: bool = game.play.fell_at>=0 and game.scores.size()==1
		var song := "doom" if game.encore_mode and game.encore_failed else "lose" if fell else ("perfect" if rating>=100 else "win" if rating>=Records.STICKER else ("fine" if rating>=Records.NEXT else "lose"))
		game.sound.ending(song)
		if not game.stage.reduced:
			game.hud.reveal = game.kit.put(Reveal.new(game,song,rating),Rect2(Vector2.ZERO,game.board.size))
	game.photos.notify(fresh)
	if not game.play.watch:
		# 시청률과 새 사진이 나타난 뒤에 충전 창을 띄운다.
		var delay := 0.85
		if game.hud.has("reveal"):
			delay += game.hud.reveal.stop/1000.0
			if game.hud.has("photo_toast"):
				delay += 3.0
		game.tickets.prompt_if_empty(delay)

func next_channel() -> void:
	var previous := game.channel
	if game.encore_mode:
		game.encore.start_encore()
		return
	if game.studio_mode:
		if not game.records.unlocked(game.session.record_id(game.channel)):
			game.menu_view.home(game.menu_view.available(game.picked()))
		else:
			game.menu_view.start_studio(false)
		return
	if game.remix_mode:
		if not game.records.unlocked(Track.REMIX):
			game.menu_view.home(Track.REMIX)
			game.settings_view.options()
			return
		game.menu_view.start_remix(false)
		return
	if game.play.watch:
		if not game.records.unlocked(game.channel):
			while game.channel>0 and not game.records.unlocked(game.channel):
				game.channel -= 1
			game.menu_view.home(game.channel)
			return
	elif game.channel==Track.GIMBAP and game.scores.size()==1 and game.records.unlocked(Track.REMIX):
		game.series = false
		game.menu_view.start_remix(false,true)
		return
	elif game.records.unlocked((game.channel+1)%Catalog.REGULAR):
		game.channel = (game.channel+1)%Catalog.REGULAR
	game.series = false
	if not game.begin(false,not game.play.watch) and game.screen!=Mode.HOME:
		game.channel = previous

func toggle_details() -> void:
	game.result_details = not game.result_details
	game.refresh_ui()

func detail_ui(card: Control, r: Dictionary) -> void:
	var kit := game.kit
	var heading := kit.words(tr("RESULT_RECORD_TITLE").format({"name":game.show_data().short}),PAD+4,40,26,INK,42,244)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	kit.button(tr("REVIEW_TO_RESULT"),Rect2(296,PAD,82,48),toggle_details)
	var art := EditionArt.new(game,game.picked(),"",r.rating>=Records.STICKER,r.rating<Records.NEXT)
	var score := kit.score_panel(kit.panel(Rect2(42,84,336,152),Palette.LIGHT,18,0),art,tr("RESULT_ACCURACY"),"%d%%"%accuracy())
	kit.row_text(score,tr("REVIEW_COUNT_EXACT").format({"n":int(r.exact)}),17)
	kit.words(tr("RESULT_HITS").format({"hits":int(r.hits), "total":int(r.total)}),248,28,18,INK,42,162)
	kit.panel(Rect2(209,253,2,18),Palette.SOFT,0,0)
	kit.words(tr("RESULT_BEST_COMBO").format({"n":r.longest}),248,28,18,INK,216,162)
	game.hud.graph = kit.put(Graph.new(),Rect2(42,286,336,140))
	game.hud.graph.setup(r.bar_stats,game.coop_mode)
	game.hud.graph.jump_practice.connect(game.review_view.practice)
	var y := 426+GAP
	if game.hud.graph.worst_bar>=0:
		kit.words(tr("RESULT_GRAPH_TIP"),y,26,15)
		y += 34
	var reward: bool = not game.remix_mode and not game.studio_mode and game.records.best(game.channel)>=Records.STICKER
	var width := 162 if reward and r.has("timing") else 336
	if reward:
		var caption := tr("RESULT_SEE_ENDING") if game.records.best(game.channel)>=Records.ENDING else tr("RESULT_SEE_STICKER")
		kit.button_icon(kit.button(caption,Rect2(42,y,width,50),album.bind(game.channel),Palette.GOLD,17),AirButton.Icon.STICKER)
	if r.has("timing"):
		game.hud.report = kit.button(tr("RESULT_REPORT"),Rect2(378-width,y,width,50),game.timing_view.show_timing.bind(0))
	if reward or r.has("timing"):
		y += 50
	kit.settle(card,y)

func open_news() -> void:
	game.screen = Mode.NEWS
	game.refresh_ui()

# 혼자 끝낸 방송이 50%에 못 미치면 실패도 웃긴 그림으로 남긴다.
func flopped() -> bool:
	return not game.play.watch and not game.encore_mode and game.scores.size()==1 and game.scores[0].rating<Records.NEXT

# 방금 깬 제작실 다음에 열려 있는 방. 없으면 -1이다.
func open_desk() -> int:
	var next := game.session.desk+1
	if not game.studio_mode or game.coop_mode or game.play.watch or game.scores.size()!=1 or flopped() or next>=Catalog.DESKS:
		return -1
	return next if game.records.unlocked(Catalog.record(Catalog.desk_track(next))) else -1

# 이 기록으로 열리는 다이얼의 다음 방. 없으면 -1이다.
func opened_desk(id: int) -> int:
	var next := game.session.desk+1
	if id<Catalog.FIRST_DESK or next>=Catalog.DESKS or Catalog.prerequisite(Catalog.record(Catalog.desk_track(next)))!=id:
		return -1
	return Catalog.desk_track(next)

func next_desk() -> void:
	game.menu_view.start_studio(false,open_desk(),true)

# 별 하나를 받은 방송과 자동 보기는 그림 대신 그 방송의 무대를 TV에 그대로 둔다.
func on_air() -> bool:
	return game.play.watch or not game.encore_mode and not game.coop_mode and game.scores.size()==1 and game.scores[0].rating>=Records.NEXT and game.scores[0].rating<Records.STICKER

# 결과에서 나가는 곳은 왼쪽 위 하나다. 기기의 뒤로 가기와 같은 경로를 쓴다.
func back_link(label: String, description := "") -> void:
	var kit := game.kit
	var y := kit.header_y()
	var back := kit.menu_link(label,Rect2(10,y,132,50),game.go_back,19)
	back.accessibility_name = description if description else label
	game.hud.back = back
	# 주아체에는 왼쪽 화살표가 없어 홈의 채널 화살표와 같은 방식으로 그린다.
	var inset := StyleBoxEmpty.new()
	inset.content_margin_left = 38
	back.alignment = HORIZONTAL_ALIGNMENT_LEFT
	for state in ["normal","hover","pressed","disabled"]:
		back.add_theme_stylebox_override(state,inset)
	back.draw.connect(func():
		var tip := Vector2(10,back.size.y/2)
		var ink := Palette.GOLD if back.button_pressed or back.is_hovered() else Palette.LIGHT
		back.draw_line(tip,tip+Vector2(18,0),ink,3,true)
		back.draw_polyline(PackedVector2Array([tip+Vector2(8,-8),tip,tip+Vector2(8,8)]),ink,3,true)
	)

func tv_header(at: Vector2, title: String, label: String, description := "") -> void:
	game.kit.tv_body(at,true)
	back_link(label,description)
	game.hud.heading = game.kit.words(title,game.kit.tv_heading_y(at.y),44,26,Palette.LIGHT,EDGE,420-2*EDGE)

func score_y(at: Vector2) -> float:
	return at.y+(game.marks.dial[1]-20)*420.0/game.marks.tv[0]+10

func action_y(at: Vector2) -> float:
	return at.y+game.marks.tv[1]*420.0/game.marks.tv[0]+game.kit.deck_gap()

func rating_score(middle: float, rating: float, crown: bool, caption: String) -> void:
	score_number(middle,str(floori(rating)),"%")
	game.kit.side_words(caption,middle-68,16,INK)
	var stars := Goals.new(Goals.earned(rating),crown)
	game.hud.stars = game.kit.put(stars,Rect2(0,middle-46,10,43))
	stars.size.x = stars.wide()
	stars.position.x = 420-EDGE-stars.size.x

func score_number(middle: float, figure: String, suffix: String) -> void:
	game.hud.score = game.kit.side_words(figure,middle-26,64,INK)
	game.hud.unit = game.kit.side_words(suffix,middle-14,30,INK)
	game.hud.unit.position.x = EDGE+FONT.get_string_size(figure,HORIZONTAL_ALIGNMENT_LEFT,-1,64).x+4

func footer_link(row: float, index: int, count: int, label: String, action: Callable) -> Button:
	var width := (420-2*EDGE)/count
	var rect := Rect2(EDGE+index*width,row+72,width,48)
	if index>0:
		game.kit.panel(Rect2(rect.position.x-1,row+88,2,16),Color(MIST,0.32),1,0)
	return game.kit.menu_link(label,rect,action)

func result_header(at: Vector2, many: bool, single: bool) -> void:
	var kit := game.kit
	var y := kit.header_y()
	var title: String = tr("RESULT_SERIES") if many else tr("ENCORE_TITLE") if game.encore_mode else game.show_data().title
	tv_header(at,title,tr("UI_CHANNELS"),tr("RESULT_BACK_A11Y"))
	if game.play.watch:
		return
	if game.session.is_pro() and not game.encore_mode:
		var crown := game.scores.all(func(item): return Stars.perfect(item))
		game.hud.pro = kit.pro_badge(254,y+13,crown)
	elif single and not game.coop_mode and not game.studio_mode and not game.remix_mode:
		game.menu_view.today_icon(Vector2(302,y),game.shorts.open.bind(game.channel==Track.PUDDING))
	game.hud.share = kit.air_button(AirButton.Icon.SHARE,354,open_news)
	game.hud.share.position.y = y
	game.hud.share.size = Vector2(50,50)

func result_ui() -> void:
	if game.result_details:
		detail_ui(game.kit.panel(Rect2(18,0,384,10),PAPER,26,0),game.scores.back())
		return
	var special := game.remix_mode or game.studio_mode
	var many := game.scores.size()>1
	var single: bool = not many and not game.play.watch and not game.encore_mode
	var rating := average("rating")
	var at := game.kit.tv_place()
	if on_air():
		game.stage.setup(game.stage.channel,game.play,false)
		game.stage.refresh(2900,game.play.result(2900))
	else:
		result_screen(game.hud.screen,rating)
	result_header(at,many,single)
	# 시청률과 별, 그 아래 한 줄. 묶음의 가운데가 방송 선택의 제목과 같은 높이다.
	var middle := score_y(at)
	if game.play.watch:
		game.kit.side_words(tr("RESULT_DEMO_OVER"),middle-26,42,INK)
	elif game.encore_mode:
		score_number(middle,str(game.encore.encore_bars),tr("RESULT_BARS"))
	else:
		rating_score(middle,rating,game.scores.all(func(item): return Stars.perfect(item)),tr("RESULT_AVERAGE") if many else tr("UI_RATING"))
	result_line(middle+34)
	if unlocked_track>=0 and not game.play.watch:
		var screen: Rect2 = game.hud.screen
		var peek := game.kit.button(tr("RESULT_PEEK").format({"name":game.show_data(unlocked_track).title}),Rect2(82,screen.end.y-58,256,48),game.menu_view.home.bind(unlocked_track),Palette.NIGHT,19)
		peek.accessibility_name = tr("RESULT_PEEK_A11Y").format({"name":game.show_data(unlocked_track).title})
		for state in ["font_color","font_hover_color","font_pressed_color"]:
			peek.add_theme_color_override(state,Palette.MINT)
		game.hud.peek = peek
		if game.hud.has("prize"):
			game.hud.prize.size = Vector2(162,162)
			game.hud.prize.position = screen.get_center()-Vector2(81,106)
	var row := action_y(at)
	# 이번 판이 50%에 못 미쳤으면 다음 편이 이미 열려 있어도 다시 도전을 먼저 권한다.
	var ahead: bool = not special and game.records.unlocked(Track.REMIX if game.channel==Track.GIMBAP else game.channel+1)
	var stuck: bool = not special and not game.play.watch and (flopped() or not ahead)
	var desk := open_desk()
	var action := tr("UI_RETRY") if stuck else tr("RESULT_NEXT")
	var cta_icon := AirButton.Icon.RETRY if stuck else AirButton.Icon.PLAY
	var go := retry if stuck else next_channel
	if special:
		action = tr("RESULT_ENCORE_RETRY") if game.encore_mode else tr("RESULT_ONE_MORE")
		go = retry
		cta_icon = AirButton.Icon.RETRY
	if desk>=0:
		action = tr("RESULT_NEXT")
		cta_icon = AirButton.Icon.PLAY
		go = next_desk
	elif game.remix_mode and single and game.fresh!="":
		# 리믹스로 새로 여는 것은 무한 앙코르뿐이다.
		action = tr("RESULT_ENCORE_TRY")
		cta_icon = AirButton.Icon.PLAY
		go = game.encore.start_encore.bind(true)
	var onward: bool = go==next_desk or go.get_method()==&"start_encore"
	if many or game.coop_mode and not special:
		action = tr("RESULT_ONE_MORE")
		cta_icon = AirButton.Icon.RETRY
		go = retry
	if game.play.watch:
		var playable := game.records.unlocked(game.session.record_id(game.channel))
		action = tr("RESULT_PLAY_MYSELF") if playable else (tr("RESULT_TO_SPECIAL") if game.remix_mode else tr("RESULT_TO_OPEN"))
		cta_icon = AirButton.Icon.PLAY if playable else AirButton.Icon.TV
		go = next_channel
	var destination := ""
	if go==next_desk:
		destination = game.show_data(Catalog.desk_track(desk)).short
	elif go==next_channel and not special and not game.play.watch:
		destination = tr("SHOW_REMIX_SHORT") if game.channel==Track.GIMBAP else game.shows[game.channel+1].short
	var target := game.editions.next_level(rating) if single and not game.coop_mode else []
	action_buttons(row,action,cta_icon,go,destination,target)
	var links := []
	if single and stuck and ahead and not game.coop_mode:
		links.append([tr("RESULT_NEXT"),Callable(),"onward"])
	elif game.play.watch or onward or single and not special and not stuck and not game.coop_mode:
		links.append([tr("RESULT_WATCH_AGAIN"),retry,""] if game.play.watch else [tr("RESULT_REPLAY"),Callable(),"replay"])
	if single:
		links.append([tr("MENU_DEMO"),watch_demo,"watch"])
		links.append([tr("RESULT_DETAILS"),toggle_details,"details"])
	var has_album: bool = game.records.count()>0 or not game.records.special_endings().is_empty()
	if not game.play.watch and not game.encore_mode and has_album and not onward and (special or many):
		links.append([tr("RESULT_ALBUM"),album.bind(-1),"album"])
	if many and game.scores.back().has("timing"):
		links.append([tr("RESULT_REPORT"),game.timing_view.show_timing.bind(0),"report"])
	for i in links.size():
		var link := footer_link(row,i,links.size(),links[i][0],links[i][1])
		if links[i][2]=="replay":
			game.tickets.replay_link(link,retry)
			game.hud.replay = link
		elif links[i][2]=="onward":
			game.hud.onward = game.tickets.guard(link,next_channel)
		elif links[i][2]!="":
			game.hud[links[i][2]] = link

	if single and not game.coop_mode:
		var replaced := [game.hud.primary]
		for key in ["level_up","guide_retry"]:
			if game.hud.has(key):
				replaced.append(game.hud[key])
		var group: int = maxi(0,game.scores.back().bar_stats.worst_bar)
		if game.hud.has("guide_retry") and not game.records.save_error:
			game.hud.watch_free = line_link(tr("RESULT_DEMO_FIRST"),middle+34,watch_demo)
		game.tickets.offer_practice(Rect2(EDGE,row,348,64),group,replaced)

func action_buttons(y: float, action: String, icon: AirButton.Icon, go: Callable, destination: String, target: Array) -> void:
	var rect := Rect2(EDGE,y,420-2*EDGE,64)
	var split := not target.is_empty()
	if split:
		rect.size.x = (rect.size.x-GAP)/2
	elif destination:
		action += "  ·  "+destination
	if go==retry:
		var primary := game.kit.button(action,rect,Callable(),RED,22 if split else 24)
		game.hud.primary = primary
		game.tickets.attach(primary,retry)
	else:
		var caption := game.sponsor.caption(action)
		var px := (22 if caption==action else 17) if split else 24
		var primary := game.kit.button(caption,rect,Callable(),RED,px)
		game.hud.primary = primary
		if icon==AirButton.Icon.TV:
			game.kit.button_icon(primary,icon)
			primary.pressed.connect(go)
		else:
			game.tickets.attach(primary,game.sponsor.leave.bind(go),icon,destination if split else "")
	if not split:
		return
	rect.position.x += rect.size.x+GAP
	var level := tr("RESULT_HARD_TRY") if target[0] else tr("RESULT_SPEED_TRY")
	game.hud.level_up = game.kit.button(level,rect,Callable(),Palette.DUSK,21)
	var detail := game.editions.level_label(target)
	if not target[0]:
		detail = "%d BPM"%game.editions.bpm(target[1])
	elif not game.studio_mode and not game.remix_mode:
		detail = tr("RESULT_HARD_NAME").format({"name":game.show_data().short})
	game.tickets.attach(game.hud.level_up,game.editions.level_up.bind(target),AirButton.Icon.PLAY,detail)

# TV 속 그림. 성적표, 스티커, 대참사 가운데 하나다.
func result_screen(rect: Rect2, rating: float) -> void:
	var back = game.kit.put(ColorRect.new(),rect.grow(6))
	back.color = Color(game.show_data().get("base","#ffedc9"))
	if game.scores.size()>1 or game.coop_mode:
		back.color = Color(game.shows[3].base)
		game.hud.board = game.kit.put(ResultBoard.new(),rect)
		if game.coop_mode and game.scores.size()==1:
			game.hud.board.duo = game.scores[0].bar_stats
		else:
			for i in game.scores.size():
				game.hud.board.rows.append([game.shows[(game.channel+1+i)%Catalog.REGULAR].short,game.scores[i].rating])
		return
	var center := rect.get_center()
	if flopped():
		back.color = PAPER
		game.hud.flop = game.kit.put(Flop.new(),Rect2(center-Vector2(168,92),Vector2(336,184)))
		game.hud.prize = game.hud.flop
		game.hud.flop.setup(game.kit.reward_art(Catalog.art(game.picked(),false),false),game.picked())
		return
	var spot := Rect2(center-Vector2(103,103),Vector2(206,206))
	if (game.remix_mode or game.studio_mode) and rating>=Records.ENDING and not game.encore_mode:
		# 특별 엔딩은 네모난 장면 그림이라 TV를 가득 채우고 위아래만 자른다.
		var scene = game.kit.picture(Catalog.art(game.picked(),true),rect.grow(6),true)
		var cut: float = scene.texture.region.size.x*scene.size.y/scene.size.x
		game.hud.prize = scene
		game.hud.scene = true   # TV를 가득 채운 그림은 흔들면 가장자리가 드러난다.
		scene.texture.region = Rect2(scene.texture.region.position+Vector2(0,(scene.texture.region.size.y-cut)*0.35),Vector2(scene.texture.region.size.x,cut))
	else:
		game.hud.prize = game.kit.picture(Catalog.art(game.picked(),false),spot)

# 누른 박과 뗀 박을 나눠 재고, 누른 박만 쓴다. 들쭉날쭉하면 기기 탓이 아니므로 권하지 않는다.
func leaning(offsets: Array) -> int:
	# 긋는 손은 움직이기 시작한 뒤에 세므로 탭 박자의 기준으로 쓰지 않는다.
	if game.play_hud.strokes.room(game.picked()):
		return 0
	var presses := []
	var played: Array = game.play.notes.filter(func(n): return not n.demo and n.at>=game.play.start)
	for i in offsets.size():
		if offsets[i]!=null and played[i].kind!="up" and not game.play_hud.strokes.room(played[i].get("ch",-1)):
			presses.append(offsets[i])
	var middle := Tempo.middle(presses)
	var spread := Tempo.middle(presses.map(func(e): return absf(e-middle)))
	if presses.size()<LEAN_HITS or absf(middle)<LEAN or spread>Tempo.STEADY:
		return 0
	var goal := clampi(game.shift+roundi(middle),Tempo.LOW,Tempo.HIGH)
	return goal-game.shift

# 한 번 누르면 다음 판부터 내 손에 맞춘다. 다시 누르면 되돌린다.
func straighten() -> void:
	game.set_shift(game.shift+(-lean if leaned else lean))
	leaned = not leaned
	game.refresh_ui()

# 결과에서 읽을 한 줄. 할 일이 있으면 눌러서 바로 간다.
func result_line(y: float) -> void:
	if game.offbeat:
		game.hud.tune = line_link(tr("RESULT_TUNE"),y,game.settings_view.tune.bind("result"))
	elif lean:
		var said := tr("RESULT_LEAN").format({"sec":"%.2f"%(absf(lean)/1000), "side":tr("RESULT_LEAN_LATE" if lean>0 else "RESULT_LEAN_EARLY")})
		game.hud.lean = line_link(tr("RESULT_LEANED") if leaned else said,y,straighten)
	elif not game.play.watch and not game.encore_mode and not game.session.is_pro() and not game.easy_timing and average("rating")<Records.NEXT:
		var link := line_link(tr("RESULT_EASY_RETRY"),y,Callable())
		game.tickets.guard(link,retry_eased)
		game.hud.guide_retry = link
		# 같은 줄에 교대 승부나 기록 저장 경고도 남긴다.
		if game.coop_mode and game.scores.size()==1 or not game.coop_mode and game.records.save_error:
			var label := next_goal() if game.coop_mode else tr("RESULT_SAVE_FAIL")
			var width := ceilf(FONT.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x)
			game.hud.line = game.kit.side_words(label,y,17,INK)
			game.hud.line.size.x = width
			link.add_theme_font_size_override("font_size",17)
			link.position.x += width+GAP
			link.size.x = 420-EDGE-link.position.x
	elif flopped() and game.clock.eased() and not game.coop_mode and not game.records.save_error:
		# 넉넉히 봐줘도 막혔으면 치는 모습을 먼저 보여 준다. 끝나면 '직접 하기'로 이어진다.
		game.hud.demo = line_link(tr("RESULT_DEMO_FIRST"),y,game.begin.bind(true))
	elif game.show_finale and not game.play.watch:
		game.hud.finale = line_link(tr("RESULT_FINALE"),y,album.bind(Catalog.GROUP_PHOTO))
	else:
		var said := next_goal()
		if game.fresh!="" and said==game.fresh:
			# 새로 얻은 것이 있을 때만 형광펜을 긋는다.
			var wide := FONT.get_string_size(said,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x
			game.hud.tape = game.kit.panel(Rect2(EDGE-8,y-2,wide+16,15),Palette.GOLD,5,0)
		game.hud.line = game.kit.side_words(said,y,20,INK)
		game.hud.line.size.x = 420-2*EDGE

func line_link(value: String, y: float, action: Callable) -> Button:
	var link = game.kit.menu_link(value,Rect2(EDGE,y-24,420-2*EDGE,48),action,20)
	link.alignment = HORIZONTAL_ALIGNMENT_LEFT
	for state in ["font_color","font_pressed_color","font_hover_color"]:
		link.add_theme_color_override(state,INK)
	return link

func next_goal() -> String:
	if game.play.watch:
		return tr("RESULT_TRY_IT") if game.records.unlocked(game.session.record_id(game.channel)) else game.news
	if game.encore_mode or (not game.coop_mode and game.records.save_error):
		return game.news
	if game.scores.size()>1:
		return tr("RESULT_SERIES_DONE")
	var r = game.scores[0]
	if game.coop_mode:
		var difference: int = ResultBoard.rate(r.bar_stats,1)-ResultBoard.rate(r.bar_stats,2)
		return tr("RESULT_DUO_TIE") if difference==0 else tr("RESULT_DUO_WIN").format({"player":int(1 if difference>0 else 2)})
	if game.fresh!="":
		return game.fresh
	if game.play.fell_at>=0:
		return tr("RESULT_FELL")
	for mark in [Records.NEXT,Records.STICKER,Records.ENDING]:
		if r.rating>=mark:
			continue
		# 헛친 수는 그대로라고 보고 센다. 남은 박을 다 맞혀도 모자라면 횟수를 말하지 않는다.
		var need: int = ceili(mark*r.tries/100.0)-r.hits
		if need<1 or r.hits+need>r.total:
			return tr("RESULT_MARK_STAR").format({"pct":int(mark)})
		var opens: bool = mark==Records.NEXT and not game.remix_mode and not game.studio_mode and game.channel<Track.GIMBAP and not game.records.unlocked(game.channel+1)
		return tr_n("RESULT_MORE_OPEN","RESULT_MORE_OPEN",int(need)).format({"n":int(need), "name":game.shows[game.channel+1].short}) if opens else tr_n("RESULT_MORE_STAR","RESULT_MORE_STAR",int(need)).format({"n":int(need)})
	if Stars.perfect(r):
		return tr("REVIEW_TIP_PERFECT")
	return tr_n("RESULT_MORE_CROWN","RESULT_MORE_CROWN",int(r.total-r.exact)).format({"n":int(r.total-r.exact)}) if r.tries==r.total else tr("RESULT_CROWN_CLEAN")

# 설정의 박자 판정을 '넉넉히'로 바꾼다. 설정과 일시정지에서 되돌릴 수 있다.
func retry_eased() -> void:
	var previous := game.easy_timing
	game.easy_timing = true
	retry()
	if game.screen==Mode.PLAY:
		game.settings_view.set_timing(1)
	else:
		game.easy_timing = previous

func watch_demo() -> void:
	game.series = false
	game.begin(true)

func retry() -> void:
	if game.encore_mode:
		game.encore.start_encore()
		return
	var previous := game.channel
	if game.scores.size()>1:
		game.channel = (game.channel+1)%Catalog.REGULAR
	if not game.begin(game.play.watch) and game.screen!=Mode.HOME:
		game.channel = previous

func album(index: int) -> void:
	if game.screen!=Mode.ALBUM:
		game.album_return = game.screen
	game.screen = Mode.ALBUM
	game.photos.active = false
	game.selected = index
	game.refresh_ui()

func close_album() -> void:
	game.screen = game.album_return
	game.refresh_ui()

func album_ui() -> void:
	preload("res://game/album.gd").render(game)
