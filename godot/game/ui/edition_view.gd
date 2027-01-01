extends RefCounted

# 홈의 난이도 배지가 여는 난이도 창과 번외편 목록. 방송마다 고른 난이도와 빠르기를 앱을 끌 때까지 기억한다.
# 일반의 기본 빠르기와 프로 PD는 본방이고, 하드와 다른 빠르기는 기록을 따로 남긴다.
const Catalog = preload("res://game/show_catalog.gd")
const Session = preload("res://game/session.gd")
const Palette = preload("res://game/palette.gd")
const Round = preload("res://game/round.gd")
const Records = preload("res://game/records.gd")
const Difficulty = preload("res://game/difficulty.gd")
const Goals = preload("res://game/goals.gd")
const LevelBadge = preload("res://game/ui/level_badge.gd")
const MenuRow = preload("res://game/ui/menu_row.gd")
const AirButton = preload("res://game/air_button.gd")
const RATES := Records.RATES
const BASE := 1
const ACTS := preload("res://game/ui/edition_tag.gd").ACTS
const EXTRAS := ["출근 체조","통역실","보스전"]
const EXTRA_TIPS := ["직장인의 꾸벅을 펭귄이 받아요","소리는 자막으로, 자막은 소리로","리모컨 대왕과 세 막 승부"]
var library: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/editions.json"))
var game: BroadcastGame
var active := false
var listing := false   # 번외편 목록을 보여 주는 중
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

func open() -> void:
	origin = game.picked()
	select(-1)

func select(index: int) -> void:
	sync(origin,index)
	configure()

func configure() -> void:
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

# 번외편에서 나오면 목록으로, 그 밖에는 홈으로 간다.
func close() -> void:
	if extra>=0 and not listing:
		extras()
		return
	active = false
	listing = false
	game.home(origin)

func cherry() -> void:
	game.channel = Catalog.Track.PUDDING
	game.regular_pick = Catalog.Track.PUDDING
	game.cherry_view.open()

# 난이도를 고를 수 없는 까닭. 비어 있으면 고를 수 있다.
func fixed() -> String:
	if extra>=0:
		return ""
	if game.session.relay:
		return "2인 교대는 기본 빠르기로 해요"
	if game.session.series and track<Catalog.REGULAR and game.records.unlocked(Catalog.Track.GIMBAP):
		return "5편 이어서는 기본 빠르기로 해요"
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
	return Difficulty.analyze(show,{"solo":not game.coop_mode})

# 배지에 적을 말. 일반의 기본 빠르기는 방송의 특징을 그대로 보여 준다.
func badge() -> String:
	if game.session.is_pro():
		return "프로 PD"
	if speed==BASE:
		return "하드" if hard else ""
	return "하드 %d"%bpm(speed) if hard else "%d BPM"%bpm(speed)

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
			game.begin(false)
			return
		origin = track
		var downloads := game.menu_view.downloads
		if downloads and downloads.missing(track,audio) and game.screen!=Session.Mode.EDITIONS:
			open()   # 받을 음원이 있으면 창에서 크기를 보여 준다.
			return
	start()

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
		return "더 빠르게 · %d BPM"%bpm(pick[1])
	return "하드 모드" if pick[1]==BASE else "하드 %d BPM"%bpm(pick[1])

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
		return "아무 편 별 셋에 열려요"
	if index==1 and fixed():
		return fixed()
	if index==1 and not hard_open():
		return "70% 한 번이나 50% 세 번이면 열려요"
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
		return "제작실 리믹스를 먼저 내려받아 주세요"
	match chart.get("id",""):
		"boss":
			if game.records.best(Catalog.Track.REMIX)<Records.NEXT:
				return "정규 리믹스 시청률 50%에 열려요"
		"dub":
			if not game.records.unlocked(Catalog.FIRST_DESK):
				return "찹쌀떡 시청률 50%에 열려요"
		"wake":
			if not game.records.unlocked(Catalog.Track.OFFICE):
				return "푸딩 시청률 50%에 열려요"
		_:
			if not game.records.unlocked(Catalog.record(track)):
				return "본방을 먼저 열어 주세요"
	return ""

