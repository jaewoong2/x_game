extends RefCounted

const I18n = preload("res://game/i18n.gd")
const Difficulty = preload("res://game/difficulty.gd")
const Round = preload("res://game/round.gd")
const Catalog = preload("res://game/show_catalog.gd")
const Session = preload("res://game/session.gd")
const Kind = Session.Kind

const LIVES := 3

var game: BroadcastGame
var encore_lives := LIVES
var encore_wave := 1
var encore_speed := 1.0
var encore_bars := 0
var encore_hits := 0
var wave_start_bar := 0
var wave_mistakes := 0
var last_fever := -1
var wave_passed := 0

static func wave_spec(wave: int) -> Dictionary:
	var spec := Difficulty.profile(Difficulty.Tier.NORMAL,wave)
	spec.speed = minf(1.22,1.0+(wave-1)*0.06)
	spec.start_bar = 0 if wave==1 else (2 if wave==2 else 4)
	match wave:
		1: spec.banner = I18n.t("ENCORE_WAVE_1")
		2: spec.banner = I18n.t("ENCORE_WAVE_2")
		3: spec.banner = I18n.t("ENCORE_WAVE_3")
		4: spec.banner = I18n.t("ENCORE_WAVE_4")
		5: spec.banner = I18n.t("ENCORE_WAVE_5")
		_: spec.banner = I18n.t("ENCORE_WAVE_STRICT").format({"n":mini(wave-5,3)})
	return spec

func _init(owner: BroadcastGame) -> void:
	game = owner

func start_encore(warmup := false) -> void:
	if not game.records.unlocked(Catalog.ENCORE):
		return
	var previous := game.session.kind
	game.session.kind = Kind.ENCORE
	if not game.begin(false,warmup) and game.encore_mode:
		game.session.kind = previous

func reset() -> void:
	encore_lives = LIVES
	encore_wave = 1
	encore_bars = 0
	encore_hits = 0
	wave_start_bar = 0
	wave_mistakes = 0
	last_fever = -1
	wave_passed = 0
	game.sponsor.revived = false

func next_encore_wave(ms: int) -> void:
	if check_encore_damage(game.play.advance(game.play.ending_ms),game.play.ending_ms-1):
		return
	encore_bars += game.play.patterns.size()-wave_start_bar
	encore_hits += game.play.live_result(ms).hits
	encore_wave += 1
	var spec := wave_spec(encore_wave)
	wave_mistakes = 0
	last_fever = -1
	wave_start_bar = spec.start_bar
	encore_speed = spec.speed
	game.play.apply_profile(spec)
	game.clock.start_ms = roundi(game.play.bar_starts[wave_start_bar])
	game.play.rewind(game.clock.start_ms)
	# 새 웨이브가 첫 박부터 시작하므로 앞의 한 박은 준비 시간으로만 들려준다.
	game.stage.prepare_count(0)
	game.clock.start_ms -= roundi(game.play.beat_ms)
	game.voice.fever_tier = 0
	# 복귀와 같은 경로에서 HUD·목숨을 다시 그린 뒤 배속, 시계, 음원을 함께 맞춘다.
	game.clock.resume()
	game.effects.trigger_wave(encore_wave,roundi(game.play.bpm*encore_speed),spec.banner)
	game.voice.say("fever",game.clock.start_ms)

func check_encore_damage(events: Array[Dictionary], ms: int) -> bool:
	if not game.encore_mode or game.play.practice>=0 or game.play.watch:
		return false
	for ev in events:
		if ev.what=="hit" and ev.note.at>last_fever and game.play.live_result(ev.note.hit).combo==Round.FEVER:
			last_fever = ev.note.at
			if encore_lives>0 and encore_lives<LIVES:
				encore_lives += 1
				game.effects.set_encore(encore_lives, encore_wave, roundi(game.play.bpm * encore_speed))
		if ev.what=="miss":
			wave_mistakes += 1
			encore_lives = maxi(0, encore_lives - 1)
			game.effects.set_encore(encore_lives, encore_wave, roundi(game.play.bpm * encore_speed))
			if encore_lives <= 0:
				# 화면이 밀려 여러 실수가 함께 들어오면 마지막 목숨을 잃은 박까지만 센다.
				var failed_at: int = ev.note.at if ev.why!="early" else ms
				var group := maxi(wave_start_bar, game.play.group_of(failed_at))
				var passed := encore_bars+maxi(0,group-wave_start_bar)
				if game.sponsor.can_revive(passed) or game.coins.can_offer():
					game.sponsor.offer(passed, group, close_run.bind(group, ms))
				else:
					close_run(group, ms)
				return true
	return false

func close_run(group: int, ms: int) -> void:
	wave_passed = maxi(0,group-wave_start_bar)
	encore_bars += wave_passed
	encore_hits += game.play.live_result(ms).hits
	game.result_view.finish()
