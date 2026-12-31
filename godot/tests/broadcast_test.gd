extends SceneTree

# 현실 시간 편성(schedule.gd), 결과 구간 성공률 그래프(graph.gd), 방구석 2인 교대 모드(coop_mode)를 검사한다.
const Schedule = preload("res://game/schedule.gd")
const Graph = preload("res://game/graph.gd")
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
	var file := "user://broadcast-test-%d.cfg"%Time.get_ticks_usec()
	var game = preload("res://main.tscn").instantiate()
	game.records = Records.new(file)
	game.motion_file = file+".motion"
	root.add_child(game)
	game.set_process(false)

	# 1. 현실 시간 편성표 확인 (모닝 · 점심 · 심야 · 정규)
	check(Schedule.slot(8).id == "morning" and Schedule.slot(8).badge.contains("모닝"),"아침 8시 모닝 생방송")
	check(Schedule.slot(12).id == "lunch" and Schedule.slot(12).badge.contains("점심"),"낮 12시 점심 특선")
	check(Schedule.slot(23).id == "night" and Schedule.slot(23).tint.a > 0.1,"밤 23시 심야 야식 방송과 밤하늘 톤")
	check(Schedule.slot(1).id == "night","새벽 1시 심야 편성 유지")
	check(Schedule.slot(16).id == "normal" and Schedule.slot(16).badge == "","오후 4시 정규 편성")
	game.slot_hour = 23
	game.home(0)
	check(game.hud.has("slot_badge") and game.hud.slot_badge.text.contains("심야"),"홈 TV 화면에 심야 편성 뱃지 표시")
	game.begin(false)
	check(game.effects.slot_tint.a > 0.1 and not game.effects.slot_chats.is_empty(),"심야 생방송 시 배경 톤과 심야 댓글 활성화")

	# 2. 결과 구간 성공률 그래프 + 추천 구간 점프
	# 1~12구간 전부 맞히고 13구간(index 12)만 놓침
	for n in game.play.notes:
		if not n.demo and game.play.group_of(n.at) != 12:
			game.play.tap(n.at, 1, n.kind == "up")
	game.finish()
	check(game.mode=="result" and game.hud.has("details") and not game.hud.has("graph"),"결과 요약은 기록 보기로 연결")
	game.hud.details.pressed.emit()
	check(game.mode == "result" and game.hud.has("graph"),"결과 화면에 구간 성공률 그래프 표시")
	check(game.hud.graph.points.size() == 14,"14개 구간 성공률 기록")
	check(game.hud.graph.worst_bar == 12,"가장 감점이 큰 13구간을 추천 지점으로 표시")
	check(game.hud.graph.peak_bar == 11,"최고 콤보 구간 기록")
	check(game.hud.graph.points.slice(11)==[100.0,0.0,100.0],"한 구간을 놓친 뒤 다음 구간에서 회복")
	# 그래프에서 추천 구간 점프 시그널 발생 -> 해당 구간 연습으로 이동
	game.hud.graph.jump_practice.emit(game.hud.graph.worst_bar)
	check(game.mode == "countdown" and game.play.practice == 12,"그래프 클릭으로 추천 구간 연습 바로 진입")
	game.exit_practice()
	check(game.mode == "result","연습 종료 후 결과로 복귀")

	# 3. 방구석 2인 교대 생방송 (1P / 2P 릴레이)
	game.stage.pivot_offset = game.stage.size*0.5
	game.slot_hour = 16
	game.home(0)
	check(game.stage.get_transform().origin.is_equal_approx(game.hud.screen.position),"타격 후 TV 복귀 시 무대가 화면 왼쪽 위에 맞는다")
	game.hud.options.pressed.emit()
	check(game.hud.has("coop") and not game.coop_mode,"방송 방식에 2인 교대 전환 버튼 기본 끔")
	check(game.hud.coop.size.y>=44,"교대 버튼을 한 손으로 누를 수 있는 높이")
	game.hud.coop.pressed.emit()
	check(game.coop_mode and game.hud.coop.text == "2인 교대","2인 교대 모드 켜기")
	var saved_best: float = game.records.best(0)
	game.begin(false)
	game.update_play(2050)
	check(game.hud.turn.text=="1P 준비!","1P 시범 때 교대 예고")
	game.update_play(4050)
	check(game.hud.turn.text == "1P 차례!","1구간은 1P 차례 안내")
	game.update_play(6050)
	check(game.hud.turn.text=="2P 준비!","2P 시범 때 교대 예고")
	game.update_play(8050)
	check(game.hud.turn.text == "2P 차례!","2구간은 2P 차례 안내")
	# 1P(짝수 구간)만 전부 맞히고 2P(홀수 구간)는 놓침
	game.begin(false)
	for n in game.play.notes:
		if not n.demo and game.play.group_of(n.at) % 2 == 0:
			game.play.tap(n.at, 1, n.kind == "up")
	game.finish()
	var bs: Dictionary = game.scores[0].bar_stats
	check(bs.p1_hits == bs.p1_total and bs.p2_hits == 0 and bs.p2_total > 0,"2인 교대 1P/2P 개별 성공 집계")
	check(game.news.contains("1P") and game.news.contains("2P"),"2인 생방송 결과 헤드라인 표시")
	check(game.records.best(0) == saved_best,"2인 교대 플레이는 1인 최고 기록을 덮어쓰지 않는다")

	game.sound.stop()
	game.free()
	await create_timer(0.5).timeout
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file+".motion"))
	print("편성·그래프·2인 검사 %d개 중 %d개 실패"%[checks,failed])
	quit(1 if failed else 0)