func next_goal() -> String:
	if not locked().is_empty():
		return locked()
	if best("live100")<Records.NEXT:
		return "%d BPM에서 50%%면 더 빠르게 할 수 있어요"%bpm(BASE)
	if not hard_open():
		return "%d BPM에서 %s 하드가 열려요"%[bpm(BASE),ways("100")]
	var limit := max_speed()
	if limit<RATES.size()-1:
		return "%d BPM에서 %s 다음 빠르기가 열려요"%[bpm(limit),ways(str(RATES[limit]))]
	return "모든 빠르기와 하드가 열렸어요!"

# 70% 한 번 또는 50% 세 번. 50%를 넘긴 적이 있으면 남은 횟수를 알려 준다.
func ways(rate: String) -> String:
	var done := int(best("clears"+rate))
	return "70%면" if done==0 else "50%% %d번 더면"%(3-done)

func start() -> void:
	if not challenge():
		game.begin(false)
		return
	if not locked().is_empty() or speed>max_speed() or (hard and not hard_open()):
		return
	var downloads := game.menu_view.downloads
	if downloads and downloads.missing(track,audio):
		if downloads.pack:
			downloads.toggle()
		return
	active = true
	game.original_play = null
	game.scores.clear()
	game.remaining = 0
	game.show_finale = false
	game.encore_speed = RATES[speed]/100.0
	game.clock.launch(false)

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
	game.records.record_edition(key(),slot(),result.rating,result.won and chart.has("acts"))
	result.new_speed = max_speed()>old_speed
	result.new_hard = not had_hard and hard_open()
	active = false
	game.encore_speed = 1.0
	game.screen = Session.Mode.EDITIONS
	game.refresh_ui()
	game.menu_view.menu_music()
	game.sound.ending("win" if result.won else "fine")

func menu() -> void:
	if listing:
		extra_list()
	elif result.is_empty():
		level_card()
	else:
		summary()

func extra_list() -> void:
	var column := game.kit.card_column("번외편",close)
	var rows := game.kit.row_group(column)
	game.hud.cherry = game.kit.menu_row(rows,MenuRow.Kind.LINK,"체리 특집","톡, 꾹, 밀기로 푸딩을 만나요",cherry)
	game.hud.extras = []
	for i in EXTRAS.size():
		sync(origin,i)
		var why := locked()
		var row := game.kit.menu_row(rows,MenuRow.Kind.LINK,EXTRAS[i],why if why else EXTRA_TIPS[i],select.bind(i))
		row.disabled = why!=""
		row.show_state("잠김" if why else "")
		game.hud.extras.append(row)
	sync(origin)

func level_card() -> void:
	var kit := game.kit
	var title: String = EXTRAS[extra] if extra>=0 else "%s 난이도"%chart.short
	var column := kit.card_column(title,close)
	var pro := extra<0 and game.session.is_pro()
	var names := ["일반","하드" if not closed(1) or fixed() else "하드 · 잠김"]
	if extra<0:
		names.append("프로 PD" if not closed(2) else "프로 · 잠김")
	game.hud.edition_types = kit.choices(column,names,choose_hard,18 if extra>=0 else 17)
	kit.pick(game.hud.edition_types,2 if pro else int(hard))
	for i in names.size():
		if closed(i):
			game.hud.edition_types[i].add_theme_color_override("font_color",Color(Palette.INK,0.5))
	var tip: String = chart.help if extra>=0 else "기본 박자로 방송해요"
	if pro:
		tip = "판정이 엄격하고 박자 점이 꺼져요"
	elif hard:
		tip = "엇박과 연타가 늘어나요"
	game.hud.level_tip = kit.row_text(column,tip,16)
	if fixed():
		kit.row_text(column,fixed(),16)
	elif not pro:
		speeds(column)
	var open := locked().is_empty()
	var caption := game.menu_view.start_label() if open else "방송 잠김"
	var downloads := game.menu_view.downloads
	var waiting := downloads and downloads.pack
	if waiting:
		caption = downloads.caption_for(true)
	game.hud.launch = kit.row_button(column,caption,go,Palette.RED if open else Palette.SOFT,22,58)
	game.hud.launch.disabled = not open
	if open and not waiting:
		kit.button_icon(game.hud.launch,AirButton.Icon.PLAY)
	if chart.has("acts"):
		kit.row_text(column,"대왕 격파 완료!" if best(slot()+"_win")>0 else "까마귀의 막대가 차면 이번 막 성공!",15)

