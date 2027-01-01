extends RefCounted

# 홈의 난이도 배지가 여는 난이도 창과 번외편 목록. 방송마다 고른 난이도와 빠르기를 앱을 끌 때까지 기억한다.
# 일반의 기본 빠르기와 프로 PD는 본방이고, 하드와 다른 빠르기는 기록을 따로 남긴다.
const Catalog = preload("res://game/show_catalog.gd")
const Content = preload("res://game/show_content.gd")
const Session = preload("res://game/session.gd")
const Palette = preload("res://game/palette.gd")
const Round = preload("res://game/round.gd")
const Records = preload("res://game/records.gd")
const Difficulty = preload("res://game/difficulty.gd")
const EditionArt = preload("res://game/ui/edition_art.gd")
const Goals = preload("res://game/goals.gd")
const LevelBadge = preload("res://game/ui/level_badge.gd")
const MenuRow = preload("res://game/ui/menu_row.gd")
const AirButton = preload("res://game/air_button.gd")
const RATES := Records.RATES
const BASE := 1
const ACTS := preload("res://game/ui/edition_tag.gd").ACTS
const EXTRAS := ["EXTRA_CHEER","EXTRA_DUB","EXTRA_BOSS"]
const EXTRA_TIPS := ["EXTRA_CHEER_TIP","EXTRA_DUB_TIP","EXTRA_BOSS_TIP"]
var library: Dictionary = Content.read("res://game/editions.json")
var game: BroadcastGame
var active := false
var listing := false   # 번외편 목록을 보여 주는 중
var from_options := false
var origin := 0
var track := 0
var extra := -1
var hard := false
var speed := BASE
var picks := {}        # 방송 이름표 → [하드, 빠르기]. 지금 쓸 수 없는 선택도 지우지 않는다.
var glow := -1         # 방금 난이도나 빠르기가 열린 방송. 홈에서 배지를 한 번 반짝인다.
var chart := {}
var audio := ""
var result := {}

func _init(owner: BroadcastGame) -> void:
	game = owner

# 고른 방송과 난이도는 그대로 두고 글만 새 언어로 읽는다.
func relocalize() -> void:
	library = Content.read("res://game/editions.json")
	if not chart.is_empty():
		sync(track,extra)

func open() -> void:
	origin = game.picked()
	select(-1)

func select(index: int) -> void:
	sync(origin,index)
	configure()

func configure() -> void:
	from_options = game.screen==Session.Mode.OPTIONS and extra<0
	active = false
	listing = false
	game.encore_speed = 1.0
	result.clear()
	game.screen = Session.Mode.EDITIONS
	rebuild()
	game.menu_view.menu_music()

func extras() -> void:
	active = false
	listing = true
	game.encore_speed = 1.0
	result.clear()
	origin = game.picked()
	sync(origin)
	if game.menu_view.downloads:
		game.menu_view.downloads.leave()
	game.screen = Session.Mode.EDITIONS
	game.refresh_ui()
	game.menu_view.menu_music()

# 난이도 설정은 열었던 화면으로, 방송을 시작한 뒤에는 홈이나 번외편 목록으로 돌아간다.
func close() -> void:
	if from_options and game.screen==Session.Mode.EDITIONS and not listing and result.is_empty():
		game.settings_view.options()
		return
	if extra>=0 and not listing:
		extras()
		return
	active = false
	listing = false
	game.home(origin)

# 난이도를 고를 수 없는 까닭. 비어 있으면 고를 수 있다.
func fixed() -> String:
	if extra>=0:
		return ""
	if game.session.relay:
		return tr("EDITION_FIXED_RELAY")
	if game.session.series and track<Catalog.REGULAR and game.records.unlocked(Catalog.Track.GIMBAP):
		return tr("EDITION_FIXED_SERIES")
	return ""

# 고른 방송의 채보와 음원 이름을 준비한다. 화면과 내려받기는 건드리지 않는다.
func sync(index: int, special := -1) -> void:
	extra = special
	track = index if extra<0 else int(library.specials[extra].track)
	chart = game.show_data(track).duplicate()
	if extra>=0:
		chart.merge(library.specials[extra],true)
	var pick: Array = picks.get(key(),[false,BASE])
	var free := extra>=0 or not game.session.is_pro() and fixed().is_empty()
	hard = free and pick[0] and hard_open()
	speed = mini(pick[1],max_speed()) if free else BASE
	audio = ""
	if extra>=0:
		audio = "_"+str(chart.id)
		if hard:
			chart.patterns = chart.hard
			audio += "_hard"
	elif hard:
		chart["solo_patterns" if track<Catalog.REGULAR else "patterns"] = library.hard[track].patterns
		audio = "_hard%d"%track

