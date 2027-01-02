extends SceneTree

const Records = preload("res://game/records.gd")
const Shelf = preload("res://game/arcade/shelf.gd")
const Arcade = preload("res://game/arcade/arcade.gd")
const Catalog = preload("res://game/show_catalog.gd")
const Backup = preload("res://game/backup.gd")
var game: BroadcastGame
var path := "user://tickets-test-%d.cfg"%Time.get_ticks_usec()
var checks := 0
var failed := 0

func _initialize() -> void:
	run.call_deferred()
	create_timer(35).timeout.connect(func(): quit(2))

func check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		printerr("실패  ",title)

func now() -> int:
	return int(Time.get_unix_time_from_system())

func button(title: String) -> Button:
	for node in game.ui.find_children("*","Button",true,false):
		if node.text==title:
			return node
	return null

func run() -> void:
	game = preload("res://main.tscn").instantiate()
	game.records = Records.new(path)
	game.motion_file = path+".motion"
	game.arcade.shelf = Shelf.new(path+".arcade")
	game.sponsor.path = path+".ads"
	root.add_child(game)
	game.set_process(false)
	game.stage.reduced = true
	for i in Catalog.ROWS:
		game.records.data.set_value(str(i),"rating",100)
	var tickets := game.tickets
	game.home(0)
	var launch := button("방송 시작")
	check("시청권 -1 · 보유 5장" in launch.accessibility_name and not game.hud.ticket_clock.visible,"첫 판 비용과 잔량, 충전 완료 시 타이머 숨김")
	launch.pressed.emit()
	launch.pressed.emit()
	var first := int(game.records.data.get_value("tickets","next_at"))
	check(game.hud.has("skip_lessons") and tickets.left(now())==4,"연타해도 첫 판 한 장")
	game.hud.skip_lessons.pressed.emit()
	check(game.mode=="play" and tickets.left()==4 and game.hud.hearts.lives==5,"본방 전환 무료, 목숨 다섯 개")
	game.pause()
	button("계속하기").pressed.emit()
	check(tickets.left()==4,"이어하기 무료")
	game.pause()
	button("처음부터").pressed.emit()
	check(game.mode=="play" and tickets.left()==3,"일시정지에서 다시 시작")
	game.finish()
	game.refresh_ui()
	var again := button("다시 도전")
	check(tickets.left(now())==3 and "시청권 -1" in again.accessibility_name,"실패와 결과 다시 그리기에는 추가 차감 없음")
	again.pressed.emit()
	again.pressed.emit()
	check(game.mode=="play" and tickets.left(now())==2,"재도전 연타 한 장")
	game.finish()
	button("다음 방송").pressed.emit()
	check(game.channel==1 and tickets.left(now())==1,"다음 방송 한 장")
	game.hud.skip_lessons.pressed.emit()
	game.finish()
	game.hud.guide_retry.pressed.emit()
	check(game.easy_timing and tickets.left(now())==0,"넉넉한 판정으로 재도전")
	game.pause()
	check(button("처음부터").disabled and not button("계속하기").disabled,"마지막 한 장으로 시작한 판은 계속할 수 있음")
	game.resume()
	game.easy_timing = false
	game.finish()
	var guide: Button = game.hud.guide_retry
	check(guide.disabled and button("다시 도전").disabled and button("다음 방송").disabled,"결과의 모든 시작 버튼 잠금")
	guide.pressed.emit()
	button("다음 방송").pressed.emit()
	check(game.mode=="result" and not game.easy_timing and game.channel==1,"0장일 때는 설정이나 채널도 그대로")
	var before_practice := tickets.left()
	var group: int = maxi(0,game.scores.back().bar_stats.worst_bar)
	check(game.hud.free_practice.visible and not game.hud.primary.visible and not guide.visible,"0장 결과는 무료 연습만 강조")
	var demo_buttons := game.ui.find_children("*","Button",true,false).filter(func(n): return n.visible and n.text=="시범 보기")
	check(demo_buttons.size()==1 and not game.hud.watch.disabled,"0장 결과에서도 시범 보기 버튼은 하나만 활성화")
	check("충전" in game.hud.refill.text and game.hud.refill.get_theme_color("font_color").a>0.9,"무료 연습에 충전 안내 표시")
	game.hud.free_practice.pressed.emit()
	check(game.mode=="countdown" and game.play.practice==group and tickets.left()==before_practice,"추천 구간을 한 번에 무료 연습")
	game.review_view.exit_practice()
	check(game.mode=="result" and game.hud.free_practice.visible,"연습에서 원래 결과로 복귀")
	game.sponsor.link.ownership.emit(true)
	game.home(0)
	check(not game.hud.launch.disabled and "무제한" in game.hud.launch.accessibility_name and not game.hud.ticket_clock.visible,"광고 제거 구매자는 시청권 무제한, 타이머 숨김")
	game.begin(false)
	check(game.mode=="play" and tickets.left()==0,"광고 제거 구매자는 0장이어도 차감 없이 시작")
	game.sponsor.link.ownership.emit(false)
	game.home(0)
	check(game.hud.launch.disabled and "충전" in game.hud.launch.accessibility_name,"미구매자는 0장일 때 대기")
	game.begin(false)
	check(game.mode=="home" and tickets.left()==0,"직접 시작도 잔액 검사")
	game.records = Records.new(path)
	check(tickets.left()==0 and tickets.left(first-1)==0 and tickets.left(first)==1 and tickets.left(first+600)==2 and tickets.left(first+6000)==5,"재시작, 10분 충전, 상한")
	check(not "tickets" in Backup.encode(game.records) and not "next_at" in Backup.encode(game.records),"백업에서 시청권 정보 제외")
	tickets.refresh(first)
	check(not game.hud.free_practice.visible and game.hud.launch.visible and game.hud.practice.visible and not game.hud.watch_free.visible,"충전되면 본방과 구간 연습 버튼 복귀")
	check(not game.hud.launch.disabled and "보유 1장" in game.hud.launch.accessibility_name and game.hud.ticket_clock.text=="10:00","열린 화면에서 충전 반영")
	game.tick()
	game.hud.launch.pressed.emit()
	check(game.mode=="home" and game.hud.launch.disabled,"버튼 신호를 보낼 때 잔액 재확인")
	game.practice(0)
	game.resume()
	game.finish()
	check(not game.hud.retry.disabled and button("방송 시작").disabled,"0장이어도 연습 가능")
	game.hud.retry.pressed.emit()
	game.home(0)
	game.begin(true)
	game.finish()
	button("다시 보기").pressed.emit()
	game.finish()
	check(game.play.watch and button("직접 하기").disabled and tickets.left(now())==0,"시범은 무료, 직접 하기는 차단")
	game.arcade.open(Arcade.BIRD)
	check("자동 보기는 무료" in game.hud.go.accessibility_name,"오락실 0장일 때 무료 자동 보기 안내")
	game.hud.go.pressed.emit()
	check(game.arcade.in_menu() and game.hud.go.disabled,"오락실 시작 차단")
	game.arcade.begin(true)
	game.arcade.finish()
	check(game.hud.go.disabled,"오락실 시범 뒤에도 직접 하기는 차단")
	# 예전 잔액의 첫 충전까지 4분 남았을 때 다른 게임을 시작한다.
	var due := now()+240
	game.records.data.set_value("tickets","count",4)
	game.records.data.set_value("tickets","next_at",due)
	game.arcade.open(Arcade.BIRD)
	game.hud.go.pressed.emit()
	game.hud.skip_lessons.pressed.emit()
	check(game.arcade.step==Arcade.Step.PLAY and tickets.left()==3 and tickets.next_in(due-240)==240,"오락실 연습 건너뛰기와 충전 시간 유지")
	game.arcade.pause()
	button("처음부터").pressed.emit()
	check(tickets.left()==2,"오락실 일시정지 재시작")
	game.arcade.finish()
	game.hud.same_map.pressed.emit()
	check(tickets.left()==1,"같은 맵 재도전")
	game.arcade.finish()
	game.hud.go.pressed.emit()
	check(tickets.left(now())==0,"새 맵 재도전")
	game.sponsor.link.ownership.emit(false)
	game.records.data.erase_section("tickets")
	game.home(0)
	game.cherry_view.open()
	game.hud.launch.pressed.emit()
	game.hud.skip_lessons.pressed.emit()
	game.finish()
	game.hud.launch.pressed.emit()
	check(game.mode=="play" and game.cherry_mode and tickets.left(now())==3,"체리 특집과 재도전")
	game.home(0)
	game.editions.select(2)
	game.editions.start()
	game.finish()
	button("한 번 더").pressed.emit()
	check(game.editions.active and tickets.left(now())==1,"보스전과 재도전")
	game.finish()
	game.records.data.set_value(str(Catalog.Track.REMIX),"rating",0)
	var saved := tickets.left()
	button("한 번 더").pressed.emit()
	check(game.mode=="editions" and tickets.left()==saved,"잠긴 방송은 차감 없음")
	game.records.data.set_value(str(Catalog.Track.REMIX),"rating",100)
	game.home(0)
	game.start_encore()
	game.finish()
	check(button("앙코르 재도전").disabled and tickets.left(now())==0,"앙코르 공용 잔액")
	game.records.data.erase_section("tickets")
	game.home(0)
	game.shorts.open(true)
	game.shorts.select(1)
	game.shorts.start()
	for i in 2:
		game.resume()
		game.finish()
	check(game.shorts.finished and tickets.left(now())==4,"오늘의 방송 장면 전환은 한 판")
	game.hud.shoot.pressed.emit()
	check(game.mode=="countdown" and tickets.left(now())==3,"다시 찍기는 새 판")
	game.home(0)
	game.series = true
	game.begin(false)
	for i in Catalog.REGULAR:
		game.finish()
	button("한 번 더!").pressed.emit()
	check(game.channel==0 and game.remaining==4 and tickets.left(now())==1,"다섯 편 이어서와 재도전 각 한 장")
	game.series = false
	game.home(0)
	game.session.relay = true
	game.begin(false)
	check(game.coop_mode and game.mode=="play" and tickets.left(now())==0,"2인 교대도 한 판에 한 장")
	game.session.relay = false
	game.records.data.erase_section("tickets")
	game.home(0)
	game.begin(false)
	for note in game.play.notes:
		if not note.demo:
			game.play.tap(note.at,1,note.kind=="up")
	game.play.advance(game.play.end)
	game.finish()
	check(game.average("rating")==100 and tickets.left(now())==4,"성공해도 한 장 차감")
	game.hud.level_up.pressed.emit()
	check(game.editions.active and tickets.left(now())==3,"레벨업도 새 판")
	game.home(0)
	game.start_studio(false,0)
	game.finish()
	button("한 번 더!").pressed.emit()
	check(game.studio_mode and tickets.left(now())==1,"제작실과 재도전")
	game.home(0)
	game.start_remix()
	game.finish()
	check(game.remix_mode and tickets.left(now())==0 and button("한 번 더!").disabled,"리믹스 한 장")
	game.records.data.erase_section("tickets")
	game.editions.picks.clear()
	game.home(0)
	game.records.path = path+"/missing.cfg"
	game.hud.launch.pressed.emit()
	check(game.mode=="home" and tickets.left(now())==5 and "저장 실패" in game.hud.launch.accessibility_name,"저장 실패 시 차감과 시작 취소")
	game.records.path = path
	game.hud.launch.pressed.emit()
	check(game.mode=="play" and tickets.left(now())==4,"저장 복구 후 한 번만 차감")
	game.hud.skip_lessons.pressed.emit()
	game.finish()
	game.records.path = path+"/missing.cfg"
	button("다음 방송").pressed.emit()
	check(game.mode=="result" and game.channel==0 and tickets.left(now())==4,"저장 실패 시 다음 방송으로 넘어가지 않음")
	game.hud.guide_retry.pressed.emit()
	check(not game.easy_timing and game.mode=="result","저장 실패 시 판정 설정도 유지")
	game.records.path = path
	game.start_encore()
	game.encore_lives = 1
	game.pause()
	game.records.path = path+"/missing.cfg"
	button("처음부터").pressed.emit()
	check(game.mode=="pause" and game.encore_lives==1,"저장 실패 시 멈춘 앙코르 목숨 유지")
	game.records.path = path
	game.hud.erase("ticket_save_error")
	unified_balance()
	migration()
	notices()
	game.sound.stop()
	game.queue_free()
	await create_timer(0.6).timeout
	for suffix in ["",".motion",".arcade",".ads",".old"]:
		if FileAccess.file_exists(path+suffix):
			DirAccess.remove_absolute(path+suffix)
	print("시청권 검사 %d개 중 %d개 실패"%[checks,failed])
	quit(1 if failed else 0)

