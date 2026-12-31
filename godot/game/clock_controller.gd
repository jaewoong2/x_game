extends RefCounted

const Difficulty = preload("res://game/difficulty.gd")
const Studio = preload("res://game/studio.gd")
const Round = preload("res://game/round.gd")
const Schedule = preload("res://game/schedule.gd")
const Session = preload("res://game/session.gd")
const Mode = Session.Mode

var game: BroadcastGame
var start_ms := 0
# 직접 시각을 지정하는 검사와 수동 보정은 다음 재생 전까지 추적하지 않는다.
var start_us := 0:
	set(value):
		start_us = value
		tracking = false
		correction_ms = 0.0
		drift_samples = 0
var tracking := false
var correction_ms := 0.0
var output_ms := 0.0
var shift_ms := 0
var latency_after := 0
var sample_after := 0
var drift_samples := 0
var last_ms := 0
const SAMPLE_US := 50000
const LATENCY_US := 1000000
const THRESHOLD_MS := 15.0
const SLEW_MS := 0.5
var lead := 0       # 자동 보기의 타격음을 미리 내보낼 시간(ms)
var count_until := 0
var count_beat := 3

func _init(owner: BroadcastGame) -> void:
	game = owner

func launch(watch: bool, rehearsal := -1) -> void:
	var id := game.session.track(game.channel)
	# 무한 앙코르는 방송 방식과 독립된 웨이브 규칙을 쓴다.
	var profile := game.encore.wave_spec(1) if game.encore_mode else Difficulty.profile(game.session.tier)
	game.play = Round.new(game.show_data(id),watch,rehearsal,game.cherry_mode,not game.coop_mode,profile)
	if game.encore_mode:
		game.play.rewind(game.play.start)
	game.stage.setup(id,game.play,true)
	game.sound.setup(id,game.play.continuous)
	game.sound.auto_lift = watch
	game.sound.set_speed(game.encore.encore_speed)
	start_ms = game.play.start
	game.last_remix_ch = game.play.channel_of(start_ms, game.session.track(game.channel))
	game.voice.last_turn_group = -1
	game.voice.go_pending = false
	game.voice.fever_tier = 0
	game.hurried = -10000
	game.voice.line = ""
	game.voice.talk_until = 0
	game.effects.reset(game.stage, game.last_remix_ch, Schedule.slot(game.slot_hour))
	if game.encore_mode:
		game.effects.set_encore(game.encore.encore_lives, game.encore.encore_wave, roundi(game.play.bpm * game.encore.encore_speed))
	if game.play.practice>=0:
		count_in()
	else:
		resume()
	if not game.stage.reduced:
		# 방송을 여는 동안에도 준비 숫자와 일시정지는 셔터 위에 보인다.
		game.ui.move_child(game.kit.put(Studio.new(true),game.stage.get_rect()),0)

func count_interval() -> float:
	return game.play.beat_ms / game.encore.encore_speed

func count_in() -> void:
	if start_ms==0 or start_ms>=game.play.ending_ms:
		resume()
		return
	game.screen = Mode.COUNTDOWN
	count_beat = 4 if game.play.continuous else 3
	game.stage.refresh(start_ms-300,game.play.result(start_ms-300))
	game.refresh_ui()
	count_until = Time.get_ticks_msec()+roundi(count_beat*count_interval())
	game.sound.effect("count")

func resume() -> void:
	game.stage.mistake_ms = -10000
	game.stage.star_ms = -10000
	game.screen = Mode.PLAY
	game.refresh_ui()
	game.voice.cheered = start_ms-1
	# 되감은 자리부터 대사도 새로 센다.
	game.voice.line = ""
	game.voice.talk_until = 0
	game.voice.last_turn_group = -1
	game.voice.go_pending = false
	game.last_remix_ch = game.play.channel_of(start_ms, game.session.track(game.channel))
	game.effects.reset(game.stage, game.last_remix_ch, Schedule.slot(game.slot_hour))
	if game.encore_mode:
		game.effects.set_encore(game.encore.encore_lives, game.encore.encore_wave, roundi(game.play.bpm * game.encore.encore_speed))
	if game.play.is_remix:
		game.effects.trigger_zap(game.last_remix_ch, game.show_data(game.last_remix_ch).short)
	game.sound.set_speed(game.encore.encore_speed)
	run_clock(start_ms,game.shift)
	game.sound.start(start_ms)