func rebuild() -> void:
	sync(track,extra)
	var downloads := game.menu_view.downloads
	if downloads and downloads.rooms.has("lite"):
		if audio and locked().is_empty():
			downloads.select(track,audio,chart)
		else:
			downloads.leave()
	game.refresh_ui()

func key() -> String:
	return str(library.specials[extra].id) if extra>=0 else str(track)

# 본방과 다른 채보나 빠르기인지. 이때만 기록을 따로 남긴다.
func challenge() -> bool:
	return extra>=0 or hard or speed!=BASE

func level_info() -> Dictionary:
	var show: Dictionary = chart.merged({"bpm":bpm(speed)},true)
	return Difficulty.analyze(show,{"solo":extra>=0 or not game.coop_mode})

# 배지에 적을 말. 일반의 기본 빠르기는 방송의 특징을 그대로 보여 준다.
func badge() -> String:
	if game.session.is_pro():
		return tr("EDITION_PRO")
	if speed==BASE:
		return tr("EDITION_HARD") if hard else ""
	return tr("EDITION_HARD_RATE").format({"x":"%.2f"%(RATES[speed]/100.0)}) if hard else "%d BPM"%bpm(speed)

# 고른 난이도에서 딴 별과 왕관. 왕관은 본방에만 있다.
func goals() -> Goals:
	if challenge():
		var won := Goals.new(Goals.earned(best(slot())),false)
		won.crownless = true
		return won
	var prefix := "pro_" if game.session.is_pro() else ""
	var record := Catalog.record(track)
	return Goals.new(Goals.earned(game.records.best(record,prefix+"rating")),bool(game.records.best(record,prefix+"crown")))

# 홈과 난이도 창의 방송 시작. 본방은 원래 길로 보낸다.
func go() -> void:
	if extra<0:
		sync(game.picked())
		if not challenge():
			game.begin(false,true)
			return
		origin = track
		var downloads := game.menu_view.downloads
		if downloads and downloads.missing(track,audio) and game.screen!=Session.Mode.EDITIONS:
			open()   # 받을 음원이 있으면 창에서 크기를 보여 준다.
			return
	start(true)

func slot() -> String:
	return ("hard" if hard else "live")+str(RATES[speed])

func best(field: String) -> float:
	var score := game.records.edition_best(key(),field)
	if extra<0 and field=="live100":
		score = maxf(score,game.records.best(Catalog.record(track)))
	return score

func hard_open() -> bool:
	return best("live100")>=Records.STICKER or best("clears100")>=3

func max_speed() -> int:
	if maxf(best("live116"),best("hard116"))>=Records.STICKER or best("clears116")>=3:
		return 4
	if maxf(best("live108"),best("hard108"))>=Records.STICKER or best("clears108")>=3:
		return 3
	return 2 if best("live100")>=Records.NEXT else BASE

# 방금 끝낸 판을 기준으로 한다. 홈에 기억한 난이도와 본방의 실제 난이도가 다를 수 있다.
func next_level(rating: float, from_hard := false, from_speed := BASE) -> Array:
	if rating<Records.NEXT or game.play.fell_at>=0:
		return []
	if extra<0 and (game.session.is_pro() or fixed()):
		return []
	if not from_hard and from_speed>=BASE and hard_open():
		return [true,from_speed]
	if from_speed<max_speed():
		return [from_hard,from_speed+1]
	return []

func level_label(pick: Array) -> String:
	if not pick[0]:
		return tr("EDITION_FASTER").format({"n":int(bpm(pick[1]))})
	return tr("EDITION_HARD_MODE") if pick[1]==BASE else tr("EDITION_HARD_BPM").format({"n":int(bpm(pick[1]))})

func level_up(pick: Array) -> void:
	picks[key()] = pick
	if extra<0:
		origin = track
	sync(track,extra)
	var downloads := game.menu_view.downloads
	if downloads and downloads.missing(track,audio):
		configure()
		return
	start()

