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
var paused_round: Round

func _init(owner: BroadcastGame) -> void:
	game = owner

func next_lesson() -> void:
	var plan := game.play.lessons
	var next := plan.find(game.play.practice)+1
	if next<plan.size():
		launch(false,plan[next],true)
	else:
		go_live()

func go_live() -> void:
	launch(false)
	game.play.after_lessons = true

func available() -> bool:
	var id := game.picked()
	var audio := game.editions.audio if game.editions.active else ""
	if game.menu_view.downloads and game.menu_view.downloads.missing(id,audio):
		game.home(id)
		return not game.menu_view.downloads.missing(id)
	return true

# 한 판 안에서도 연습 구간, 본방, 다음 장면마다 새로 재생한다.
func launch(watch: bool, rehearsal := -1, warmup := false) -> void:
	var stepping: bool = game.screen==Mode.COUNTDOWN   # 준비 숫자가 나오는 동안 연습 구간을 옮긴다.
	# 무한 앙코르는 방송 방식과 독립된 웨이브 규칙을 쓴다.
	var profile := game.encore.wave_spec(1) if game.encore_mode else Difficulty.profile(Difficulty.Tier.NORMAL if game.editions.active else game.session.tier)
	if game.shorts.active:
		profile = Difficulty.profile(Difficulty.Tier.NORMAL)
		profile.start_bar = 12
	if warmup:
		# 한 구간만 판정한다. 특집과 앙코르의 집계 시작점은 본방에서 적용한다.
		if rehearsal<0:
			rehearsal = profile.get("start_bar",0)
		profile.erase("start_bar")
	game.play = Round.new(game.show_data(),watch,rehearsal,game.cherry_mode,not game.coop_mode,profile)
	game.play.short_take = game.shorts.active
	game.play.photo_options = game.Achievements.options(game)
	if warmup:
		game.play.lessons = game.play.opening_lessons()
	game.play.hearts = not watch and game.play.practice<0 and not game.encore_mode and not game.shorts.active
	if eased():
		fit_window()
	if game.encore_mode or game.shorts.active:
		game.play.rewind(game.play.start)
	dress()
	game.stage.challenge = game.editions.active or game.shorts.active
	# 앙코르 첫 웨이브도 곡의 준비 네 박부터 듣는다.
	start_ms = 0 if (game.encore_mode and not warmup) or (warmup and rehearsal==0) else game.play.start
	game.last_remix_ch = game.play.channel_of(start_ms, game.picked())
	game.voice.fever_tier = 0
	game.hurried = -10000
	game.voice.line = ""
	game.voice.talk_until = 0
	game.effects.reset(game.stage, game.last_remix_ch, Schedule.slot(game.slot_hour))
	if game.encore_mode and game.play.practice<0:
		game.effects.set_encore(game.encore.encore_lives, game.encore.encore_wave, roundi(game.play.bpm * game.encore.encore_speed))
	if game.play.practice>=0 or game.shorts.active:
		count_in()
	else:
		resume()
	if not game.stage.reduced and not stepping:
		# 방송을 여는 동안에도 준비 숫자와 일시정지는 셔터 위에 보인다.
		game.ui.move_child(game.kit.put(Studio.new(true),game.stage.get_rect()),0)

# 넉넉한 판정은 정규 편성과 제작실에만 쓴다. 프로 PD, 앙코르, 번외편, 쇼츠는 제 규칙을 지킨다.
func eased() -> bool:
	return game.easy_timing and can_ease()

func can_ease() -> bool:
	return not game.encore_mode and not game.editions.active and not game.shorts.active and not game.session.is_pro() and not game.cherry_mode

# 멈춘 판에서 바꿔도 그 자리부터 쓴다.
func fit_window() -> void:
	var profile := Difficulty.profile(Difficulty.Tier.NORMAL)
	if game.easy_timing:
		profile.window = Difficulty.EASY_WINDOW
	game.play.apply_profile(profile)

# 지금 판의 무대와 음원을 건다. 멈춘 동안 박자를 맞추고 돌아올 때도 다시 건다.
func dress() -> void:
	var id := game.picked()
	game.stage.setup(id,game.play,true)
	game.sound.setup(id,game.play.continuous,game.cherry_mode,game.editions.audio if game.editions.active else "")
	game.sound.auto_lift = game.play.watch
	game.sound.set_speed(game.encore.encore_speed)

func count_interval() -> float:
	return game.play.beat_ms / game.encore.encore_speed

