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
const Cutoff = preload("res://game/cutoff.gd")
const Flop = preload("res://game/ui/flop.gd")
const TV = preload("res://art/tv/tv.png")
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
	var next := (game.channel+1)%Catalog.REGULAR
	var open := game.records.unlocked(next)
	var view := game.editions
	if not game.encore_mode:
		view.sync(game.picked())
	var steps := view.max_speed()+int(view.hard_open())
	if game.encore_mode:
		game.records.record_encore(game.encore.encore_bars,game.encore.encore_wave)
	elif not game.coop_mode:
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
		game.channel = next
		game.clock.launch(game.play.watch)
		return
	if game.encore_mode:
		game.news = "내 최고 기록  %d구간"%int(game.records.best(Catalog.ENCORE,"bars"))
	elif not game.play.watch and game.scores.size()==1 and (game.coop_mode or game.studio_mode or game.remix_mode or game.records.best(id)>=Records.ENDING):
		game.news = Graph.headline(game.show_data().short, r, r.bar_stats.worst_bar, game.coop_mode, r.bar_stats)
	elif game.remix_mode:
		game.news = "특집 리믹스 완료! 시청률 %.1f%%"%r.rating
	else:
		game.news = game.menu_view.goal(game.channel)
	var usual := game.news
	if not game.play.watch and not game.coop_mode and not game.studio_mode and not game.remix_mode and game.scores.size()==1:
		if old_best<Records.ENDING and r.rating>=Records.ENDING:
			game.news = "%s 특별 엔딩을 열었어요!"%game.shows[game.channel].short
		elif old_best<Records.STICKER and r.rating>=Records.STICKER:
			game.news = "%s 스티커를 받았어요!"%game.shows[game.channel].short
	# 누르긴 했는데 거의 안 맞거나, 맞힌 탭의 가운데가 정확 범위를 벗어나면 기기 지연일 수 있다.
	var middle = timing.get("median")
	game.offbeat = false
	if not game.coop_mode and not game.encore_mode and (r.hits*3<r.total and (r.hits+game.play.penalties.size())*2>=r.total or middle!=null and r.hits>=8 and absf(middle)>game.play.exact_ms):
		game.news = "박자가 계속 어긋나면 소리에 맞춰 보세요"
		game.offbeat = not game.play.watch and game.scores.size()==1
	lean = 0
	leaned = false
	if not game.offbeat and not game.play.watch and not game.coop_mode and not game.encore_mode and game.scores.size()==1:
		lean = leaning(timing.offsets)
	if not game.offbeat and not game.encore_mode and not game.studio_mode and not game.remix_mode and not open and game.records.unlocked(next) and r.rating<Records.STICKER:
		game.news = "%s 편이 열렸어요!"%game.shows[next].short
	if not game.offbeat and not game.coop_mode and not game.play.watch and game.scores.size()==1 and old_best<Records.NEXT and r.rating>=Records.NEXT:
		match id:
			Track.MOCHI: game.news = "펭귄 편과 예능 제작실이 열렸어요!"
			Track.GIMBAP: game.news = "특집 리믹스가 열렸어요!"
			Track.REMIX: game.news = "무한 앙코르가 열렸어요!"
			_ when id >= Catalog.FIRST_DESK and id+1 < Catalog.ROWS: game.news = "%s 방이 열렸어요!"%game.show_data(Catalog.source_track(id+1)).short
	game.fresh = game.news if not game.offbeat and not game.play.watch and game.scores.size()==1 and game.news!=usual and not game.news.contains("소리에 맞춰") else ""
	if game.scores.size()>1:
		game.news = "다섯 편의 방송을 마쳤어요!"
	if game.play.watch:
		game.news = "이번엔 직접 따라 해 볼까요?" if game.records.unlocked(game.session.record_id(game.channel)) else game.menu_view.goal(game.picked())
	elif not game.coop_mode and game.records.save_error:
		game.news = "저장 실패 · 설정에서 기록을 백업해 주세요"
	var cutoff: Control = null
	if game.encore_mode and game.encore_failed:
		cutoff = game.sponsor.take_still()
		if not cutoff:
			cutoff = Cutoff.new()
			cutoff.setup(game)   # 결과를 그리기 전에 마지막 화면을 잡아 둔다.
	game.sponsor.finished()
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