func unified_balance() -> void:
	var tickets := game.tickets
	var start := now()
	game.records.data.set_value("tickets","count",1)
	game.records.data.set_value("tickets","next_at",start+600)
	game.arcade.open(Arcade.REMIX)
	var version: String = game.arcade.mix.label()+" · "
	var note := game.hud.go.get_child(0) as Label
	var clock: Label = game.hud.ticket_clock
	tickets.refresh(start+8)
	check(clock.visible and clock.text=="09:52" and clock.get_parent()==game.hud.settings,"설정 아이콘 아래 분과 초 표시")
	check(clock.get_global_rect().end.y<=game.hud.schedule.get_global_rect().position.y and clock.mouse_filter==Control.MOUSE_FILTER_IGNORE,"타이머가 편성표와 겹치거나 설정 터치를 막지 않음")
	tickets.refresh(start+599)
	check(clock.text=="00:01" and note.text==version+"시청권 -1 · 보유 1장","충전 직전까지 초 단위로 갱신")
	tickets.refresh(start+600)
	check(note.text==version+"시청권 -1 · 보유 2장" and clock.text=="10:00","열린 오락실 화면에서 잔량과 충전 시간 갱신")
	tickets.refresh(start+2400)
	check(note.text==version+"시청권 -1 · 보유 5장" and not clock.visible,"5장에서 자동 충전 중단")
	check(tickets.grant(10) and tickets.left()==11,"1장 보유 중 10장 구매")
	check(note.text==version+"시청권 -1 · 보유 11장" and tickets.summary_text(start)=="11장" and not clock.visible,"11장 보유 시 자동 충전 시간 숨김")
	game.records = Records.new(path)
	check(tickets.left(start+86400)==11 and tickets.next_in(start)==0,"재시작과 하루 경과 후에도 11장 유지")
	check(tickets.grant(1) and tickets.left()==12,"5장 이상이어도 광고 보상 적립")
	for count in range(11,4,-1):
		check(tickets.spend() and tickets.left()==count and tickets.next_in(now())==0,"차감 후 %d장, 자동 충전 대기"%count)
	var before := now()
	check(tickets.spend() and tickets.left()==4 and tickets.next_in(before)>=600 and tickets.next_in(now())<=600,"5장에서 4장이 되는 순간 10분 시작")
	check(tickets.grant(1) and tickets.left()==5 and tickets.next_in(now())==0,"광고로 5장이 되면 타이머 해제")
	game.records.data.set_value("tickets","count",2)
	game.records.data.set_value("tickets","next_at",start+210)
	check(tickets.grant(1) and tickets.left()==3 and tickets.next_in(start)==210,"5장 미만에서는 광고 후에도 충전 진행도 유지")
	game.records.path = path+"/missing.cfg"
	check(not tickets.grant(10) and tickets.left()==3 and tickets.next_in(start)==210,"지급 저장 실패 시 수량과 타이머 복구")
	game.records.path = path
	check(tickets.spend() and tickets.left()==2 and tickets.next_in(start)==210,"5장 미만에서 차감해도 충전 시각 유지")
	check(tickets.left(start+210)==3 and tickets.left(start+810)==4 and tickets.left(start+1410)==5,"오프라인 충전은 5장까지")

