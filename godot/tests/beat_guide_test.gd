extends SceneTree

const Round = preload("res://game/round.gd")
const Cast = preload("res://game/cast.gd")
const Guide = preload("res://game/beat_guide.gd")
const Beats = preload("res://game/ui/beats.gd")
const Ring = preload("res://game/ui/beat_ring.gd")
const Difficulty = preload("res://game/difficulty.gd")
const Content = preload("res://game/show_content.gd")
const Catalog = preload("res://game/show_catalog.gd")
const Records = preload("res://game/records.gd")
const TOTAL := [68,76,74,84,90]
var failed := 0
var checks := 0

class HapticProbe extends "res://game/effects.gd":
	var pulses: Array[Vector2] = []

	func buzz(ms: int, strength: float) -> void:
		pulses.append(Vector2(ms,strength))

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		printerr("실패  ",label)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var game = preload("res://main.tscn").instantiate()
	var path := "user://guide-test-%d"%OS.get_process_id()
	game.records = Records.new(path+".cfg")
	game.motion_file = path+".motion"
	game.sponsor.path = path+".sponsor"
	root.add_child(game)
	game.set_process(false)
	for ch in Catalog.REGULAR:
		game.records.data.set_value(str(ch),"rating",75)
	for ch in Catalog.REGULAR:
		game.records.data.set_value("tickets","count",5)
		check_show(game,ch)
	game.session.relay = false
	game.home(Catalog.Track.MOCHI)
	game.begin(false)
	var early: int = game.play.intro_ms-70
	game.press(early,1,false)
	game.update_play(early)
	check(game.stage.demo_notes().is_empty() and game.play.notes[0].hit==early and game.play.feedback=="fast","첫 떡메를 일찍 맞히면 실제 반동으로 교대")
	check_beats(game)
	check_ring(game)
	check_feedback(game)
	game.sound.stop()
	await process_frame
	await create_timer(0.3).timeout
	game.queue_free()
	await create_timer(0.3).timeout
	for ext in [".cfg",".motion",".sponsor"]:
		if FileAccess.file_exists(path+ext):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path+ext))
	print("정규 박자 가이드 검사 %d개 중 %d개 실패"%[checks,failed])
	quit(int(failed>0))

func check_feedback(game: BroadcastGame) -> void:
	game.records.data.set_value("tickets","count",5)
	game.home(Catalog.Track.PUDDING)
	game.session.relay = false
	game.guide = true
	game.begin(false)
	var dots: Beats = game.hud.beats
	var notes := game.play.notes
	var first: int = notes[0].at
	game.press(first,1,false)
	game.update_play(first)
	check(dots.visible and dots.success and dots.stamp_at==first and dots.stamped_note==first,"정확한 박에 성공 표시")
	var late: int = notes[1].at+notes[1].window_ms+1
	game.update_play(late)
	check(not dots.success and dots.stamp_at==late and game.effects.echo_at>0,"놓친 박에 실패 표시와 두 번째 진동 예약")
	game.stage.reduced = true
	var fast: int = notes[2].at-70
	game.press(fast,1,false)
	game.update_play(fast)
	check(dots.success and dots.still and dots.stamp_at==fast and game.effects.echo_at==0,"이른 성공도 초록색, 동작 줄이기와 이전 진동 취소")
	game.home(Catalog.Track.PUDDING)
	game.begin(true)
	game.update_play(first+1)
	check(game.hud.beats.stamp_at<0 and game.effects.echo_at==0 and not game.hud.has("rating"),"자동 보기에는 도장·진동·시청률 없음")

	var probe := HapticProbe.new()
	root.add_child(probe)
	probe.haptic(true,false)
	probe.haptic(true,true)
	check(probe.pulses.size()==2 and probe.pulses[0].x<probe.pulses[1].x and probe.pulses[0].y<probe.pulses[1].y,"정확한 입력은 더 또렷하게 한 번")
	probe.haptic(false,false)
	var due := probe.echo_at
	probe.tick_haptic(due-1)
	check(probe.pulses.size()==3 and probe.pulses[2].x>probe.pulses[1].x,"실패 시 묵직한 첫 진동")
	probe.tick_haptic(due)
	probe.tick_haptic(due+1)
	check(probe.pulses.size()==4 and probe.pulses[3].y<probe.pulses[2].y,"짧은 여운은 한 번만")
	probe.haptic(false,false)
	probe.tick_haptic(probe.echo_at+100)
	check(probe.pulses.size()==5 and probe.echo_at==0,"늦어진 진동 생략")
	probe.haptic(false,false)
	probe.clear()
	check(probe.echo_at==0,"일시정지 시 진동 예약 취소")
	probe.free()

