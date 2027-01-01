extends SceneTree

# 현실 시간 편성(schedule.gd), 결과 구간 성공률 그래프(graph.gd), 방구석 2인 교대 모드(coop_mode)를 검사한다.
const Schedule = preload("res://game/schedule.gd")
const ComboText = preload("res://game/ui/combo_text.gd")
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
	var gate := Records.new(file+".gate")
	gate.data.set_value("1","rating",100)
	gate.data.set_value("2","rating",49)
	check(not gate.unlocked(7),"직장인 완주만으로 제작실이 열리지 않는다")
	gate.data.set_value("2","rating",50)
	check(gate.unlocked(7),"찹쌀떡 50%에서 제작실 해금")
	# 컷인실을 마치면 편집실과 제작실 리믹스가 함께 열린다.
	for pair in [[7,8],[8,9],[9,10],[9,11],[11,12]]:
		gate.data.set_value(str(pair[0]),"rating",49)
		check(not gate.unlocked(pair[1]),"제작실 %d 다음 방 %d 잠금"%pair)
		gate.data.set_value(str(pair[0]),"rating",50)
		check(gate.unlocked(pair[1]),"제작실 %d 다음 방 %d 해금"%pair)
	gate.data.set_value("2","rating",0)
	check(gate.unlocked(7),"이전 제작실 기록이 있으면 열린 방 유지")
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
	game.begin(false)
	check(game.effects.slot_tint.a > 0.1 and not game.effects.slot_chats.is_empty(),"심야 생방송 시 배경 톤과 심야 댓글 활성화")
	game.update_play(0)
	var icons := [game.hud.pause]
	check(icons.all(func(b):return b.size.x>=56 and b.size.y>=56 and b.get_theme_stylebox("normal") is StyleBoxEmpty and b.accessibility_name!=""),"방송 아이콘의 배경은 투명하고 누를 영역과 읽어 줄 이름이 있다")
	check(not game.hud.combo.visible and game.hud.meter.size.x==0 and game.hud.track.size.y<=4,"시작 전에는 콤보 없이 얇은 진행선만 표시")
	check(game.ui.get_children().all(func(n):return not n is Panel) and game.hud.turn.mouse_filter==Control.MOUSE_FILTER_IGNORE,"차례 이름표는 탭을 막지 않는다")
	var muted: bool = game.muted
	game.hud.pause.pressed.emit()
	var label: String = game.hud.sound.accessibility_name
	game.hud.sound.pressed.emit()
	check(game.muted!=muted and game.mode=="pause" and game.hud.sound.accessibility_name!=label,"일시정지 카드에서 음소거 전환")
	game.hud.sound.pressed.emit()
	check(game.mode=="pause" and game.muted==muted,"일시정지 아이콘과 소리 복구")
	game.resume()

	# 2. 결과 구간 성공률 그래프 + 추천 구간 점프
	# 1~12구간 전부 맞히고 13구간(index 12)만 놓침
	for n in game.play.notes:
		if not n.demo and game.play.group_of(n.at) != 12:
			game.play.tap(n.at, 1, n.kind == "up")
	game.finish()
	check(game.mode=="result" and game.hud.has("details") and not game.hud.has("graph"),"결과 요약은 기록 보기로 연결")
	game.hud.details.pressed.emit()
	check(game.mode == "result" and game.hud.has("graph"),"결과 화면에 구간 성공률 그래프 표시")
	check(game.hud.graph.points.size() == 16,"푸딩의 16개 구간 성공률 기록")
	check(game.hud.graph.worst_bar == 12,"가장 감점이 큰 13구간을 추천 지점으로 표시")
	check(game.hud.graph.peak_bar == 11,"최고 콤보 구간 기록")
	check(game.hud.graph.points.slice(11)==[100.0,0.0,100.0,100.0,100.0],"한 구간을 놓친 뒤 다음 구간에서 회복")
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
	game.update_play(roundi(1*4*game.play.beat_ms)+50)
	check(game.hud.turn.text=="1P 준비!","1P 시범 때 교대 예고")
	game.update_play(roundi(2*4*game.play.beat_ms)+50)
	check(game.hud.turn.text == "1P 차례!","1구간은 1P 차례 안내")
	game.update_play(roundi(3*4*game.play.beat_ms)+50)
	check(game.hud.turn.text=="2P 준비!","2P 시범 때 교대 예고")
	game.update_play(roundi(4*4*game.play.beat_ms)+50)
	check(game.hud.turn.text == "2P 차례!","2구간은 2P 차례 안내")
	check(game.hud.turn.position.x>=262 and game.hud.turn.get_rect().end.x<game.hud.pause.position.x,"교대 안내는 콤보와 일시정지 사이")
	game.hud.turn.show_turn("한 박 쉬고",false,306)
	game.hud.turn.scale = Vector2.ONE*1.14
	for count in [25,50,125]:
		game.play_hud.update_combo(count,false,85,85 if count==25 else 600)
		check(game.hud.combo_label.get_rect().end.x+4<game.hud.turn.get_rect().position.x,"교대 안내와 피버가 함께 커질 때 여백 %d"%count)
		game.play_hud.update_combo(count,false,600,600)
		var combo_box: Rect2 = game.hud.combo.get_rect().merge(game.hud.combo_label.get_rect())
		check(absf(combo_box.get_center().x-game.effects.fever_rect().get_center().x)<=0.5,"교대에서도 글자와 막대 정렬 %d"%count)
	# 1P(짝수 구간)만 전부 맞히고 2P(홀수 구간)는 놓침
	game.begin(false)
	game.play.hearts = false   # 두 사람의 16구간 집계를 끝까지 비교한다.
	for n in game.play.notes:
		if not n.demo and game.play.group_of(n.at) % 2 == 0:
			game.play.tap(n.at, 1, n.kind == "up")
	game.finish()
	var bs: Dictionary = game.scores[0].bar_stats
	check(bs.p1_hits == bs.p1_total and bs.p2_hits == 0 and bs.p2_total > 0,"2인 교대 1P/2P 개별 성공 집계")
	check(game.news.contains("1P") and game.news.contains("2P"),"2인 생방송 결과 헤드라인 표시")
	var board = game.hud.board
	check(not board.duo.is_empty() and game.hud.line.text.contains("앞섰어요") or game.hud.line.text.contains("막상막하"),"2인 결과는 성공률로 견준다")
	check(board.rate({"p1_hits":21,"p1_total":24,"p2_hits":20,"p2_total":21},1)==87 and board.rate({"p1_hits":0,"p1_total":0},1)==0,"박 수가 달라도 비율로 센다")
	check(game.records.best(0) == saved_best,"2인 교대 플레이는 1인 최고 기록을 덮어쓰지 않는다")

	game.hud.details.pressed.emit()
	check(game.hud.graph.relay,"2인 그래프 플레이어 색 구분")
	game.go_back()
	game.hud.share.pressed.emit()
	check(game.mode=="news" and game.hud.preview.texture.get_size()==Vector2(1080,1350),"공유용 속보 그림 크기")
	var page = game.hud.preview.get_child(0).get_child(0)
	check(page.points==bs.points and page.points.size()==16 and "2P" in page.headline and "1P" in page.sub,"속보 그래프와 교대 성적")
	var card = preload("res://game/news_card.gd")
	check("1P" in card.duo_line({"p1_hits":21,"p1_total":24,"p2_hits":20,"p2_total":21}),"교대 속보는 성공 횟수보다 비율을 본다")
	check("공동" in card.duo_line({"p1_hits":6,"p1_total":12,"p2_hits":7,"p2_total":14}),"교대 동률은 누구도 지목하지 않는다")
	check("환상" in card.duo_line({"p1_hits":12,"p1_total":12,"p2_hits":14,"p2_total":14}),"교대 둘 다 성공한 날의 속보")
	game.go_back()
	check(game.mode=="result","속보 닫기 후 결과로")
	game.slot_hour = 8
	game.home(1)
	for ch in [2,3,4,6]:
		game.effects.reset(game.stage,ch)
		game.effects.reduced = false
		game.effects.sync(30000,12,ch)
		check(game.effects.chats.size()==1 and game.effects.chats[0].text in game.effects.CHAT_SHOW[ch],"후반 방송 %d 고유 댓글"%ch)
		game.effects.chats.clear()
		game.effects.reduced = true
		game.effects.sync(40000,25,ch)
		check(game.effects.chats.is_empty(),"동작 줄이기에서 %d번 댓글 생략"%ch)
	game.home(0)
	game.begin(false)
	game.update_play(0)
	var cheers := []
	for n in game.play.notes:
		if not n.demo:
			game.play.tap(n.at,1)
			game.update_play(n.at)
			if game.stage.star_ms==n.at:
				cheers.append(game.stage.star_count)
			var rating: float = game.play.result(n.at).rating
			var earned := int(rating>=50)+int(rating>=70)+int(rating>=90)
			check(game.hud.live_stars.stars==earned and game.hud.rating.text=="%.1f%%"%rating,"생방송 시청률과 별 %dms"%n.at)
	check(cheers==[1,2,3],"관객은 별을 딴 순간에만 온다 %s"%str(cheers))
	game.stage.star_ms = -10000
	game.refresh_ui()
	game.update_play(game.play.notes.back().at+10)
	check(game.hud.live_stars.stars==3 and game.stage.star_ms<0,"화면을 다시 그려도 받은 별을 또 축하하지 않는다")
	check(game.hud.combo_label.text=="피버","연속 성공 피버 표시")
	check_combo_motion(game)
	game.sound.stop()
	game.free()
	await create_timer(0.5).timeout
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file+".motion"))
	print("편성·그래프·2인 검사 %d개 중 %d개 실패"%[checks,failed])
	quit(1 if failed else 0)

