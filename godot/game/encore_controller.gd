extends RefCounted

const Difficulty = preload("res://game/difficulty.gd")
const Catalog = preload("res://game/show_catalog.gd")
const Session = preload("res://game/session.gd")
const Kind = Session.Kind

var game: BroadcastGame
var encore_lives := 3
var encore_wave := 1
var encore_speed := 1.0
var encore_bars := 0
var encore_hits := 0
var wave_start_bar := 0
var wave_mistakes := 0
var wave_passed := 0

static func wave_spec(wave: int) -> Dictionary:
	var spec := Difficulty.profile(Difficulty.Tier.NORMAL,wave)
	spec.speed = minf(1.22,1.0+(wave-1)*0.06)
	spec.start_bar = 0 if wave==1 else (2 if wave==2 else 4)
	spec.heal_rule = "always" if wave<=5 else "nomiss"
	match wave:
		1: spec.banner = "목숨 3개"
		2: spec.banner = "워밍업 생략"
		3: spec.banner = "박자 점 OFF"
		4: spec.banner = "고속 구간"
		5: spec.banner = "최고 속도"
		_: spec.banner = "엄격 판정 %d단계 · 무실수 회복"%mini(wave-5,3)
	return spec

func _init(owner: BroadcastGame) -> void:
	game = owner

func start_encore() -> void:
	if not game.records.unlocked(Catalog.ENCORE):
		return
	game.session.kind = Kind.ENCORE
	encore_lives = 3
	encore_wave = 1
	encore_bars = 0
	encore_hits = 0
	wave_start_bar = 0
	wave_mistakes = 0
	wave_passed = 0
	game.sponsor.revived = false
	game.begin(false)

func next_encore_wave(ms: int) -> void:
	if check_encore_damage(game.play.advance(game.play.ending_ms),game.play.ending_ms-1):
		return
	encore_bars += game.play.patterns.size()-wave_start_bar
	encore_hits += game.play.live_result(ms).hits
	if wave_spec(encore_wave).heal_rule=="always" or wave_mistakes==0:
		encore_lives = mini(3,encore_lives+1)
	encore_wave += 1
	var spec := wave_spec(encore_wave)
	wave_mistakes = 0
	wave_start_bar = spec.start_bar
	encore_speed = spec.speed
	game.play.apply_profile(spec)
	game.clock.start_ms = roundi(game.play.bar_starts[wave_start_bar])
	game.play.rewind(game.clock.start_ms)
	game.voice.fever_tier = 0
	game.voice.go_pending = false
	# 복귀와 같은 경로에서 HUD·목숨을 다시 그린 뒤 배속, 시계, 음원을 함께 맞춘다.
	game.clock.resume()
	game.effects.trigger_wave(encore_wave,roundi(game.play.bpm*encore_speed),spec.banner)
	game.voice.say("fever",game.clock.start_ms)

func check_encore_damage(events: Array[Dictionary], ms: int) -> bool:
	if not game.encore_mode:
		return false
	for ev in events:
		if ev.what in ["miss", "extra"] and not ev.has("same"):
			wave_mistakes += 1
			encore_lives = maxi(0, encore_lives - 1)
			game.effects.set_encore(encore_lives, encore_wave, roundi(game.play.bpm * encore_speed))
			if encore_lives <= 0:
				# 화면이 밀려 여러 실수가 함께 들어오면 마지막 목숨을 잃은 박까지만 센다.
				var failed_at: int = ev.note.at if ev.what=="miss" and ev.why!="early" else ms
				var group := maxi(wave_start_bar, game.play.group_of(failed_at))
				var passed := encore_bars+maxi(0,group-wave_start_bar)
				if game.sponsor.can_revive(passed):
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