func check_show(game: BroadcastGame, ch: int) -> void:
	var show: Dictionary = game.shows[ch]
	var name: String = show.short+" "
	game.home(ch)
	game.session.relay = false
	game.stage.reduced = false
	game.stage.keep_guide = false
	game.guide = false
	game.begin(false)
	var play: Round = game.play
	var old := Round.new(show)
	check(play.continuous and play.total==TOTAL[ch] and play.notes.size()==play.total and play.result().hits==0,name+"첫 박부터 직접 입력")
	check(play.ending_ms==old.ending_ms and play.finish_ms==old.finish_ms and play.end==old.end,name+"결말 유지")
	check(game.sound.tune.size()==play.total and game.sound.music.stream.resource_path==Content.song(ch,true) and absf(game.sound.music.stream.get_length()*1000-play.end)<1,name+"반주와 입력 수")
	var first := play.note_times[0]
	var card = game.hud.countdown
	game.update_play(0)
	check(card.visible and card.text=="준비",name+"재생 직후 준비")
	check(game.sound.beat_cues and game.hud.judge.text=="톡에 준비, 딱에 눌러요!",name+"낮은 예고와 높은 접점 안내")
	game.muted = true
	game.update_play(10)
	check(game.hud.judge.text=="원이 겹치면 눌러요!",name+"무음에서는 원으로 안내")
	game.muted = false
	for left in [4,3,2,1]:
		var ms := first-roundi(play.beat_ms*left)
		game.update_play(ms)
		check(card.visible and card.text==("준비" if left==4 else str(left)) and not game.hud.turn.visible,name+"전주 %d박"%left)
		game.press(ms,1,false)
		if left!=4:
			var demo := game.stage.demo_notes()
			var age: int = game.stage.pose().age if ch==0 else Cast.motion(play,ms,false,demo).age
			check(age==0 and Cast.cue_at(play,ms,false,demo)==Cast.Cue.BEAT,name+"시범 접점 %d"%left)
	check(play.result().hits==0 and play.penalties.is_empty() and play.live_result(play.intro_ms).lives==5,name+"시범 중 입력은 점수와 목숨에 영향 없음")
	game.update_play(first)
	check(card.visible and card.text=="시작!" and game.stage.demo_notes().is_empty(),name+"시작과 함께 시범 종료")
	var prep := first-roundi(play.beat_ms*0.8)
	if ch!=Catalog.Track.PUDDING:
		check(Cast.cue_at(play,prep,true)==Cast.Cue.READY and Cast.cue_at(play,prep)==Cast.Cue.REST,name+"뒤가 먼저 준비")
		check(Cast.cue_at(play,first-100)==Cast.Cue.READY and Cast.cue_at(play,first)==Cast.Cue.BEAT,name+"앞 동작과 접점")
	game.update_play(first-200)
	var ring: Ring = game.hud.ring
	check(ring.visible and ring.action==Ring.Action.TAP and ring.radius>Ring.TARGET and ring.mouse_filter==Control.MOUSE_FILTER_IGNORE,name+"박자 원은 터치를 가로채지 않음")
	game.update_play(first)
	check(ring.visible and ring.radius==Ring.TARGET,name+"첫 타에 두 원이 겹침")
	check(not game.hud.turn.visible and not game.hud.beats.visible,name+"교대와 점 없이 시작")
	var good := true
	for i in play.notes.size():
		var n := play.notes[i]
		if i>0:
			check(n.at-play.notes[i-1].at<=1501,name+"입력 간격 1.5초 이내")
		good = good and n.order==i and not n.demo
		if n.kind=="down":
			var up := play.notes[i+1]
			good = good and Cast.cue_at(play,n.at-120,true)==Cast.Cue.HOLD_READY
			good = good and Cast.cue_at(play,up.at-100,true)==Cast.Cue.RELEASE_READY
			good = good and Cast.cue_at(play,up.at,true)==Cast.Cue.RELEASE
			good = good and Guide.cover(play,n.at)==0 and Guide.cover(play,up.at)==0
		game.press(n.at,1,n.kind=="up")
		game.update_play(n.at)
		good = good and ring.visible and ring.radius==Ring.TARGET
	check(good,name+"음높이 순서와 꾹·떼기 예고")
	check(not card.visible,name+"시작 글씨 사라짐")
	check(play.result().exact==TOTAL[ch] and play.result().rating==100 and play.bar_stats().points.all(func(p): return p==100),name+"전 구간 직접 입력 만점")
	var when := play.turn_at(1)+100
	game.stage.t = when
	check(game.stage.guide_cover()==1,name+"두 마디 성공 후 가림")
	game.stage.keep_guide = true
	check(game.stage.guide_cover()==0,name+"계속 보기")
	game.stage.keep_guide = false
	game.stage.reduced = true
	check(game.stage.guide_cover()==0,name+"동작 줄이기")
	game.stage.reduced = false
	check(Guide.cover(play,play.bar_times[2])==0 and Guide.cover(play,play.finish_ms)==0,name+"새 패턴과 피니시 복귀")
	var pos := play.note_times.bsearch(play.turn_at(1))
	var missed := play.note_times[pos]
	play.rewind(missed)
	var limit := missed+play.window_ms
	check(Guide.cover(play,limit)>0.9 and Guide.cover(play,limit+ceili(play.step_ms))==0,name+"놓친 뒤 반 박 안에 복귀")
	var combined := PackedInt32Array()
	var count := 0
	for group in play.patterns.size():
		var part := Round.new(show,false,group,false,true)
		if group in [3,7,10]:
			check(part.total>=4,name+"%d구간도 마디마다 두 타 이상"%(group+1))
		combined.append_array(part.note_times)
		check(part.total==play.group_total(group) and part.notes.front().order==count and part.notes.back().order==count+part.total-1 and Guide.cover(part,part.turn_at(group))==0,name+"연습 %d구간"%(group+1))
		count += part.total
	check(combined==play.note_times and count==play.total,name+"연습과 본방 동일")
	game.home(ch)
	game.practice(1)
	check(game.clock.count_beat==4 and game.play.continuous and game.hud.countdown.text=="준비",name+"연습 준비 네 박")
	game.stage.reduced = true
	var rest := game.play.note_times[0]-game.play.start
	game.clock.count_until = Time.get_ticks_msec()+roundi(game.play.beat_ms*2.9)-rest
	game.clock.update_countdown()
	check(game.hud.countdown.text=="3" and game.hud.countdown.scale==Vector2.ONE and not game.stage.demo_notes().is_empty(),name+"동작 줄이기는 시범과 숫자만 유지")
	game.stage.reduced = false
	if game.play.note_times[0]==game.play.start:
		check(Cast.cue_at(game.play,game.stage.t,true)==Cast.Cue.REST,name+"카운트 시작은 대기")
		game.clock.count_until = Time.get_ticks_msec()+roundi(game.play.beat_ms*0.8)
		game.clock.update_countdown()
		check(Cast.cue_at(game.play,game.stage.t,true)==Cast.Cue.READY,name+"마지막 카운트에 첫 타 예고")
		check(game.hud.ring.visible and game.hud.ring.counting and game.hud.countdown.text=="1" and game.hud.countdown.visible,name+"큰 숫자와 첫 박자 원을 함께 표시")
	game.resume()
	game.update_play(game.play.start+10)
	check(game.hud.beats.visible and game.hud.beats.responding,name+"연습 첫 박부터 박자 점")
	game.home(ch)
	game.session.relay = true
	game.begin(false)
	check(not game.sound.beat_cues and not game.play.continuous and game.play.total==old.total and game.play.notes[0].demo and game.sound.music.stream.resource_path==Content.song(ch),name+"2인 교대 유지")
	game.update_play(game.play.notes[0].at)
	check(not game.hud.ring.visible,name+"2인 시범에는 박자 원 숨김")
	game.update_play(game.play.notes.filter(func(n): return not n.demo)[0].at)
	check(game.hud.ring.visible,name+"2인 응답에는 박자 원 표시")
	var last_demo: int = game.play.notes.filter(func(n): return n.demo)[game.play.patterns[0].length()-1].at
	game.hud.ring.prepare(game.play,last_demo+Ring.CONTACT_MS+10,false,0)
	check(game.hud.ring.modulate.a<0.2,name+"시범이 끝난 직후 원은 흐리게 시작")