func migration() -> void:
	var file := path+".old"
	var start := now()
	var old := ConfigFile.new()
	old.set_value("0","rating",87)
	old.set_value("retry","full_at",start+3*600+240)
	old.set_value("retry","bonus",10)
	old.save(file)
	game.records = Records.new(file)
	var tickets := game.tickets
	var disk := ConfigFile.new()
	check(disk.load(file)==OK and disk.get_value("tickets","count",0)==11 and not disk.has_section("retry"),"이전 1장과 10장을 합산하고 이전 저장 키 제거")
	check(tickets.left(start+86400)==11 and tickets.next_in(start)==0 and game.records.best(0)==87,"이전 5장 초과 잔액과 방송 기록 보존")
	check(tickets.spend(),"이전 잔액에서 한 장 사용")
	game.records = Records.new(file)
	check(tickets.left()==10,"다시 열어도 중복 합산 없음")
	old.set_value("retry","bonus",1)
	old.save(file)
	game.records = Records.new(file)
	check(tickets.left()==2 and tickets.next_in(start)==240 and tickets.left(start+240)==3,"합산 후 5장 미만이면 첫 충전까지 남은 시간 유지")
	old.erase_section_key("retry","bonus")
	old.save(file)
	game.records.load_error = ERR_FILE_CANT_READ
	check(tickets.grant(1) and tickets.left()==2 and tickets.next_in(start)==240,"읽기 복구 시에도 예전 충전 시각을 옮긴 뒤 적립")
	old.erase_section_key("retry","full_at")
	old.set_value("retry","bonus",10)
	old.save(file)
	game.records = Records.new(file)
	check(tickets.left()==15 and tickets.next_in(start)==0,"이전 완충 시각이 없으면 최초 5장까지 합산")
	old.set_value("tickets","count",3)
	old.set_value("tickets","next_at",start+180)
	old.save(file)
	game.records = Records.new(file)
	check(tickets.left()==3 and tickets.next_in(start)==180 and not game.records.data.has_section("retry"),"두 형식이 섞인 파일에서 새 잔액만 인정")