func next_channel() -> void:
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
		game.menu_view.start_remix()
		return
	elif game.records.unlocked((game.channel+1)%Catalog.REGULAR):
		game.channel = (game.channel+1)%Catalog.REGULAR
	game.series = false
	game.begin(false)

func toggle_details() -> void:
	game.result_details = not game.result_details
	game.refresh_ui()

func detail_ui(card: Control, r: Dictionary) -> void:
	game.kit.words("방송 기록",PAD,42,29)
	game.kit.words("딱 맞춘 비율 %d%%   ·   최대 %d콤보"%[accuracy(),r.longest],80,36,22)
	game.kit.words("성공 %d / %d회    정확 %d회"%[r.hits,r.total,r.exact],120,28,18)
	game.hud.graph = game.kit.put(Graph.new(),Rect2(42,166,336,124))
	game.hud.graph.setup(r.bar_stats,game.coop_mode)
	game.hud.graph.jump_practice.connect(game.review_view.practice)
	var y := 304
	if game.hud.graph.worst_bar>=0:
		game.kit.words("그래프에서 연습할 구간을 눌러요",y,28,16)
		y += 40
	if not game.remix_mode and not game.studio_mode and game.records.best(game.channel)>=Records.STICKER:
		var caption := "특별 엔딩 보기" if game.records.best(game.channel)>=Records.ENDING else "스티커 보기"
		game.kit.button_icon(game.kit.button(caption,Rect2(42,y,336,50),album.bind(game.channel)),AirButton.Icon.STICKER)
		y += 50+GAP
	if r.has("timing"):
		game.hud.report = game.kit.button("박자 리포트",Rect2(42,y,336,50),game.timing_view.show_timing.bind(0))
		y += 50+GAP
	game.kit.button("결과로",Rect2(42,y,336,54),toggle_details,RED,20)
	game.kit.settle(card,y+54)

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

func next_desk() -> void:
	game.menu_view.start_studio(false,open_desk())

# 별 하나를 받은 방송과 자동 보기는 그림 대신 그 방송의 무대를 TV에 그대로 둔다.
func on_air() -> bool:
	return game.play.watch or not game.encore_mode and not game.coop_mode and game.scores.size()==1 and game.scores[0].rating>=Records.NEXT and game.scores[0].rating<Records.STICKER