func check_beats(game: BroadcastGame) -> void:
	game.session.relay = false
	game.home(Catalog.Track.MOCHI)
	game.practice(5)
	var dots: Beats = game.hud.beats
	var start := game.play.start
	game.clock.count_until = Time.get_ticks_msec()+250
	game.clock.update_countdown()
	check(dots.visible and dots.x_at(start)>Beats.TARGET and dots.mouse_filter==Control.MOUSE_FILTER_IGNORE,"연습 준비 중 첫 타가 오른쪽에서 접근")
	game.resume()
	dots = game.hud.beats
	game.update_play(start)
	check(dots.x_at(start)==Beats.TARGET,"첫 타와 고정 원이 일치")
	var turn := game.play.turn_at(5)
	game.update_play(turn-125)
	var before := dots.x_at(turn)
	game.update_play(turn+125)
	check(is_equal_approx(before-Beats.TARGET,Beats.TARGET-dots.x_at(turn)) and before>Beats.TARGET,"차례 경계 앞뒤로 반 박 안에서도 일정하게 이동")
	check(game.play.note_times[dots.first_note]==turn,"이전 꾹이 지나간 뒤 다음 꾹부터 표시")
	game.update_play(turn+750)
	check(game.play.note_times[dots.first_note]==turn and dots.x_at(turn)<0,"화면을 벗어난 꾹도 떼기까지 선을 유지")
	dots.refresh(game.play,turn-250,true,turn)
	check(dots.x_at(turn)<Beats.TARGET+Beats.PITCH/2 and game.play.note_times[dots.first_note]==turn,"동작 줄이기에서 이동 거리 단축, 되감은 구간 앞 음표 제외")
	dots.refresh(game.play,turn,true,turn)
	check(dots.x_at(turn)==Beats.TARGET,"동작 줄이기에서도 같은 시각에 도착")

