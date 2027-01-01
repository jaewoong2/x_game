extends RefCounted

# 정규 방송의 난이도 선택과 독립적이다. 프로 PD를 나가면 직전에 고른 빠르기로 돌아간다.
const Records = preload("res://game/records.gd")
const Palette = preload("res://game/palette.gd")
const AirButton = preload("res://game/air_button.gd")
const RATES := Records.RATES
const BASE := 1
enum { NORMAL, HARD, PRO }
const NAMES := ["EDITION_NORMAL","EDITION_HARD","EDITION_PRO"]
var game: BroadcastGame
var version := NORMAL
var speed := BASE

func _init(owner: BroadcastGame) -> void:
	game = owner

func rate() -> float:
	return 1.0 if version==PRO else RATES[speed]/100.0

func key(mode := version, index := speed) -> String:
	if mode==PRO:
		return "remix/pro"
	if mode==NORMAL and index==BASE:
		return "remix"  # 업데이트 전의 최고 기록과 왕관
	return "remix/%s%d"%["hard" if mode==HARD else "live",RATES[index]]

func cleared(index: int) -> bool:
	var shelf = game.arcade.shelf
	var clears := 0
	var modes := [NORMAL] if index==BASE else [NORMAL,HARD]
	for mode in modes:
		var slot := key(mode,index)
		if shelf.best(slot)>=Records.STICKER:
			return true
		clears += int(shelf.best(slot,"clears"))
	return clears>=3

func max_speed() -> int:
	if game.arcade.shelf.best("remix")<Records.NEXT:
		return BASE
	var limit := BASE+1
	while limit<RATES.size()-1 and cleared(limit):
		limit += 1
	return limit

func locked(mode: int) -> String:
	if mode==HARD and not cleared(BASE):
		return tr("ARCADE_REMIX_HARD_HOW")
	if mode==PRO and not game.records.pro_unlocked() and game.arcade.best(game.arcade.REMIX)<Records.ENDING:
		return tr("ARCADE_REMIX_PRO_HOW")
	return ""

func choose_version(mode: int) -> void:
	var why := locked(mode)
	if why:
		game.hud.level_tip.text = why
		return
	version = mode
	game.refresh_ui()

func choose_speed(index: int) -> void:
	if version!=PRO and index<=max_speed():
		speed = index
		game.refresh_ui()

func bpm() -> int:
	return roundi(game.arcade.chart(game.arcade.REMIX).bpm*rate())

func label() -> String:
	return "%s · %d BPM"%[tr(NAMES[version]),bpm()]

func menu() -> void:
	var arc = game.arcade
	var kit := game.kit
	arc.layer.hide()
	var column := kit.card_column(tr("ARCADE_REMIX_TITLE"),arc.open)
	var names := NAMES.duplicate()
	for i in names.size():
		if locked(i):
			names[i] = tr("EDITION_HARD_LOCKED") if i==HARD else tr("EDITION_PRO_LOCKED")
	game.hud.edition_types = kit.choices(column,names,choose_version,17)
	kit.pick(game.hud.edition_types,version)
	for i in names.size():
		if names[i]!=NAMES[i]:
			game.hud.edition_types[i].add_theme_color_override("font_color",Color(Palette.INK,0.5))
	var tips := [tr("ARCADE_REMIX_TIP_NORMAL"),tr("EDITION_HARD_TIP"),tr("ARCADE_REMIX_TIP_PRO")]
	game.hud.level_tip = kit.row_text(column,tips[version],16)
	var seconds := roundi(arc.chart(arc.REMIX).end/1000.0/rate())
	var best := float(arc.shelf.best(key()))
	var facts := tr("EDITION_FACTS").format({"bpm":bpm(), "sec":seconds})
	if best>0:
		facts = tr("EDITION_FACTS_BEST").format({"facts":facts, "pct":floori(best)})
	var row := kit.row_pair(column)
	kit.row_text(row,tr("EDITION_SPEED"),19).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	kit.row_text(row,facts,16).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if version==PRO:
		kit.row_text(column,tr("ARCADE_REMIX_PRO_SPEED"),15)
	else:
		var limit := max_speed()
		var rates := RATES.map(func(percent): return tr("EDITION_RATE_BASE") if percent==100 else "×%.2f"%(percent/100.0))
		game.hud.rates = kit.choices(column,rates,choose_speed,15)
		kit.pick(game.hud.rates,speed)
		for i in range(limit+1,rates.size()):
			var button: Button = game.hud.rates[i]
			button.disabled = true
			button.accessibility_name = tr("UI_LOCKED_NAMED").format({"name":rates[i]})
			button.add_theme_color_override("font_disabled_color",Color(Palette.INK,0.42))
		var goal := tr("ARCADE_REMIX_ALL_OPEN")
		if limit==BASE:
			goal = tr("ARCADE_REMIX_GOAL_FIRST")
		elif limit<rates.size()-1:
			goal = tr("ARCADE_REMIX_GOAL_NEXT").format({"from":rates[limit], "to":rates[limit+1]})
		kit.row_text(column,goal,15)
	game.hud.go = game.tickets.attach(kit.row_button(column,tr("ARCADE_START"),Callable(),Palette.RED,22,62),arc.start,AirButton.Icon.PLAY)
	game.hud.watch = kit.row_button(column,tr("UI_AUTO_WATCH"),arc.begin.bind(true),Palette.SOFT,18,48)