# 0 일반, 1 하드, 2 프로 PD. 잠긴 칸을 누르면 여는 법을 알려 준다.
func choose_hard(index: int) -> void:
	var why := closed(index)
	if why:
		if game.hud.has("level_tip"):
			game.hud.level_tip.text = why
		return
	if extra<0:
		game.session.tier = Difficulty.Tier.PRO if index==2 else Difficulty.Tier.NORMAL
	if index<2:
		picks[key()] = [index==1,picks.get(key(),[false,BASE])[1]]
	rebuild()

func closed(index: int) -> String:
	if index==2 and not game.records.pro_unlocked():
		return tr("EDITION_PRO_HOW")
	if index==1 and fixed():
		return fixed()
	if index==1 and not hard_open():
		return tr("EDITION_HARD_HOW")
	return ""

func choose_speed(index: int) -> void:
	if index<=max_speed():
		picks[key()] = [hard,index]
		rebuild()

func bpm(index: int) -> int:
	return roundi(chart.bpm*RATES[index]/100.0)

func locked() -> String:
	var downloads := game.menu_view.downloads
	if downloads and downloads.missing(track) and not (audio and downloads.rooms.has("lite")):
		return tr("EDITION_NEED_REMIX")
	match chart.get("id",""):
		"boss":
			if game.records.best(Catalog.Track.REMIX)<Records.NEXT:
				return tr("EDITION_NEED_BOSS")
		"dub":
			if not game.records.unlocked(Catalog.FIRST_DESK):
				return tr("EDITION_NEED_MOCHI")
		"wake":
			if not game.records.unlocked(Catalog.Track.OFFICE):
				return tr("EDITION_NEED_PUDDING")
		_:
			if not game.records.unlocked(Catalog.record(track)):
				return tr("EDITION_NEED_SHOW")
	return ""

func next_goal() -> String:
	if not locked().is_empty():
		return locked()
	if best("live100")<Records.NEXT:
		return tr("EDITION_GOAL_SPEED").format({"n":int(bpm(BASE))})
	if not hard_open():
		return tr("EDITION_GOAL_HARD").format({"n":int(bpm(BASE)), "ways":ways("100")})
	var limit := max_speed()
	if limit<RATES.size()-1:
		return tr("EDITION_GOAL_NEXT").format({"n":int(bpm(limit)), "ways":ways(str(RATES[limit]))})
	return tr("EDITION_GOAL_ALL")

# 70% 한 번 또는 50% 세 번. 50%를 넘긴 적이 있으면 남은 횟수를 알려 준다.
func ways(rate: String) -> String:
	var done := int(best("clears"+rate))
	return tr("EDITION_WAY_ONCE") if done==0 else tr("EDITION_WAY_MORE").format({"n":int(3-done)})

func start(warmup := false) -> void:
	if not challenge():
		game.begin(false,warmup)
		return
	if not locked().is_empty() or speed>max_speed() or (hard and not hard_open()):
		return
	var downloads := game.menu_view.downloads
	if downloads and downloads.missing(track,audio):
		if downloads.pack:
			downloads.toggle()
		return
	if not game.tickets.spend():
		return
	from_options = false
	active = true
	game.original_play = null
	game.scores.clear()
	game.remaining = 0
	game.show_finale = false
	game.encore_speed = RATES[speed]/100.0
	game.clock.launch(false,-1,warmup)

func act_at(ms: int) -> int:
	var act := 0
	for i in chart.acts.size():
		if ms>=game.play.bar_times[int(chart.acts[i])]:
			act = i
	return act

func finish() -> void:
	var play := game.play
	play.advance(play.end)
	result = play.result()
	result.fell = play.fell_at>=0
	result.won = result.rating>=Records.STICKER and not result.fell
	if chart.has("acts"):
		var hits := [0,0,0]
		var totals := [0,0,0]
		for note in play.notes:
			if not note.demo:
				var act := act_at(note.at)
				totals[act] += 1
				hits[act] += int(note.hit>=0)
		result.acts = []
		for i in ACTS.size():
			result.acts.append(floori(100.0*hits[i]/totals[i]))
			result.won = result.won and result.acts[i]>=Records.STICKER
	var old_speed := max_speed()
	var had_hard := hard_open()
	var fresh: Array[int] = []
	if not play.watch and play.practice<0:
		game.Achievements.take(game.records,play,result)
		game.records.record_edition(key(),slot(),result.rating,result.won and chart.has("acts"))
		fresh = game.photos.evaluate()
	result.new_speed = max_speed()>old_speed
	result.new_hard = not had_hard and hard_open()
	active = false
	game.encore_speed = 1.0
	game.screen = Session.Mode.EDITIONS
	game.refresh_ui()
	game.menu_view.menu_music()
	game.sound.ending("win" if result.won else "fine")
	game.photos.notify(fresh)
	game.tickets.prompt_if_empty(0.55)