# 소리가 귀에 들리는 때에 맞춰 시계를 늦춘다. 그림, 판정과 결말이 모두 이 시계를 읽는다.
# 기기가 알려 주는 출력 지연에 박자 맞추기로 잰 값을 더한다.
func adjust(delta_ms: int) -> void:
	start_us += delta_ms*1000

func run_clock(ms: int, extra: int) -> void:
	var latency := AudioServer.get_output_latency()
	start_ms = ms
	start_us = Time.get_ticks_usec()+roundi((AudioServer.get_time_to_next_mix()+latency)*1000000)+extra*1000
	shift_ms = extra
	set_output_latency(latency)
	latency_after = start_us + LATENCY_US
	tracking = game.screen in [Mode.PLAY,Mode.ARCADE] and DisplayServer.get_name()!="headless" and AudioServer.get_driver_name()!="Dummy"
	sample_after = start_us+300000
	last_ms = ms

# 출력 경로가 바뀌어도 단조 시계의 원점은 옮기지 않는다. 지연 조회는 초당 한 번으로 제한한다.
func set_output_latency(seconds: float) -> void:
	output_ms = seconds*1000 + shift_ms
	lead = maxi(0,roundi(output_ms*game.encore.encore_speed))

# 3회 연속 같은 방향으로 벗어나야 보정한다. 추적 중에는 3ms 이내까지 천천히 좁힌다.
func follow(drift_ms: float) -> void:
	if drift_samples*drift_ms<=0:
		drift_samples = 0
	var threshold := 3.0 if absi(drift_samples)>=3 else THRESHOLD_MS
	if absf(drift_ms)<threshold:
		drift_samples = 0
		return
	drift_samples = clampi(drift_samples+int(signf(drift_ms)),-3,3)
	if absi(drift_samples)==3:
		correction_ms += signf(drift_ms)*SLEW_MS

func elapsed() -> int:
	var now := Time.get_ticks_usec()
	var speed := game.encore.encore_speed
	var position_ms := (now-start_us)*speed/1000.0
	if not tracking:
		return start_ms+maxi(0,int(position_ms))
	# 출력 지연과 사용자가 맞춘 값은 실제 시간이다. 앙코르에서는 곡의 배속을 함께 반영한다.
	if now>=sample_after and game.sound.music.playing:
		if now >= latency_after:
			set_output_latency(AudioServer.get_output_latency())
			latency_after = now + LATENCY_US
		if now - sample_after > 2*SAMPLE_US:
			drift_samples = 0
		sample_after = now+SAMPLE_US
		var heard := game.sound.music.get_playback_position()*1000.0
		heard += (AudioServer.get_time_since_last_mix()*1000.0-output_ms)*speed
		follow(heard-(start_ms+position_ms+correction_ms))
	last_ms = maxi(last_ms,start_ms+int(position_ms+correction_ms))
	return last_ms

func pause() -> void:
	if game.screen==Mode.COUNTDOWN:
		game.sound.stop()
		game.screen = Mode.PAUSE
		game.refresh_ui()
		return
	if game.screen != Mode.PLAY:
		return
	var ms := elapsed()
	start_ms = game.play.start if game.play.practice>=0 else game.play.resume_at(ms)
	if game.encore_mode:
		start_ms = maxi(start_ms,game.play.bar_times[game.encore.wave_start_bar])
	game.play.rewind(start_ms)
	game.effects.clear()
	game.sound.stop()
	game.screen = Mode.PAUSE
	game.refresh_ui()

func update_countdown() -> void:
	var left := count_until-Time.get_ticks_msec()
	if left<=0:
		resume()
	else:
		if game.play.continuous:
			# 하나에 치는 구간도 카운트의 마지막 한 박부터 준비 동작을 보인다.
			var at := start_ms-mini(left,roundi(count_interval()))
			game.stage.refresh(at,game.play.live_result(at))
		var number := mini(4 if game.play.continuous else 3,ceili(float(left)/count_interval()))
		if count_beat!=number:
			count_beat = number
			game.hud.countdown.text = str(number)
			game.sound.effect("count")