func count_in() -> void:
	if start_ms==0 or start_ms>=game.play.ending_ms:
		resume()
		return
	game.screen = Mode.COUNTDOWN
	count_beat = 4 if game.play.continuous else 3
	game.stage.prepare_count(start_ms)
	var preview := start_ms-(roundi(4*game.play.beat_ms) if game.play.continuous else 300)
	game.stage.refresh(preview,game.play.result(preview))
	game.refresh_ui()
	prepare_calls(roundi(count_beat*game.play.beat_ms))
	count_until = Time.get_ticks_msec()+roundi(count_beat*count_interval())
	game.sound.effect("count")

func prepare_calls(preroll := 0) -> void:
	if game.sound.use_turn_calls(game.cherry_mode):
		game.voice.calls.broadcast(game.play,start_ms,preroll)
	else:
		game.voice.calls.reset(game.play.beat_ms)

func resume(counted := false) -> void:
	if not counted:
		prepare_calls()
	game.stage.mistake_ms = -10000
	game.stage.star_ms = -10000
	game.screen = Mode.PLAY
	if start_ms==0:
		game.stage.prepare_count(game.play.intro_ms)
	game.refresh_ui()
	game.voice.cheered = start_ms-1
	# 되감은 자리부터 대사도 새로 센다.
	game.voice.line = ""
	game.voice.talk_until = 0
	game.last_remix_ch = game.play.channel_of(start_ms, game.picked())
	game.effects.reset(game.stage, game.last_remix_ch, Schedule.slot(game.slot_hour))
	if game.encore_mode and game.play.practice<0:
		game.effects.set_encore(game.encore.encore_lives, game.encore.encore_wave, roundi(game.play.bpm * game.encore.encore_speed))
	if game.play.is_remix and not game.play.continuous:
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
	tracking = game.screen in [Mode.PLAY,Mode.ARCADE,Mode.CINEMA] and DisplayServer.get_name()!="headless" and AudioServer.get_driver_name()!="Dummy"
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

func show_demo() -> void:
	# 원래 판과 이어 할 시각은 그대로 두고, 같은 채보의 한 구간만 자동으로 친다.
	paused_round = game.play
	var group := maxi(0,paused_round.group_of(start_ms))
	game.play = Round.new(game.show_data(),true,-1,game.cherry_mode,paused_round.continuous)
	game.play.start = start_ms
	game.play.end = roundi(game.play.bar_starts[group]+game.play.bar_spans[group])
	game.play.rewind(start_ms)
	dress()
	count_in()

func pause() -> void:
	if paused_round:
		game.sound.stop()
		game.effects.clear()
		game.play = paused_round
		paused_round = null
		dress()
		game.stage.refresh(start_ms,game.play.result(start_ms))
		game.screen = Mode.PAUSE
		game.refresh_ui()
		return
	if game.screen==Mode.COUNTDOWN:
		game.sound.stop()
		game.screen = Mode.PAUSE
		game.refresh_ui()
		return
	# 목숨이 다 된 판은 되감지 않고 그대로 결과로 간다.
	if game.screen != Mode.PLAY or game.play.fell_at>=0:
		return
	var ms := elapsed()
	start_ms = game.play.start if game.play.practice>=0 else game.play.resume_at(ms)
	if game.shorts.active:
		start_ms = maxi(start_ms,game.play.start)
	if game.encore_mode:
		start_ms = maxi(start_ms,game.play.bar_times[game.encore.wave_start_bar])
	game.play.pause_at(start_ms,ms)
	game.effects.clear()
	game.sound.stop()
	game.screen = Mode.PAUSE
	game.refresh_ui()

func update_countdown() -> void:
	var left := count_until-Time.get_ticks_msec()
	# 첫 박에 바로 치는 연습과 특집은 마지막 준비 박 안에서 재생 시계로 넘긴다.
	# 아직 남은 시간만큼 반주도 앞에서 시작하므로 첫 타의 빠른 쪽 판정도 열려 있다.
	if (game.play.short_take or not game.play.lessons.is_empty()) and game.play.continuous and start_ms==game.play.start and game.stage.count_to==start_ms and left<=game.play.window_ms+80:
		start_ms -= roundi(maxi(left,0)*game.encore.encore_speed)
		resume(true)
	elif left<=0:
		resume(true)
	else:
		# 남은 실제 시간을 곡의 시간으로 바꿔 첫 타까지 이어서 예고한다.
		var at := start_ms-roundi(left*game.encore.encore_speed)
		game.voice.calls.advance(at,game.sound)
		game.hud.beats.refresh(game.play,at,game.stage.reduced,start_ms)
		if game.play.continuous:
			game.stage.refresh(at,game.play.live_result(at))
			game.play_hud.update_ring(at)
			game.play_hud.refresh_countdown(at)
		else:
			game.hud.countdown.refresh(left,count_interval(),game.stage.reduced)
		if count_beat!=game.hud.countdown.remaining:
			count_beat = game.hud.countdown.remaining
			if game.voice.calls.free_at(at,250):
				game.sound.effect("count")