func menu() -> void:
	if listing:
		extra_list()
	elif result.is_empty():
		level_card()
	else:
		summary()

func extra_list() -> void:
	var column := game.kit.card_column(tr("EXTRAS_TITLE"),close)
	var rows := game.kit.row_group(column)
	game.hud.cherry = game.kit.menu_row(rows,MenuRow.Kind.LINK,tr("CHERRY_SHOW"),tr("CHERRY_SHOW_NOTE"),game.cherry_view.open)
	game.hud.extras = []
	for i in EXTRAS.size():
		sync(origin,i)
		var why := locked()
		var row := game.kit.menu_row(rows,MenuRow.Kind.LINK,EXTRAS[i],why if why else EXTRA_TIPS[i],select.bind(i))
		row.disabled = why!=""
		row.show_state(tr("UI_LOCKED") if why else "")
		game.hud.extras.append(row)
	sync(origin)

func level_card() -> void:
	var kit := game.kit
	var title := tr(EXTRAS[extra]) if extra>=0 else tr("EDITION_TITLE").format({"name":chart.short})
	var column := kit.card_column(title,close)
	var pro := extra<0 and game.session.is_pro()
	var names := [tr("EDITION_NORMAL"),tr("EDITION_HARD") if not closed(1) or fixed() else tr("EDITION_HARD_LOCKED")]
	if extra<0:
		names.append(tr("EDITION_PRO") if not closed(2) else tr("EDITION_PRO_LOCKED"))
	game.hud.edition_types = kit.choices(column,names,choose_hard,18 if extra>=0 else 17)
	kit.pick(game.hud.edition_types,2 if pro else int(hard))
	for i in names.size():
		if closed(i):
			game.hud.edition_types[i].add_theme_color_override("font_color",Color(Palette.INK,0.5))
	var tip: String = chart.help if extra>=0 else tr("EDITION_NORMAL_TIP")
	if pro:
		tip = tr("EDITION_PRO_TIP")
	elif hard:
		tip = tr("EDITION_HARD_TIP")
	game.hud.level_tip = kit.row_text(column,tip,16)
	if fixed():
		kit.row_text(column,fixed(),16)
		kit.row_button(column,tr("EDITION_CHANGE_MODE"),game.settings_view.options,Palette.SOFT,16,48)
	elif not pro:
		speeds(column)
	if chart.has("acts"):
		kit.row_text(column,tr("BOSS_DONE") if best(slot()+"_win")>0 else tr("BOSS_TIP"),15)
	var open := locked().is_empty()
	var caption := game.menu_view.start_label() if open else tr("EDITION_LOCKED_SHOW")
	var downloads := game.menu_view.downloads
	var waiting := downloads and downloads.pack
	if waiting:
		caption = downloads.caption_for(true)
	game.hud.launch = kit.row_button(column,caption,go if waiting else Callable(),Palette.RED if open else Palette.SOFT,22,58)
	game.hud.launch.disabled = not open
	if open and not waiting:
		game.tickets.attach(game.hud.launch,go,AirButton.Icon.PLAY)

func speeds(column: Container) -> void:
	var kit := game.kit
	var row := kit.row_pair(column)
	kit.row_text(row,tr("EDITION_SPEED"),19).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var seconds := roundi(Round.new(chart,false,-1,false,true).end/10.0/RATES[speed])
	var top: float = best(slot()) if challenge() else float(game.records.best(Catalog.record(track)))
	var facts := tr("EDITION_FACTS").format({"bpm":int(bpm(speed)), "sec":seconds})
	if top>0:
		facts = tr("EDITION_FACTS_BEST").format({"facts":facts, "pct":floori(top)})
	kit.row_text(row,facts,16).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var names := []
	const RATE_LABELS := ["EDITION_RATE_SLOW","EDITION_RATE_BASE","×1.08","×1.16","×1.24"]
	for i in RATES.size():
		names.append(RATE_LABELS[i] if i<=max_speed() else tr("EDITION_RATE_LOCKED"))
	game.hud.rates = kit.choices(column,names,choose_speed,15)
	kit.pick(game.hud.rates,speed)
	for i in RATES.size():
		var b: Button = game.hud.rates[i]
		b.disabled = i>max_speed()
		b.accessibility_name = "%d BPM"%bpm(i)
		if b.disabled:
			b.accessibility_name = tr("UI_LOCKED_NAMED").format({"name":b.accessibility_name})
			b.add_theme_color_override("font_disabled_color",Color(Palette.INK,0.5))
	kit.row_text(column,next_goal(),15)

