extends RefCounted

const Catalog = preload("res://game/show_catalog.gd")
const Session = preload("res://game/session.gd")
const Kind = Session.Kind

var game: BroadcastGame
var encore_lives := 3
var encore_wave := 1
var encore_speed := 1.0
var encore_bars := 0
var encore_hits := 0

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
	game.sponsor.revived = false
	game.begin(false)

func next_encore_wave(ms: int) -> void:
	if check_encore_damage(game.play.advance(game.play.ending_ms),game.play.ending_ms-1):
		return
	encore_bars += game.play.patterns.size()
	encore_hits += game.play.live_result(ms).hits
	encore_wave += 1
	encore_speed = minf(1.22, 1.0 + (encore_wave - 1) * 0.06)
	game.play.rewind(game.play.intro_ms)
	game.stage.mistake_ms = -10000
	game.stage.star_ms = -10000
	game.voice.cheered = game.play.intro_ms-1
	game.voice.talk_until = 0
	game.voice.fever_tier = 0
	game.effects.next_chat_ms = 0
	game.voice.last_turn_group = -1
	game.voice.go_pending = false
	game.last_remix_ch = game.play.channel_of(game.play.intro_ms, 0)
	game.sound.set_speed(encore_speed)
	game.clock.run_clock(game.play.intro_ms, game.shift)
	game.sound.start(game.play.intro_ms)
	game.effects.trigger_wave(encore_wave, roundi(game.play.bpm * encore_speed))
	game.voice.say("fever", game.play.intro_ms)

func check_encore_damage(events: Array[Dictionary], ms: int) -> bool:
	if not game.encore_mode:
		return false
	for ev in events:
		if ev.what in ["miss", "extra"] and not ev.has("same"):
			encore_lives = maxi(0, encore_lives - 1)
			game.effects.set_encore(encore_lives, encore_wave, roundi(game.play.bpm * encore_speed))
			if encore_lives <= 0:
				# 화면이 밀려 여러 실수가 함께 들어오면 마지막 목숨을 잃은 박까지만 센다.
				var failed_at: int = ev.note.at if ev.what=="miss" and ev.why!="early" else ms
				var group := maxi(0, game.play.group_of(failed_at))
				if game.sponsor.can_revive(encore_bars+group):
					game.sponsor.offer(encore_bars+group, group, close_run.bind(group, ms))
				else:
					close_run(group, ms)
				return true
	return false

func close_run(group: int, ms: int) -> void:
	encore_bars += group
	encore_hits += game.play.live_result(ms).hits
	game.result_view.finish()
