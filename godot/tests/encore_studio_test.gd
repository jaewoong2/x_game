extends SceneTree

# 마지막 8초 2박 핑퐁 앙코르, 무한 앙코르(3라이프 가속 서바이벌), 예능 제작실 1호 '음향실 삐— 처리!'를 검사한다.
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
	game.hud.options.pressed.emit()

	# 1. 홈 특집 메뉴에 무한 앙코르 & 제작실: 삐처리! 버튼 존재
	check(game.hud.has("encore") and game.hud.has("studio"),"특집 메뉴에 무한 앙코르와 제작실 버튼 표시")

	# 2. 예능 제작실 1호 '음향실 삐— 처리!' & 2박 핑퐁 앙코르 검사
	game.hud.studio.pressed.emit()
	check(game.mode == "play" and game.studio_mode and game.play.is_studio,"제작실 삐처리 스테이지 시작")
	check(game.play.bpm == 124 and game.play.patterns.size() == 16,"제작실 124 BPM, 16구간")
	check(game.play.total == 44 and game.sound.studio_tune.size() == 44,"제작실 44개 동작과 멜로디 일치")
	check(absf(game.sound.music.stream.get_length() - 58.06) < 0.15,"제작실 음원 길이 58.06초")
	check(game.sound.hold_sound == game.sound.FX.bleep,"제작실 홀드 사운드는 1kHz 삐— 검열음")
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
	game.press(hold_note.at, 1, false)
	check(game.play.active >= 0 and game.sound.pull >= 0,"해골 멘트에서 삐— 검열음 시작")
	game.update_play(hold_note.at + 200)
	await process_frame
	game.press(rel_note.at, 1, true)
	check(game.play.active < 0 and game.sound.pull < 0,"빈 원에서 떼면 삐— 검열음 종료")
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
	var album = buttons.call().filter(func(n):return n.text=="기념 앨범 보기")
	check(album.size()==1 and game.picked()==5,"제작실 결과는 특집에 머무른다")
	album[0].pressed.emit()
	check(game.mode=="album" and game.selected==-1,"잘못된 푸딩 엔딩 대신 앨범 목록")
	game.close_album()
	game.records.data.erase_section("0")

	# 3. 무한 앙코르 (3라이프 · 웨이브 가속 · 방송사고 3회 강제 종영)
	game.home(5)
	game.hud.options.pressed.emit()
	game.hud.encore.pressed.emit()
	check(game.mode == "play" and game.encore_mode and game.encore_lives == 3 and game.encore_wave == 1,"무한 앙코르 3라이프 1웨이브 시작")
	check(game.effects.encore_lives == 3 and is_equal_approx(game.sound.music.pitch_scale, 1.0),"생명 표시와 초기 배속 1.0")
	# 1웨이브 돌파 -> 2웨이브 가속 진입
	for n in game.play.notes:
		if not n.demo:
			game.play.tap(n.at, 1, n.kind == "up")
	game.next_encore_wave(game.play.ending_ms)
	check(game.encore_wave == 2 and game.encore_bars == 14 and game.encore_speed > 1.05,"2웨이브 진입 시 14구간 누적 및 가속")
	check(game.sound.music.pitch_scale > 1.05 and game.effects.wave_text.contains("WAVE 2"),"음악 배속과 웨이브 배너 갱신")
	# 응답 구간에서 3번 헛쳐서 방송사고 3회 -> 즉시 강제 종영
	var resp_t: int = roundi(game.play.bar_starts[0] + game.play.bar_spans[0] * 0.5 + 100)
	game.press(resp_t, 1, false)
	check(game.encore_lives == 2 and game.mode == "play","1회 방송사고 -> 2라이프")
	game.press(resp_t + 50, 1, false)
	check(game.encore_lives == 1 and game.mode == "play","2회 방송사고 -> 1라이프")
	game.press(resp_t + 100, 1, false)
	check(game.encore_lives == 0 and game.encore_failed and game.mode == "result","3회 방송사고 -> 즉시 강제 종영")
	check(int(game.records.best(6, "bars")) == 14 and game.records.count() == 0,"무한 앙코르 최고 돌파 구간 분리 저장")

	var retry = buttons.call().filter(func(n):return n.text=="앙코르 재도전")
	check(retry.size()==1 and buttons.call().size()==2,"앙코르 재도전은 한 곳만 표시")
	retry[0].pressed.emit()
	check(game.encore_mode and game.encore_lives==3 and game.encore_wave==1 and game.encore_speed==1.0,"앙코르 재시작은 3목숨과 첫 속도로 복귀")
	game.sound.stop()
	game.free()
	await create_timer(0.6).timeout
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file+".motion"))
	print("앙코르·제작실 검사 %d개 중 %d개 실패"%[checks,failed])
	quit(1 if failed else 0)
