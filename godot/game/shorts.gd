extends RefCounted

# 마지막 네 구간씩만 잇는 체리 특집. 정규 채보와 음원을 같은 시각에서 시작한다.
const Session = preload("res://game/session.gd")
const Track = preload("res://game/show_catalog.gd").Track
const Goals = preload("res://game/goals.gd")
const Book = preload("res://game/shorts_book.gd")
const View = preload("res://game/ui/shorts_view.gd")
const BONUS := 7
const UNLOCK := 14
const SHOWS := [
	[Track.PUDDING],
	[Track.OFFICE,Track.PENGUIN],
	[Track.PENGUIN,Track.GIMBAP],
	[Track.GIMBAP,Track.MOCHI],
	[Track.MOCHI,Track.OFFICE],
	[Track.PUDDING,Track.GIMBAP,Track.PENGUIN],
	[Track.OFFICE,Track.PENGUIN,Track.PUDDING],
	[Track.PUDDING,Track.OFFICE,Track.MOCHI,Track.PENGUIN,Track.GIMBAP]
]
const TITLES := ["SHORT_TITLE_1","SHORT_TITLE_2","SHORT_TITLE_3","SHORT_TITLE_4","SHORT_TITLE_5","SHORT_TITLE_6","SHORT_TITLE_7","SHORT_TITLE_8"]
const HOOKS := ["SHORT_HOOK_1","SHORT_HOOK_2","SHORT_HOOK_3","SHORT_HOOK_4","SHORT_HOOK_5","SHORT_HOOK_6","SHORT_HOOK_7","SHORT_HOOK_8"]
const GOOD := ["","SHORT_GOOD_2","SHORT_GOOD_3","SHORT_GOOD_4","SHORT_GOOD_5","SHORT_GOOD_6","SHORT_GOOD_7","SHORT_GOOD_8"]
const OOPS := ["","SHORT_OOPS_2","SHORT_OOPS_3","SHORT_OOPS_4","SHORT_OOPS_5","SHORT_OOPS_6","SHORT_OOPS_7","SHORT_OOPS_8"]
const TIPS := ["SHORT_TIP_PUDDING","SHORT_TIP_BASEBALL","SHORT_TIP_MOCHI","SHORT_TIP_PENGUIN","SHORT_TIP_GIMBAP"]
const ARRIVALS := ["SHORT_HOOK_2","SHORT_ARRIVAL_1","SHORT_ARRIVAL_2","SHORT_ARRIVAL_3"]
const CHERRY := ["","CHERRY_LAND_1","CHERRY_LAND_2","CHERRY_LAND_3"]

var game: BroadcastGame
var active := false
var origin := 0
var episode := 0
var today := 0
var date := 0
var results: Array[Dictionary] = []
var finished := false
var personal_best := false
var unlocked := false
var stamped := false
var score := 0
var landing := 0

func _init(owner: BroadcastGame) -> void:
	game = owner

func open(first := false) -> void:
	origin = game.channel
	game.sound.stop()
	game.effects.clear()
	refresh_day()
	select(0 if first or stars()==0 or missing(today)>=0 else today)

func refresh_day() -> void:
	var now := Time.get_date_dict_from_system()
	today = (int(now.weekday)+6)%7
	date = int(now.year)*10000+int(now.month)*100+int(now.day)

func select(index: int) -> void:
	if index<0 or index>BONUS or (index==BONUS and stars()<UNLOCK):
		return
	episode = index
	finished = false
	active = false
	game.screen = Session.Mode.SHORTS
	game.refresh_ui()

func close() -> void:
	active = false
	game.menu_view.home(origin)

func back() -> void:
	if finished:
		select(episode)
	else:
		close()

func missing(index: int) -> int:
	var delivery := game.menu_view.downloads
	if delivery:
		for id in SHOWS[index]:
			if delivery.missing(id):
				return id
	return -1

func start(warmup := false) -> void:
	var absent := missing(episode)
	if absent>=0:
		game.menu_view.home(absent)
		return
	if not game.tickets.spend():
		return
	refresh_day()
	results.clear()
	landing = 0
	finished = false
	active = true
	game.encore_speed = 1.0
	launch(warmup)

func launch(warmup := false) -> void:
	game.channel = SHOWS[episode][results.size()]
	game.clock.launch(false,-1,warmup)

func label() -> String:
	return "%s  ·  %d / %d"%[game.shows[game.channel].short,results.size()+1,SHOWS[episode].size()]

func cut_title() -> String:
	if game.channel==Track.PUDDING:
		return tr(CHERRY[game.play.cherry_landing()])
	return tr("SHORT_CUT_GREAT") if game.play.live_result(-1).rating>=90 else tr("SHORT_CUT_NEXT") if results.size()+1<SHOWS[episode].size() else tr("SHORT_CUT_END")

func best(i: int) -> int:
	return Book.read(game.records,i)

func stars() -> int:
	var count := 0
	for i in BONUS:
		count += Goals.earned(best(i)/10.0)
	return count

func finish() -> void:
	var play := game.play
	play.advance(play.end)
	results.append(play.result())
	if game.channel==Track.PUDDING:
		landing = play.cherry_landing()
	if results.size()<SHOWS[episode].size():
		launch()
		return
	# 장면당 같은 비중. 짧은 푸딩도 타수가 많은 김밥만큼 중요하다.
	var sum := 0.0
	for take in results:
		sum += take.rating
	score = roundi(10*sum/results.size())
	var before := stars()
	personal_best = score>best(episode)
	stamped = episode==today and score>=700 and Book.read(game.records,Book.DAY)<date
	Book.keep(game.records,episode,score)
	if episode==0:
		Book.keep(game.records,Book.LANDING,landing)
	if stamped:
		Book.keep(game.records,Book.DAY,date)
	if episode==0 and landing==2:
		game.PhotoBook.keep(game.records,"hat")
	game.Achievements.rating(game.records,score/10.0,false)
	game.records.save()
	var fresh := game.photos.evaluate()
	unlocked = before<UNLOCK and stars()>=UNLOCK
	active = false
	finished = true
	game.screen = Session.Mode.SHORTS
	game.refresh_ui()
	game.sound.ending("perfect" if score==1000 else "win" if score>=900 else "fine" if score>=500 else "lose")
	game.photos.notify(fresh)
	game.tickets.prompt_if_empty(0.55)

func ui() -> void:
	View.render(game,self)
