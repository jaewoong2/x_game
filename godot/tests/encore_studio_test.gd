extends SceneTree

# 마지막 8초 2박 핑퐁 앙코르, 무한 앙코르(3라이프 가속 서바이벌), 예능 제작실 1호 '음향실 삐— 처리!'를 검사한다.
const Difficulty = preload("res://game/difficulty.gd")
const Round = preload("res://game/round.gd")
const Records = preload("res://game/records.gd")
var checks := 0
var failed := 0

func _initialize():
	run.call_deferred()

func check(ok: bool, title: String):
	checks += 1
	if not ok:
		failed += 1
		printerr("실패  ",title)

func run():
	var file := "user://encore-studio-test-%d.cfg"%Time.get_ticks_usec()
	var game = preload("res://main.tscn").instantiate()
	game.records = Records.new(file)
	game.motion_file = file+".motion"
	root.add_child(game)
	game.set_process(false)
	game.home(5)
	game.options()
	check(game.hud.encore.disabled and not game.records.unlocked(7),"신규 기록에는 특집 잠금")
	game.start_encore()
	game.start_studio()
	game.start_remix()
	game.practice(0)
	check(game.mode=="options","직접 호출과 연습도 해금 전에 차단")
	game.records.data.set_value("1","rating",50.0)
	game.records.data.set_value("2","rating",49.9)
	check(not game.records.unlocked(7),"직장인 50%, 찹쌀떡 49.9%는 제작실 잠금")
	game.records.data.set_value("2","rating",50.0)
	check(game.records.unlocked(7) and not game.records.unlocked(5),"찹쌀떡 50%로 제작실만 해금")
	game.begin(true)
	game.finish()
	game.next_channel()
	check(game.mode=="options" and not game.records.unlocked(5),"미리 보기로 리믹스 잠금을 건너뛰지 않음")
	game.records.data.set_value("4","rating",50.0)
	check(game.records.unlocked(5) and not game.records.unlocked(6),"김밥 50%로 리믹스 해금")
	game.records.data.set_value("5","rating",50.0)
	game.home(5)
	game.hud.options.pressed.emit()

	# 1. 앙코르는 특집 메뉴에, 제작실은 홈에 있다.
	check(game.hud.has("encore") and not game.hud.has("studio"),"특집 메뉴에는 앙코르만 표시")

	# 2. 예능 제작실 1호 '음향실 삐— 처리!' & 2박 핑퐁 앙코르 검사
	game.go_back()
	game.hud.bands[1].pressed.emit()
	check(game.mode=="home" and game.studio_mode and game.dial.slots==6 and game.records.unlocked(7) and not game.records.unlocked(8),"제작실 여섯 방 가운데 첫 방만 열림")
	game.begin(false)
	check(game.mode == "play" and game.studio_mode and game.play.is_studio,"제작실 삐처리 스테이지 시작")
	game.play.hearts = false   # 치지 않고 건너뛰는 검사라 목숨을 끈다
	check(game.play.bpm == 116 and game.play.patterns.size() == 16,"제작실 116 BPM, 16구간")
	check(game.play.total == 80 and game.sound.tune.size() == 80,"제작실 80개 동작과 멜로디 일치")
	check(absf(game.sound.music.stream.get_length() - 62.07) < 0.15,"제작실 음원 길이 62.07초")
	check(game.sound.hold_sound == game.sound.FX.bleep,"제작실 홀드 사운드는 삐— 검열음")
	# 1~12구간은 4박(8스텝), 13~16구간은 2박 핑퐁 앙코르(4스텝)
	check(game.play.bar_steps[0] == 8 and not game.play.is_pingpong(roundi(game.play.bar_starts[0]) + 10),"초반 구간은 4박")
	var pp_start: int = roundi(game.play.bar_starts[12])
	check(game.play.bar_steps[12] == 4 and game.play.is_pingpong(pp_start + 10),"마지막 4구간은 2박 핑퐁 앙코르")
	game.guide = true
	game.refresh_ui()
	var monitor: Rect2 = game.stage.studio_cast.layout(game.stage.size, game.play, true).mon
	check(game.hud.beats.visible and monitor.position.y - 6 >= game.hud.beats.get_rect().end.y, "제작실 모니터가 박자 안내 아래에 표시됨")
	game.update_play(pp_start + 10)
	check(game.hud.beats.half_slots == 4,"2박 핑퐁 구간에서 박자 안내도 2박으로 압축")
	# 홀드 삐— 소리 재생/정지 및 무대 렌더링 확인
	var hold_note = null
	var rel_note = null
	for i in game.play.notes.size():
		var n = game.play.notes[i]
		if not n.demo and n.kind == "down":
			hold_note = n
			rel_note = game.play.notes[i + 1]
			break
	game.guide = false
	game.motion_mode = 1
	game.apply_motion()
	game.refresh_ui()
	game.press(hold_note.at, 1, false)
	check(game.play.active >= 0 and game.sound.pull >= 0,"빨간 말풍선에서 삐— 검열음 시작")
	game.update_play(rel_note.at-180)
	check(not game.hud.beats.visible and not game.hud.judge.visible and game.stage.studio_cast.hold_prompt(game.play,game.stage.t,game.stage.Cast.motion(game.play,game.stage.t))=="떼기 준비","박자 점 없이 떼기 반 박 전 예고")
	game.update_play(rel_note.at-30)
	check(not game.hud.judge.visible and game.stage.studio_cast.hold_prompt(game.play,game.stage.t,game.stage.Cast.motion(game.play,game.stage.t))=="지금 떼요!","정확 구간에서 떼기 신호")
	await process_frame
	game.press(rel_note.at, 1, true)
	check(game.play.active < 0 and game.sound.pull < 0,"빈 원에서 떼면 삐— 검열음 종료")
	game.practice(4)
	check(game.play.continuous and game.play.total==6 and game.clock.count_beat==4,"음향실 연습은 네 박 준비 후 두 마디 모두 입력")
	game.resume()
	game.finish()
	var labels: Array = game.ui.get_children().filter(func(n):return n is Label).map(func(n):return n.text)
	check("쿵" in labels and "꾹" in labels and "떼기" in labels,"제작실 연습 결과 동작명")
	# 제작실 완주 및 결과 확인 (본편 스티커/해금 무영향)
	game.start_studio(false)
	for n in game.play.notes:
		if not n.demo:
			game.press(n.at, 1, n.kind == "up")
	game.update_play(game.play.ending_ms + 100)
	check(game.hud.has("special"),"제작실 90% 이상 특별 엔딩 표시")
	game.finish()
	check(game.mode == "result" and game.records.best(7) == 100.0 and game.records.count() == 0,"제작실 기록 분리 저장")

	# 이전 본편 기록이 있어도 제작실 결과에서 다른 채널의 엔딩을 열지 않는다.
	game.records.data.set_value("0","rating",96.2)
	game.refresh_ui()
	var buttons := func(): return game.ui.get_children().filter(func(n):return n is Button)
	var forward = buttons.call().filter(func(n):return n.text=="다음 방송" and n.get_child_count()==1 and n.get_child(0).text=="자막실 · 시청권 -1")
	check(forward.size()==1 and game.picked()==6,"음향실 결과에서 다음 자막실을 안내한다")
	game.open_news()
	var card = game.hud.preview.get_child(0).get_child(0)
	check(card.station=="CH.07" and card.tag=="단독" and card.art.atlas==game.reward_art(7,true).atlas,"제작실 100%의 단독 기사와 엔딩 그림")
	game.go_back()
	game.go_back()
	check(game.mode=="home" and game.picked()==6 and game.dial.slots==6,"결과에서 제작실 다이얼로 복귀")
	game.hud.album.pressed.emit()
	check(game.mode=="album" and game.selected==-1,"잘못된 푸딩 엔딩 대신 앨범 목록")
	game.close_album()
	game.records.data.erase_section("0")

	# 3. 무한 앙코르 (3라이프 · 웨이브 가속 · 방송사고 3회 강제 종영)
	game.home(5)
	game.hud.options.pressed.emit()
	game.hud.coop.pressed.emit()
	check(game.coop_mode,"특집 메뉴 2인 교대 선택")
	game.hud.encore.pressed.emit()
	game.update_play(game.play.end-1)
	check(game.encore_lives==3 and game.play.practice==0,"앙코르 연습 중 실수는 제외")
	game.hud.skip_lessons.pressed.emit()
	check(not game.coop_mode and game.session.relay,"무한 앙코르는 1인 전용, 교대 선택 보존")
	var pitch: float = game.sound.note_pitch(0)
	check(game.mode == "play" and game.encore_mode and game.encore_lives == 3 and game.encore_wave == 1,"무한 앙코르 3라이프 1웨이브 시작")
	check(game.effects.encore_lives == 3 and is_equal_approx(game.sound.music.pitch_scale, 1.0),"생명 표시와 초기 배속 1.0")
	# 1웨이브 돌파 -> 2웨이브 가속 진입
	for n in game.play.notes:
		if not n.demo:
			game.play.tap(n.at, 1, n.kind == "up")
	game.next_encore_wave(game.play.ending_ms)
	check(game.encore_wave == 2 and game.encore_bars == 16 and game.encore_speed > 1.05,"2웨이브 진입 시 16구간 누적 및 가속")
	check(game.sound.music.pitch_scale > 1.05 and game.effects.wave_text.contains("WAVE 2"),"음악 배속과 웨이브 배너 갱신")
	check(is_equal_approx(game.sound.note_pitch(0),1.06*pitch),"2웨이브 응답 멜로디도 반주와 같은 배속")
	game.pause()
	var now := Time.get_ticks_msec()
	game.count_in()
	check(game.mode=="countdown" and absf(game.count_until-now-4*game.play.beat_ms/1.06)<100,"2웨이브 복귀 네 박 길이")
	game.resume()
	check(is_equal_approx(game.sound.note_pitch(0),1.06*pitch),"복귀 후에도 가속 음정 유지")
	# 첫 타를 맞히고 빈 박을 세 번 눌러도 목숨은 유지한다. 다음 세 음을 놓치면 끝난다.
	var due: Array = game.play.notes.filter(func(n): return n.at>=game.play.start)
	game.press(due[0].at,1,false)
	for gap in [180,230,280]:
		game.press(due[0].at+gap,1,false)
	check(game.encore_lives==3 and game.encore.wave_mistakes==0,"앙코르 빈 박은 실수가 아님")
	for i in range(1,4):
		game.update_play(due[i].at+due[i].window_ms+1)
		check(game.encore_lives==3-i and game.mode==("play" if i<3 else "result"),"앙코르 %d번째 놓침"%i)
	check(game.encore_failed,"세 번 놓치면 즉시 강제 종영")
	check(int(game.records.best(6, "bars")) == 16 and game.records.count() == 0,"무한 앙코르 최고 돌파 구간 분리 저장")

	var retry = buttons.call().filter(func(n):return n.text=="앙코르 재도전")
	check(retry.size()==1 and buttons.call().size()==3 and game.hud.has("share"),"앙코르 재도전은 한 곳만 표시")
	check(game.hud.back.text=="방송 선택","앙코르 결과에서 방송 선택으로 복귀 가능")
	game.guide = true
	game.session.tier = Difficulty.Tier.PRO
	retry[0].pressed.emit()
	check(game.encore_mode and game.encore_lives==3 and game.encore_wave==1 and game.encore_speed==1.0,"앙코르 재시작은 3목숨과 첫 속도로 복귀")
	var passed := 0
	var hits := 0
	var expected_lives := 3
	for wave in range(1,10):
		var rate: float = [1.0,1.06,1.12,1.18,1.22,1.22,1.22,1.22,1.22][wave-1]
		var first := 0 if wave==1 else (2 if wave==2 else 4)
		var pos: int = roundi(game.play.bar_starts[first])
		var exact: int = [55,55,55,55,55,51,47,44,44][wave-1]
		var window: int = [120,120,120,120,120,112,104,96,96][wave-1]
		var title := "웨이브 %d "%wave
		var lead: int = game.play.intro_ms if wave==1 else roundi(game.play.beat_ms)
		check(game.encore_wave==wave and game.encore.wave_start_bar==first and game.play.start==pos and game.start_ms==pos-lead,title+"첫 타 전 준비와 시크")
		if wave>1:
			game.press(pos-50,1,false)
			check(game.play.result().hits==1 and game.encore_lives==expected_lives,title+"첫 박 직전 입력 허용")
			game.play.rewind(pos)
		check(game.encore_bars==passed and game.encore_hits==hits and game.play.result().hits==0,title+"실제 구간과 성공 수만 누적")
		check(game.encore_lives==expected_lives and game.effects.encore_lives==expected_lives and game.encore.wave_mistakes==0,title+"회복과 실수 초기화")
		check(is_equal_approx(game.encore_speed,rate) and is_equal_approx(game.sound.music.pitch_scale,rate),title+"배속")
		check(is_equal_approx(game.sound.note_pitch(0),rate*pitch) and is_equal_approx(game.count_interval(),game.play.beat_ms/rate),title+"음정과 카운트다운")
		check(game.play.exact_ms==exact and game.play.window_ms==window and game.play.near_ms==window+60,title+"판정과 실수 묶음")
		check(game.guide and game.hud.beats.visible==(wave<3) and game.effects.guide==(wave<3) and not game.hud.has("pro"),title+"프로 설정과 독립된 박자 점")
		if wave>1:
			var tag: String = ["워밍업 생략","박자 점 OFF","고속 구간","최고 속도","엄격 판정 1단계","엄격 판정 2단계","엄격 판정 3단계","엄격 판정 3단계"][wave-2]
			check(game.effects.wave_text.contains(tag),title+"동작 줄이기에서도 배너 규칙 표시")
		# 시크 직후 시계가 앞 구간을 가리키더라도 복귀는 이번 웨이브 안에서 한다.
		game.start_ms = pos-500
		game.start_us = Time.get_ticks_usec()+100000
		game.pause()
		check(game.start_ms==pos,title+"복귀 하한")
		game.count_in()
		game.resume()
		check(game.play.window_ms==window and game.play.exact_ms==exact and is_equal_approx(game.sound.music.pitch_scale,rate) and game.hud.beats.visible==(wave<3),title+"복귀 판정·배속·가이드")
		if wave==9:
			break
		# 첫 실수는 15콤보로 만회하고 8차 마지막 실수는 다음 차수에도 남는다.
		var mistake := wave in [1,2,3,4,5,6,8]
		var played := 0
		for n in game.play.notes:
			if n.demo or n.at<pos:
				continue
			if mistake and played==(game.play.total-1 if wave==8 else 0):
				game.update_play(n.at+window+1)
			else:
				game.press(n.at,1,n.kind=="up")
				hits += 1
			played += 1
		check(game.play.total==played and game.play.result().hits==played-int(mistake),title+"생략한 응답 제외")
		if wave==8:
			expected_lives -= 1
		check(game.encore.wave_mistakes==int(mistake) and game.encore_lives==expected_lives,title+"피버만 한 목숨 회복")
		passed += 16-first
		game.next_encore_wave(game.play.ending_ms)
	# 9웨이브에서 첫 구간만 완료하고 다음 구간에서 프레임이 밀려 남은 두 목숨 소진.
	for n in game.play.notes:
		if not n.demo and game.play.group_of(n.at)==4:
			game.press(n.at,1,n.kind=="up")
	# 둘째 구간의 꾹은 통째로 놓쳐도 목숨 하나만 깎인다. 두 번의 꾹을 같은 프레임에서 놓친다.
	game.press(game.play.turn_at(5)+roundi(game.play.beat_ms),1,false)
	check(game.encore_failed and game.encore_bars==16+14+6*12+1 and game.encore.wave_passed==1,"9웨이브 둘째 구간의 탈락까지 완료한 구간만 계산")
	check(game.records.best(6,"bars")==103 and game.records.best(6,"wave")==9,"후반 앙코르 기록")
	game.open_news()
	var recap = game.hud.preview.get_child(0).get_child(0)
	check(recap.points==[100.0],"속보 그래프는 마지막 웨이브에서 완료한 구간만 표시")
	game.home(5)
	check(game.coop_mode and game.session.is_pro() and not game.encore_failed,"앙코르를 벗어나면 교대 선택 복원, 실패 상태 초기화")
	game.sound.stop()
	game.free()
	await create_timer(0.6).timeout
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file+".motion"))
	print("앙코르·제작실 검사 %d개 중 %d개 실패"%[checks,failed])
	quit(1 if failed else 0)