func summary() -> void:
	var kit := game.kit
	var edition := "%s  ·  %d BPM"%[tr("EDITION_HARD") if hard else tr("EDITION_NORMAL"),bpm(speed)]
	var column := kit.card_column(chart.title,Callable(),null,edition)
	if extra>=0:
		game.result_view.back_link(tr("EXTRAS_TITLE"))
	else:
		game.result_view.back_link(tr("UI_CHANNELS"),tr("RESULT_BACK_A11Y"))
	var panel := Panel.new()
	panel.custom_minimum_size.y = 168
	column.add_child(panel)
	var art := EditionArt.new(game,track,key(),result.won,result.fell or result.rating<Records.NEXT)
	var score := kit.score_panel(panel,art,tr("UI_RATING"),"%.1f%%"%result.rating)
	game.hud.stars = kit.score_stars(score,result.rating)
	var stats := kit.row_pair(column)
	kit.row_text(stats,tr("RESULT_HITS").format({"hits":int(result.hits), "total":int(result.total)}),18,32)
	var rule := ColorRect.new()
	rule.color = Palette.SOFT
	rule.custom_minimum_size = Vector2(2,18)
	rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	stats.add_child(rule)
	kit.row_text(stats,tr("RESULT_BEST_COMBO").format({"n":result.longest}),18,32)
	if result.has("acts"):
		kit.row_text(column,tr("BOSS_ACTS_RESULT").format({"a":int(result.acts[0]), "b":int(result.acts[1]), "c":int(result.acts[2])}),17)
		kit.row_text(column,tr("EXTRA_BOSS_ENDING") if result.won else tr("EXTRA_BOSS_HELP"),17)
	var target := next_level(result.rating,hard,speed)
	# 바로 도전할 수 있는 새 단계는 단추에서만 알린다. 다른 해금 소식은 따로 남긴다.
	var faster: bool = not target.is_empty() and target[1]>speed
	var harder: bool = not target.is_empty() and target[0] and not hard
	if game.records.save_error:
		kit.row_text(column,tr("RESULT_SAVE_FAIL"),17)
	elif result.fell:
		kit.row_text(column,tr("RESULT_FELL"),17)
	elif result.new_speed and not faster:
		kit.row_text(column,tr("EDITION_SPEED_OPEN").format({"n":int(bpm(max_speed()))}),17)
	elif result.new_hard and not harder:
		kit.row_text(column,tr("EDITION_HARD_OPEN"),17)
	var row: Container = kit.row_pair(column) if not target.is_empty() else column
	game.tickets.attach(kit.row_button(row,tr("UI_AGAIN"),Callable(),Palette.RED,22,62),start)
	if not target.is_empty():
		var detail := tr("EDITION_HARD_MODE") if harder else "%d BPM"%bpm(target[1])
		if (faster and result.new_speed) or (harder and result.new_hard):
			detail = tr("EDITION_OPENED").format({"name":detail})
		game.hud.level_up = kit.row_button(row,tr("EDITION_LEVEL_UP"),Callable(),Palette.DUSK,22,62)
		# 충전 시간은 재도전 단추에서 갱신하고, 시청권이 없어도 다음 단계는 보인다.
		kit.button_note(game.hud.level_up,detail if game.tickets.unlimited() else tr("EDITION_COST").format({"name":detail}))
		game.tickets.guard(game.hud.level_up,level_up.bind(target),null,detail)
	var change := kit.row_button(column,tr("EDITION_CHANGE_LEVEL"),configure,Palette.SOFT,17,48)
	for state in ["normal","hover","pressed","disabled"]:
		change.add_theme_stylebox_override(state,kit.empty)
	game.hud.change = kit.button_icon(change,AirButton.Icon.GEAR)