func result_ui() -> void:
	if game.result_details:
		detail_ui(game.kit.panel(Rect2(18,0,384,10),PAPER,26,3),game.scores.back())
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
	game.kit.tv_body(at)
	game.kit.side_words("다섯 편 연속 방송" if many else "무한 앙코르" if game.encore_mode else game.show_data().title,31,18,MIST).size.x = 290
	if not game.play.watch:
		if game.session.is_pro() and not game.encore_mode:
			var crown := game.scores.all(func(item): return Stars.perfect(item))
			game.hud.pro = game.kit.pro_badge(248,19,crown)
		game.hud.share = game.kit.air_button(AirButton.Icon.SHARE,347,open_news)
		game.hud.share.position.y = 5
		game.hud.share.size = Vector2(52,52)
	# 시청률과 별, 그 아래 한 줄. 묶음의 가운데가 방송 선택의 제목과 같은 높이다.
	var middle: float = at.y+(game.marks.dial[1]-20)*420.0/game.marks.tv[0]+10
	if game.play.watch:
		game.kit.side_words("시범 끝!",middle-26,42,INK)
	else:
		var figure := str(game.encore.encore_bars if game.encore_mode else floori(rating))
		var big := game.kit.side_words(figure,middle-26,64,INK)
		var unit := game.kit.side_words("구간" if game.encore_mode else "%",middle-14,30,INK)
		unit.position.x = EDGE+FONT.get_string_size(figure,HORIZONTAL_ALIGNMENT_LEFT,-1,64).x+4
		game.hud.score = big
		game.hud.unit = unit
		if many:
			game.kit.side_words("평균 시청률",middle-68,16,Color("7a5a48"))
		if not game.encore_mode:
			game.hud.stars = game.kit.put(Goals.new(Goals.earned(rating),game.scores.all(func(item): return Stars.perfect(item))),Rect2(0,middle-46,10,43))
			game.hud.stars.size.x = game.hud.stars.wide()
			game.hud.stars.position.x = 420-EDGE-game.hud.stars.size.x
	result_line(middle+34)
	var row: float = at.y+game.marks.tv[1]*420.0/game.marks.tv[0]+24
	# 이번 판이 50%에 못 미쳤으면 다음 편이 이미 열려 있어도 다시 도전을 먼저 권한다.
	var ahead: bool = not special and game.records.unlocked(Track.REMIX if game.channel==Track.GIMBAP else game.channel+1)
	var stuck: bool = not special and not game.play.watch and (flopped() or not ahead)
	var desk := open_desk()
	var action := "다시 도전" if stuck else "다음 방송"
	var cta_icon := AirButton.Icon.RETRY if stuck else AirButton.Icon.PLAY
	var go := retry if stuck else next_channel
	if special:
		action = "앙코르 재도전" if game.encore_mode else "한 번 더!"
		cta_icon = AirButton.Icon.RETRY
	if desk>=0:
		action = "다음 방송"
		cta_icon = AirButton.Icon.PLAY
		go = next_desk
	elif game.remix_mode and single and game.fresh!="":
		# 리믹스로 새로 여는 것은 무한 앙코르뿐이다.
		action = "무한 앙코르 도전"
		cta_icon = AirButton.Icon.PLAY
		go = game.encore.start_encore
	var onward: bool = go==next_desk or go==game.encore.start_encore
	if many or game.coop_mode and not special:
		action = "한 번 더!"
		cta_icon = AirButton.Icon.RETRY
		go = retry
	if game.play.watch:
		var playable := game.records.unlocked(game.session.record_id(game.channel))
		action = "직접 하기" if playable else ("특집 메뉴로" if game.remix_mode else "열린 방송으로")
		cta_icon = AirButton.Icon.PLAY if playable else AirButton.Icon.TV
		go = next_channel
	var destination := ""
	if go==next_desk:
		destination = game.show_data(Catalog.desk_track(desk)).short
	elif go==next_channel and not special and not game.play.watch:
		destination = "리믹스" if game.channel==Track.GIMBAP else game.shows[game.channel+1].short
	var target := game.editions.next_level(rating) if single and not game.coop_mode else []
	action_buttons(row,action,cta_icon,go,destination,target)
	var links := []
	if single and stuck and ahead and not game.coop_mode:
		links.append(["다음 방송",next_channel,"onward"])
	elif game.play.watch or onward or single and not special and not stuck and not game.coop_mode:
		links.append(["다시 보기" if game.play.watch else "다시 하기",retry,""])
	if single:
		links.append(["기록 보기",toggle_details,"details"])
	var has_album: bool = game.records.count()>0 or not game.records.special_endings().is_empty()
	if not game.play.watch and not game.encore_mode and has_album and not onward and (special or many):
		links.append(["기념 앨범",album.bind(-1),"album"])
	if many and game.scores.back().has("timing"):
		links.append(["박자 리포트",game.timing_view.show_timing.bind(0),"report"])
	links.append(["방송 선택",game.menu_view.home.bind(game.picked()),""])
	var gap := 140.0 if links.size()==2 else 116.0
	for i in links.size():
		var link := game.kit.small_link(links[i][0],Rect2(210+(i-(links.size()-1)/2.0)*gap-48,row+68,96,48),links[i][1])
		if links[i][2]!="":
			game.hud[links[i][2]] = link