# 시청권이 다 차는 시각의 알림. 휴대폰 대신 부른 내용을 적어 둔다.
func notices() -> void:
	var bell := game.notices
	var calls := []
	var reply := ["denied"]
	check(not bell.available(),"알림을 쓸 수 없는 기기에서는 스위치 없음")
	bell.native = func(method: StringName, args: Array):
		calls.append([method,args])
		if method==&"ask":
			args[1].call(reply[0])
	var planned := func() -> Array: return calls.filter(func(item): return item[0]==&"plan")
	var start := now()
	game.records = Records.new(path)
	game.records.data.set_value("tickets","count",2)
	game.records.data.set_value("tickets","next_at",start+200)
	check(game.tickets.full_at(start)==start+200+2*600,"2장이면 세 번째 충전이 끝나는 시각")
	check(game.tickets.full_at(start+200)==start+1400 and game.tickets.full_at(start+1400)==0,"충전이 진행돼도 같은 시각, 다 차면 없음")
	game.settings()
	game.tickets.open_modal("manage")
	check(game.hud.ticket_card.get_combined_minimum_size().y<=game.board.size.y,"알림 줄이 있어도 창이 화면 안에 들어감")
	check(game.hud.has("ticket_notice") and not bell.on and calls.all(func(item): return item[0]!=&"ask"),"창을 여는 것만으로 권한을 묻지 않음")
	game.hud.ticket_notice.pressed.emit()
	check(not bell.on and game.hud.ticket_note.text=="휴대폰 설정에서 알림을 허용해 주세요","거절하면 꺼 두고 안내")
	game.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	check(planned.call().is_empty(),"꺼져 있으면 예약하지 않음")
	game.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	reply[0] = "granted"
	game.hud.ticket_notice.pressed.emit()
	check(bell.on and game.hud.ticket_notice.on,"허용하면 켜짐")
	bell.on = false
	game.load_motion()
	check(bell.on,"다시 열어도 유지")
	calls.clear()
	game.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	var plan: Array = planned.call()
	var bias: int = Time.get_time_zone_from_system().bias*60
	check(plan.size()==1 and plan[0][1][1]=="시청권 5장이 다 찼어요!" and absf(plan[0][1][3]-(bell.daytime(start+1400,bias)-start))<=2,"앱을 벗어나면 다 차는 시각에 예약")
	calls.clear()
	game.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	check(calls.any(func(item): return item[0]==&"clear"),"돌아오면 예약 취소")
	calls.clear()
	game.records.data.set_value("tickets","count",5)
	bell.plan()
	game.records.data.set_value("tickets","count",2)
	game.sponsor.owned = true
	bell.plan()
	game.sponsor.owned = false
	check(planned.call().is_empty(),"이미 찼거나 무제한이면 예약하지 않음")
	reply[0] = "blocked"
	game.tickets.update_modal()
	check(not bell.on and not game.hud.ticket_notice.on,"휴대폰 설정에서 껐으면 스위치도 꺼짐")
	game.tickets.close_modal()
	var hour := 3600
	check(bell.daytime(22*hour,0)==22*hour and bell.daytime(23*hour,0)==32*hour and bell.daytime(2*hour,0)==8*hour and bell.daytime(8*hour,0)==8*hour,"밤 11시부터 아침 8시까지는 아침으로 미룸")
	check(bell.daytime(15*hour,9*hour)==23*hour,"기기 시간대로 밤을 계산")
	bell.native = Callable()