func check_ring(game: BroadcastGame) -> void:
	game.session.relay = false
	game.home(Catalog.Track.MOCHI)
	game.practice(4)
	game.resume()
	var play := game.play
	var ring: Ring = game.hud.ring
	var down := play.first_hold
	var up := play.note_times[play.note_times.bsearch(down)+1]
	game.update_play(down-250)
	var before := ring.radius
	game.update_play(down-100)
	check(ring.action==Ring.Action.HOLD and ring.radius<before and ring.radius>Ring.TARGET,"꾹 예고가 좁아짐")
	game.press(down,1,false)
	game.update_play((down+up)/2)
	check(ring.visible and ring.fill==0.5 and ring.action==Ring.Action.HOLD,"누른 길이만큼 원을 채움")
	game.update_play(up-play.window_ms)
	check(ring.action==Ring.Action.RELEASE and game.hud.judge.text=="지금 떼요!","떼기 안내와 자막이 동시에 바뀜")
	game.press(up,1,true)
	game.update_play(up)
	check(ring.radius==Ring.TARGET and ring.fill==1,"떼는 박에 원이 닫힘")
	play.rewind(play.start)
	game.update_play(up)
	check(not ring.visible,"꾹을 놓치면 떼기 생략")
	play.rewind(play.start)
	game.press(down,1,false)
	game.press(down+100,1,true)
	game.update_play(up-100)
	check(not ring.visible,"일찍 떼면 떼기 생략")
	game.pause()
	game.hud.cues.pressed.emit()
	game.hud.list_items[0].pressed.emit()
	game.beat_ring = true
	game.load_motion()
	game.resume()
	check(not game.beat_ring and not game.hud.has("ring") and game.hud.beats.visible,"일시정지에서 안내를 꺼도 연습 점 유지")
	game.home(0)
	game.settings()
	game.hud.cues.pressed.emit()
	game.hud.list_items[1].pressed.emit()
	check(game.beat_ring and not game.guide and not game.stage.keep_guide and game.hud.cues.state=="기본","기본은 박자 원만")
	game.home(0)
	game.session.tier = Difficulty.Tier.PRO
	game.begin(false)
	check(not game.hud.has("ring"),"프로 PD에는 박자 원 없음")
	game.pause()
	check(not game.hud.has("cues") and not game.hud.has("timing"),"프로 PD에서는 박자 안내와 판정 설정 숨김")
	game.session.tier = Difficulty.Tier.NORMAL
	game.home(Catalog.Track.REMIX)
	game.begin(true)
	check(game.hud.has("ring"),"리믹스도 첫 박부터 박자 원으로 안내")