func speeds(column: Container) -> void:
	var kit := game.kit
	var row := kit.row_pair(column)
	kit.row_text(row,"빠르기",19).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var seconds := roundi(Round.new(chart,false,-1,false,true).end/10.0/RATES[speed])
	var top: float = best(slot()) if challenge() else float(game.records.best(Catalog.record(track)))
	var facts := "%d BPM · %d초"%[bpm(speed),seconds]+(" · 최고 %d%%"%floori(top) if top>0 else "")
	kit.row_text(row,facts,16).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var names := []
	for i in RATES.size():
		names.append(str(bpm(i)) if i<=max_speed() else "잠김")
	game.hud.rates = kit.choices(column,names,choose_speed)
	kit.pick(game.hud.rates,speed)
	for i in RATES.size():
		var b: Button = game.hud.rates[i]
		b.disabled = i>max_speed()
		b.accessibility_name = "%d BPM"%bpm(i)+(" 잠김" if b.disabled else "")
		if b.disabled:
			b.add_theme_color_override("font_disabled_color",Color(Palette.INK,0.5))
	kit.row_text(column,next_goal(),15)

func summary() -> void:
	var kit := game.kit
	var column := kit.card_column("방송 결과",close)
	kit.row_text(column,chart.title,24,34)
	kit.row_text(column,"%s  ·  %d BPM"%["하드" if hard else "일반",bpm(speed)],18)
	kit.row_text(column,"시청률 %.1f%%"%result.rating,36,52)
	var stars := Goals.new(Goals.earned(result.rating),false)
	stars.crownless = true
	stars.custom_minimum_size = Vector2(36*0.83*3,36)
	stars.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(stars)
	game.hud.stars = stars
	kit.row_text(column,"성공 %d / %d     최고 %d콤보"%[result.hits,result.total,result.longest],18)
	if result.has("acts"):
		kit.row_text(column,"1막 %d%%     2막 %d%%     3막 %d%%"%result.acts,19)
		kit.row_text(column,"리모컨을 되찾았다!" if result.won else "각 막 성공률과 전체 시청률 70%에 승리!",19)
	var news := "목숨이 다 됐어요. 조금 더!" if result.fell else next_goal()
	if result.new_speed:
		news = "%d BPM이 열렸어요!"%bpm(max_speed())
	if result.new_hard:
		news = "하드와 %d BPM이 열렸어요!"%bpm(max_speed()) if result.new_speed else "하드가 열렸어요!"
	kit.row_text(column,"기록 저장 실패" if game.records.save_error else news,17 if result.new_speed or result.new_hard else 15)
	var target := next_level(result.rating,hard,speed)
	var row: Container = kit.row_pair(column) if not target.is_empty() else column
	kit.button_icon(kit.row_button(row,"한 번 더",start,Palette.RED,22,58),AirButton.Icon.RETRY)
	if not target.is_empty():
		game.hud.level_up = kit.row_button(row,"레벨업",level_up.bind(target),Palette.GOLD,22,58)
		kit.button_note(game.hud.level_up,level_label(target))
	game.hud.change = kit.row_button(column,"난이도 바꾸기",configure)