func check_combo_motion(game: BroadcastGame) -> void:
	var number: ComboText = game.hud.combo
	var label: ComboText = game.hud.combo_label
	game.stage.reduced = false
	var previous := Vector2.ZERO
	for count in range(5,ComboText.FULL_SIZE+1):
		game.play_hud.update_combo(count,false,600,600)
		var heights := Vector2(number.glyphs[0].scale.y,label.glyphs[0].scale.y)
		check(heights.x>previous.x and heights.y>previous.y,"착지한 숫자와 이름이 함께 커짐 %d"%count)
		previous = heights
	game.play_hud.update_combo(125,false,600,600)
	check(Vector2(number.glyphs[0].scale.y,label.glyphs[0].scale.y)==previous,"세 자리에서도 최대 높이 유지")
	game.play_hud.update_combo(14,false,40)
	var normal := number.glyphs[1].scale.y
	check(normal>number.rest.y and number.glyphs[0].scale==number.rest and label.scale==Vector2.ONE,"14콤보에서는 일의 자리만 확대")
	for count in [15,25]:
		game.play_hud.update_combo(count,false,40,40)
		check(number.scale.y*number.glyphs[1].scale.y>normal and label.scale==Vector2.ONE,"피버 진입 숫자 강조 %d"%count)
		game.play_hud.update_combo(count,false,85,85)
		check(label.scale.x>1 and label.rotation!=0 and label.get_rect().position.x>number.get_rect().end.x,"피버 글자가 한 템포 늦게 튐 %d"%count)
		check(label.glyphs[0].position.y<0 and label.glyphs[1].position.y==0,"피가 먼저 뜸 %d"%count)
		game.play_hud.update_combo(count,false,145,145)
		check(label.glyphs[1].position.y<label.glyphs[0].position.y,"버가 뒤따라 뜸 %d"%count)
		game.play_hud.update_combo(count,false,480,480)
		var bounds: Rect2 = number.get_rect().merge(label.get_rect())
		check(number.scale==Vector2.ONE and label.scale==Vector2.ONE and label.rotation==0 and absf(bounds.get_center().x-game.effects.fever_rect().get_center().x)<=0.5,"확대 후 막대 중앙 복귀 %d"%count)
	game.play_hud.update_combo(26,false,40,378)
	var shine: float = label.glyphs[1].material.get_shader_parameter("gleam")
	check(is_equal_approx(shine,0.5),"26콤보를 쳐도 빛은 버까지 이동")
	game.play_hud.update_combo(100,false,40,900)
	check(number.glyphs.all(func(n): return n.position.y<0),"100콤보 올림에서 세 자리 반응")
	game.play_hud.update_combo(125,false,85)
	check(number.get_rect().end.x<label.get_rect().position.x and label.get_rect().end.x<262,"세 자리 피버와 차례 안내 간격")
	game.play_hud.update_combo(25,false,85,85)
	game.stage.reduced = true
	game.play_hud.update_combo(25,false,85,85)
	check(number.scale==Vector2.ONE and label.scale==Vector2.ONE and label.rotation==0 and label.text=="피버","동작 줄이기에서 글자 정지")
	for part in [number,label]:
		for glyph in part.glyphs:
			if glyph.visible:
				check(glyph.scale==Vector2.ONE and glyph.position.y==0 and glyph.rotation==0 and glyph.material.get_shader_parameter("gleam")==-1.0,"동작 줄이기에서 글자별 모션과 빛 정지")
	game.play_hud.update_combo(0,false)
	check(not number.visible and not label.visible and number.text=="0" and not label.gold,"콤보가 끊기면 글자와 금색 해제")
	game.stage.reduced = false
	game.play_hud.update_combo(5,false,480)
	check(number.glyphs[0].scale.y<1 and label.glyphs[0].scale.y<1,"다시 시작할 때 작은 크기로 복귀")