func action_buttons(y: float, action: String, icon: AirButton.Icon, go: Callable, destination: String, target: Array) -> void:
	var rect := Rect2(EDGE,y,420-2*EDGE,64)
	var leave := game.sponsor.leave.bind(go)
	if target.is_empty():
		if destination:
			action += "  ·  "+destination
		game.kit.button_icon(game.kit.button(game.sponsor.caption(action),rect,leave,RED,24),icon)
		return
	rect.size.x = (rect.size.x-GAP)/2
	var caption := game.sponsor.caption(action)
	var primary := game.kit.button(caption,rect,leave,RED,22 if caption==action else 17)
	if destination:
		game.kit.button_note(primary,destination)
	rect.position.x += rect.size.x+GAP
	game.hud.level_up = game.kit.button("레벨업",rect,game.editions.level_up.bind(target),Palette.GOLD,22)
	game.kit.button_note(game.hud.level_up,game.editions.level_label(target))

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
		game.hud.flop.setup(game.kit.reward_art(Catalog.art(game.picked(),false),false))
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
	var presses := []
	var played: Array = game.play.notes.filter(func(n): return not n.demo and n.at>=game.play.start)
	for i in offsets.size():
		if offsets[i]!=null and played[i].kind!="up":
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
		game.hud.tune = line_link("박자가 밀리나요? 맞추러 가기  >",y,game.settings_view.tune.bind("result"))
	elif lean:
		var said := "%.2f초 %s 쳐요 · 내 손에 맞추기  >"%[absf(lean)/1000,"늦게" if lean>0 else "빨리"]
		game.hud.lean = line_link("맞췄어요! 다음 판부터예요 · 되돌리기  >" if leaned else said,y,straighten)
	elif not game.play.watch and not game.encore_mode and not game.session.is_pro() and not game.guide and average("rating")<Records.NEXT:
		var link := line_link("박자 점 켜고 다시 하기 >",y,retry_with_guide)
		game.hud.guide_retry = link
		# 같은 줄에 교대 승부나 기록 저장 경고도 남긴다.
		if game.coop_mode and game.scores.size()==1 or not game.coop_mode and game.records.save_error:
			var label := next_goal() if game.coop_mode else "기록 저장 실패"
			var width := ceilf(FONT.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x)
			game.hud.line = game.kit.side_words(label,y,17,INK)
			game.hud.line.size.x = width
			link.add_theme_font_size_override("font_size",17)
			link.position.x += width+GAP
			link.size.x = 420-EDGE-link.position.x
	elif game.show_finale and not game.play.watch:
		game.hud.finale = line_link("단체 사진이 열렸어요! 보러 가기  >",y,album.bind(Catalog.GROUP_PHOTO))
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
		return "이번엔 직접 해 볼까요?" if game.records.unlocked(game.session.record_id(game.channel)) else game.news
	if game.encore_mode or (not game.coop_mode and game.records.save_error):
		return game.news
	if game.scores.size()>1:
		return "다섯 편을 모두 마쳤어요!"
	var r = game.scores[0]
	if game.coop_mode:
		var difference: int = ResultBoard.rate(r.bar_stats,1)-ResultBoard.rate(r.bar_stats,2)
		return "막상막하예요!" if difference==0 else "%dP가 앞섰어요!"%(1 if difference>0 else 2)
	if game.fresh!="":
		return game.fresh
	if game.play.fell_at>=0:
		return "목숨이 다 됐어요. 조금 더!"
	for mark in [Records.NEXT,Records.STICKER,Records.ENDING]:
		if r.rating>=mark:
			continue
		# 헛친 수는 그대로라고 보고 센다. 남은 박을 다 맞혀도 모자라면 횟수를 말하지 않는다.
		var need: int = ceili(mark*r.tries/100.0)-r.hits
		if need<1 or r.hits+need>r.total:
			return "시청률 %d%%에 별 하나 더!"%mark
		var opens: bool = mark==Records.NEXT and not game.remix_mode and not game.studio_mode and game.channel<Track.GIMBAP and not game.records.unlocked(game.channel+1)
		return "%d번 더 맞히면 %s 편이 열려요"%[need,game.shows[game.channel+1].short] if opens else "%d번 더 맞히면 별 하나 더!"%need
	if Stars.perfect(r):
		return "모든 박자가 딱 맞았어요!"
	return "%d번만 더 딱 맞추면 왕관!"%(r.total-r.exact) if r.tries==r.total else "헛치지 않고 모두 딱 맞추면 왕관!"

func retry_with_guide() -> void:
	game.guide = true
	game.settings_view.save_settings()
	retry()

func retry() -> void:
	if game.encore_mode:
		game.encore.start_encore()
		return
	if game.scores.size()>1:
		game.channel = (game.channel+1)%Catalog.REGULAR
	game.begin(game.play.watch)

func album(index: int) -> void:
	if game.screen!=Mode.ALBUM:
		game.album_return = game.screen
	game.screen = Mode.ALBUM
	game.selected = index
	game.refresh_ui()

func close_album() -> void:
	game.screen = game.album_return
	game.refresh_ui()

func album_ui() -> void:
	preload("res://game/album.gd").render(game)
