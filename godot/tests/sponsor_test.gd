extends SceneTree

# 광고가 나올 때와 나오지 않을 때, 광고 없애기, 앙코르 이어하기를 가짜 스토어로 검사한다.
const Records = preload("res://game/records.gd")
const Sponsor = preload("res://game/sponsor.gd")
const Link = preload("res://game/store_link.gd")

class Fake extends "res://game/store_link.gd":
	var stock := true
	var shown: Array[String] = []
	var tag := "₩4,400"
	var pack_tag := "₩1,000"
	var asked := 0
	var pack_asked := 0
	func ready(_kind: String) -> bool: return stock
	func show_ad(kind: String) -> void: shown.append(kind)
	func sells() -> bool: return true
	func price() -> String: return tag
	func pack_price() -> String: return pack_tag
	func buy() -> void: asked += 1
	func buy_pack() -> void: pack_asked += 1
	func restore() -> void: asked += 1

var checks := 0
var failed := 0
var game
var shop: Fake
var file := "user://sponsor-test-%d.cfg"%Time.get_ticks_usec()

func _initialize():
	run.call_deferred()
	# 스크립트 오류로 run이 끊겨도 멈춰 있지 않게 한다.
	create_timer(45).timeout.connect(func():
		printerr("45초 안에 끝나지 않음")
		quit(3))

func check(ok: bool, title: String):
	checks += 1
	if not ok:
		failed += 1
		printerr("실패  ",title)

func texts() -> Array:
	return game.ui.find_children("*","",true,false).filter(func(n): return n is Label or n is Button).map(func(n): return n.text)

# 직접 하는 방송 한 판. share만큼 앞에서부터 맞힌다.
func play(share := 1.0):
	game.records.data.set_value("tickets","count",5)
	game.begin(false)
	end(share)

func end(share := 1.0):
	if game.hud.has("skip_lessons"):
		game.hud.skip_lessons.pressed.emit()
	var want: int = roundi(game.play.total*share)
	for n in game.play.notes:
		if not n.demo and want>0:
			game.play.tap(n.at,1,n.kind=="up")
			want -= 1
	game.play.advance(game.play.end)
	game.finish()

func ready_for_ad():
	game.sponsor.plays = 10
	game.sponsor.since = 5
	game.sponsor.last_ad = -Sponsor.GAP_MS
	if game.mode=="result":
		game.sponsor.planned = game.sponsor.due()
		game.refresh_ui()

func big() -> Button:
	return game.ui.get_children().filter(func(n): return n is Button and n.size.y==64)[0]

func run():
	game = preload("res://main.tscn").instantiate()
	game.records = Records.new(file)
	game.arcade.shelf = preload("res://game/arcade/shelf.gd").new(file+".arcade")
	game.motion_file = file+".motion"
	root.add_child(game)
	game.set_process(false)
	var s = game.sponsor
	s.path = file+".ads"
	check(s.link.get_script()==Link,"검사와 정식 빌드의 기본형은 광고도 결제도 없음")
	game.settings()
	check(not game.hud.has("shop"),"결제를 쓸 수 없으면 설정에 단추도 없음")
	s.plays = 99
	s.since = 99
	s.last_ad = -Sponsor.GAP_MS
	check(not s.due(),"SDK가 없으면 광고 차례도 없음")
	s.save_state()
	check(not FileAccess.file_exists(s.path),"SDK가 없으면 파일도 만들지 않음")
	s.plays = 0
	s.since = 0
	shop = Fake.new()
	s.attach(shop)

	# 1. 언제 나오나
	for i in 5:
		game.records.data.set_value(str(i),"rating",100.0)
		game.records.data.set_value(str(i),"crown",true)
	game.home(0)
	for i in 3:
		play()
		s.last_ad = -Sponsor.GAP_MS
		check(not s.due(),"처음 세 판은 무광고 %d"%(i+1))
	play()
	s.last_ad = -Sponsor.GAP_MS
	check(s.plays==4 and s.due(),"네 판째 결과부터 광고 차례")
	s.last_ad = Time.get_ticks_msec()
	check(not s.due(),"100초 안에는 다시 나오지 않음")
	ready_for_ad()
	var before: int = s.plays
	game.begin(true)
	game.finish()
	check(s.plays==before and not s.due(),"자동 보기는 세지 않고 광고도 없음")
	game.practice(0)
	game.finish()
	check(s.plays==before,"연습은 세지 않음")
	game.home(0)
	play(0.2)
	ready_for_ad()
	check(game.flopped() and not s.due(),"못 한 판 뒤에는 미룸")
	game.records.data.erase_section("0")
	game.home(0)
	play()
	ready_for_ad()
	check(game.fresh!="" and not s.due(),"새로 열린 것이 있으면 미룸")

	# 2. 광고 앞뒤
	play()
	ready_for_ad()
	check(s.due(),"다음 판에서 다시 차례")
	check(big().text=="광고 보고 다음 방송","누르기 전에 단추가 광고를 알림")
	check(game.tickets.left(int(Time.get_unix_time_from_system()))==4,"첫 판만 차감하고 결과는 유지")
	var again: Button = game.ui.get_children().filter(func(n): return n is Button and n.text=="다시 하기")[0]
	again.pressed.emit()
	check(game.mode=="play" and shop.shown.is_empty() and game.tickets.left(int(Time.get_unix_time_from_system()))==3,"다시 하기는 광고 없이 시청권 한 장 사용")
	s.since = 0
	end()
	check(not s.planned and not big().text.contains("광고"),"차례가 아니면 원래 단추")
	s.since = 5
	s.last_ad = -Sponsor.GAP_MS
	big().pressed.emit()
	check(game.mode=="play" and shop.shown.is_empty(),"알리지 않은 광고는 뒤늦게 차례가 돼도 띄우지 않음")
	game.home(0)
	ready_for_ad()
	play()
	check(s.planned and big().text=="광고 보고 다음 방송","방송을 마치는 때에 차례를 정함")
	shop.stock = false
	check(not s.due(),"광고가 준비되지 않으면 그냥 넘어감")
	shop.stock = true
	big().pressed.emit()
	check(game.mode=="break" and s.step=="before" and shop.shown.is_empty() and game.tickets.left(int(Time.get_unix_time_from_system()))==4,"결과의 큰 단추 뒤에 예고부터")
	check(game.ui.find_children("*","Button",true,false).is_empty() and "끝나면 %s 편이 이어져요"%game.shows[1].short in texts(),"예고에는 누를 것이 없고 다음 방송을 알림")
	game.go_back()
	check(game.mode=="break","예고 중 뒤로 가기는 무시")
	await create_timer(Sponsor.NOTICE+0.2).timeout
	check(shop.shown==["break"],"예고를 읽은 뒤 광고 한 번")
	shop.ad_closed.emit(false)
	check(game.mode=="break" and s.step=="after" and game.play.watch==false and s.since==0,"광고가 끝나도 방송을 바로 시작하지 않음")
	check(game.hud.has("shop") and game.hud.go.text=="방송 시작","광고 뒤에 시작과 광고 없애기")
	game.hud.shop.pressed.emit()
	check(game.mode=="shop" and shop.asked==0,"구매 화면을 여는 것만으로는 결제하지 않음")
	game.hud.close.pressed.emit()
	check(game.mode=="break" and s.step=="after","'다음에'는 있던 자리로")
	var pushed := []
	for i in 6:
		s.showing = Link.BREAK
		shop.ad_closed.emit(false)
		pushed.append(s.suggests())
	check(pushed==[false,false,false,false,true,true],"거절하면 광고 네 번은 가격으로 권하지 않음")
	game.refresh_ui()
	check(game.hud.shop.text.contains("₩4,400") and texts().filter(func(t): return t.contains("광고 없")).size()==1,"권할 때는 가격과 함께 한 곳만")
	shop.tag = ""
	check(not s.suggests(),"가격을 모르면 권하지 않음")
	shop.tag = "₩4,400"
	game.hud.go.pressed.emit()
	check(game.mode=="play" and game.channel==1 and not game.play.watch and game.tickets.left(int(Time.get_unix_time_from_system()))==3,"예고한 두 번째 방송 시작 때만 한 장 차감")
	end()
	s.last_ad = Time.get_ticks_msec()-Sponsor.GAP_MS
	check(not s.due(),"광고를 본 뒤 한 판은 광고 없음")
	play()
	s.last_ad = Time.get_ticks_msec()-Sponsor.GAP_MS
	check(s.due(),"광고를 본 뒤 두 판째에 다시 차례")
	var shortest := INF
	for id in 10:
		shortest = minf(shortest,preload("res://game/round.gd").new(game.show_data(id),true).end)
	check(Sponsor.GAP_MS<2*shortest,"최소 간격이 두 판 규칙을 늦추지 않음")
	ready_for_ad()
	s.leave(game.result_view.retry)
	check(s.next_id==1,"다시 하기는 같은 방송을 예고")
	await create_timer(Sponsor.NOTICE+0.2).timeout
	shop.ad_failed.emit()
	check(game.mode=="play" and game.channel==1,"광고를 못 띄우면 기다리지 않고 방송")
	end()
	ready_for_ad()
	s.leave(game.next_channel)
	game.home(0)
	await create_timer(Sponsor.NOTICE+0.2).timeout
	check(shop.shown.size()==2 and game.mode=="home","화면을 벗어나면 뒤늦게 뜨지 않음")

	# 3. 광고 없애기
	game.settings()
	check(game.hud.shop.text.contains("₩4,400"),"설정에 스토어 가격 그대로")
	game.hud.shop.pressed.emit()
	check(game.mode=="settings" and game.tickets.modal_reason=="manage" and game.tickets.modal_open(),"설정의 무제한 시청권도 시청권 관리 창을 먼저 열기")
	game.hud.ticket_remove_ads.pressed.emit()
	check(game.mode=="shop" and not game.tickets.modal_open() and shop.asked==0,"자세히 보기로 결제 요청 없이 무제한 상세 열기")
	game.go_back()
	check(game.tickets.modal_open() and game.tickets.modal_reason=="manage","무제한 상세에서 뒤로 가면 시청권 관리 창으로 복귀")
	game.hud.ticket_remove_ads.pressed.emit()
	check("한 번만 결제" in game.hud.buy.text and shop.tag in game.hud.buy.text,"무제한 결제 단추에 1회 결제와 스토어 가격 표시")
	game.hud.buy.pressed.emit()
	game.hud.buy.pressed.emit()
	check(shop.asked==1 and game.hud.buy.disabled,"두 번 눌러도 결제 요청은 한 번")
	game.go_back()
	check(game.mode=="shop","결제 중에는 닫지 않음")
	shop.purchase_done.emit("cancelled")
	check(not s.owned and s.note=="" and not game.hud.buy.disabled,"취소하면 조용히 돌아옴")
	for state in ["pending","failed","none"]:
		shop.purchase_done.emit(state)
		check(not s.owned and s.note!="" and game.hud.note.text==s.note,"%s 상태는 지급하지 않고 알림"%state)
	shop.tag = ""
	game.refresh_ui()
	game.hud.buy.pressed.emit()
	check(shop.asked==1 and not s.busy,"가격을 모르면 결제하지 않음")
	shop.tag = "₩4,400"
	game.hud.buy.pressed.emit()
	check(shop.asked==1 and shop.tag in game.hud.buy.text,"재연결 중 가격이 도착하면 새 가격만 표시하고 구매는 보류")
	s.note = "결제가 승인되면 바로 광고가 사라져요"
	game.hud.restore.pressed.emit()
	shop.purchase_done.emit("owned")
	check(s.owned and game.hud.has("done") and not game.hud.note.text.contains("승인되면"),"복원하면 바로 적용하고 기다린다는 안내를 지움")
	game.hud.done.pressed.emit()
	check(game.mode=="settings" and not game.tickets.modal_open() and game.hud.shop.text.contains("광고 없음"),"복원 후 시청권 창을 다시 열지 않고 설정에서 상태 확인")
	ready_for_ad()
	game.home(1)
	play()
	check(not s.due(),"구매하면 방송 사이 광고 없음")
	s.owned = false
	s.load_state()
	check(s.owned,"구매를 기기에 저장해 오프라인에서도 유지")
	shop.ownership.emit(false)
	check(not s.owned,"환불은 스토어가 확실히 답했을 때 반영")

	# 4. 앙코르 이어하기
	game.records.data.set_value("5","rating",100.0)
	var fall := func(group: int):
		# 지정한 구간까지 실제 노트를 놓쳐서 탈락한다.
		game.update_play(game.play.bar_times[group+1]-1)
	var clear := func(group: int, from := 0):
		# 5번 구간에는 꾹이 두 개뿐이어서 앞 구간 마지막 꾹부터 놓친다.
		var stop: int = game.play.turn_at(4)+roundi(2*game.play.beat_ms) if group==5 else game.play.bar_times[group]
		for n in game.play.notes:
			if not n.demo and n.at>=game.play.bar_starts[from] and n.at<stop:
				game.play.tap(n.at,1,n.kind=="up")
	game.records.data.set_value("tickets","count",5)
	game.start_encore()
	fall.call(1)
	check(game.mode=="result","네 구간을 못 넘기면 권하지 않음")
	game.start_encore()
	clear.call(6)
	fall.call(6)
	check(game.mode=="offer" and game.encore_lives==0 and "6구간" in texts(),"여섯 구간 뒤 이어하기 제안")
	check(game.hud.accept.disabled and game.hud.decline.disabled,"치던 손가락이 단추를 누르지 않게 잠깐 잠금")
	await create_timer(0.8).timeout
	check(not game.hud.accept.disabled and not game.hud.decline.disabled,"0.6초 뒤 누를 수 있음")
	var shown := shop.shown.size()
	game.hud.accept.pressed.emit()
	game.hud.accept.pressed.emit()
	game.go_back()
	check(shop.shown.size()==shown+1 and game.mode=="offer","두 번 눌러도 광고는 한 번, 광고 중 뒤로 가기 무시")
	shop.ad_closed.emit(false)
	check(game.mode=="offer" and game.encore_lives==0 and s.note!="","끝까지 안 보면 목숨을 주지 않음")
	game.hud.accept.pressed.emit()
	shop.ad_closed.emit(true)
	check(game.mode=="countdown" and game.encore_lives==1 and game.start_ms==roundi(game.play.bar_starts[6]),"틀린 구간의 시범부터 목숨 하나로")
	game.resume()
	clear.call(8,6)
	fall.call(8)
	check(game.mode=="result" and game.encore_failed and game.encore_bars==8,"두 번째는 바로 종영, 구간은 겹쳐 세지 않음")
	check(int(game.records.best(6,"bars"))==8,"이어 한 기록 저장")
	check(not s.due(),"이어하기 광고를 봤으면 바로 다음 광고는 없음")
	game.start_encore()
	clear.call(5)
	fall.call(5)
	game.hud.decline.pressed.emit()
	check(game.mode=="result" and game.encore_bars==5 and s.still==null,"끝내기는 원래대로 강제 종영")
	s.owned = true
	shown = shop.shown.size()
	game.start_encore()
	clear.call(5)
	fall.call(5)
	game.hud.accept.pressed.emit()
	check(game.mode=="countdown" and shop.shown.size()==shown,"구매한 사람은 광고 없이 이어하기")

	# 5. 시청권 충전·관리 모달 (0장 자동 표시, 막힌 단추 탭, 보상형 +1, 10장 묶음, 무제한 연결)
	s.set_owned(false)
	game.stage.reduced = true
	var now_sec := int(Time.get_unix_time_from_system())
	game.records.data.set_value("tickets","count",1)
	game.records.data.set_value("tickets","next_at",now_sec+600)
	game.home(0)
	game.editions.open()
	game.editions.choose_hard(1)
	game.editions.go()
	check(game.tickets.left(now_sec)==0,"마지막 1장으로 하드 판 시작")
	game.editions.finish()
	check(game.mode=="editions" and game.tickets.modal_open() and game.tickets.modal_reason=="empty","0장 난이도 결과 진입 시 시청권 모달 자동 표시")
	check(game.hud.has("ticket_ad") and game.hud.has("ticket_pack") and game.hud.has("ticket_remove_ads"),"모달에 광고 +1, 10장 묶음, 광고 없애기 모두 표시")
	check("무료 충전" in game.hud.ticket_timer.text and "끝까지" in game.hud.ticket_ad.text,"기다리면 무료로 충전되고 광고는 끝까지 봐야 함을 안내")
	check("총 10장" in game.hud.ticket_preview.text and shop.pack_tag==game.hud.ticket_pack.accessibility_description,"0장일 때 구매 후 잔액과 실제 묶음 가격 표시")
	game.go_back()
	check(not game.tickets.modal_open() and game.mode=="editions","뒤로 가기로 모달만 닫고 결과 화면 유지")
	var retry_btn: Button = game.ui.find_children("*","Button",true,false).filter(func(n): return n.text=="한 번 더")[0]
	check(not retry_btn.disabled,"충전 수단이 있으면 0장 단추도 눌러서 모달을 열 수 있음")
	retry_btn.pressed.emit()
	check(game.tickets.modal_open() and game.tickets.modal_reason=="empty","0장 단추를 누르면 시청권 모달 표시")
	check("무제한 시청권" in texts() and "한 번만 결제" in texts() and shop.tag in texts(),"상세 진입 전에 상품명, 1회 결제와 총액 표시")
	var ad_before := shop.shown.size()
	game.hud.ticket_ad.pressed.emit()
	game.hud.ticket_ad.pressed.emit()
	check(shop.shown.size()==ad_before+1 and shop.shown.back()==Link.TICKET,"광고 +1 단추 연타해도 광고는 한 번")
	shop.ad_closed.emit(false)
	check(game.tickets.modal_open() and game.tickets.left(now_sec)==0 and s.ticket_note!="","광고 중간 닫기 시 미지급 및 안내")
	game.hud.ticket_ad.pressed.emit()
	shop.ad_closed.emit(true)
	check(not game.tickets.modal_open() and game.tickets.left(now_sec)==1 and s.since==0,"광고 완료 시 +1장 지급 후 빈 모달 닫기")

	check("시청권 1장 충전!   ·   보유 1장" in texts(),"0장에서 광고 완료 시 원래 화면에 실제 충전 수량 안내")

	# 오락실 결과에서 상세 화면을 봐도 진행 중이던 코스와 결과가 사라지지 않는다.
	game.arcade.open(game.arcade.BIRD)
	game.arcade.begin(false)
	game.arcade.finish()
	var judge = game.arcade.judge
	var requests := shop.asked
	game.hud.ticket_remove_ads.pressed.emit()
	check(game.mode=="shop" and shop.asked==requests,"상세 보기는 결제 요청 없이 열림")
	game.go_back()
	check(game.mode=="arcade" and game.arcade.step==game.arcade.Step.RESULT and game.arcade.judge==judge,"돌아오면 오락실 결과 유지")
	check(game.tickets.modal_open() and game.hud.has("ticket_ad"),"상세에서 돌아와 다른 충전 방법 선택 가능")
	game.hud.ticket_close.pressed.emit()
	check(not game.tickets.modal_open() and game.tickets.grant(1),"닫기로 오락실 결과에 복귀 후 한 장 충전")

	# 설정 -> 시청권 관리에서 10장 묶음 결제와 광고 없애기 이동
	game.settings()
	check(game.hud.has("ticket_row"),"설정에 시청권 관리 줄 표시")
	check(game.hud.ticket_row.title.begins_with("시청권 관리 (") and game.hud.ticket_row.state=="1장","설정 진입 즉시 왼쪽에 충전 시간, 오른쪽에 잔량 표시")
	game.hud.ticket_row.pressed.emit()
	check(game.tickets.modal_open() and game.tickets.modal_reason=="manage","설정에서 시청권 관리 모달 열기")
	var refill_at: int = now_sec+game.tickets.next_in(now_sec)
	game.tickets.refresh(refill_at-1)
	check(game.hud.ticket_row.title=="시청권 관리 (00:01)" and game.hud.ticket_row.state=="1장","다음 충전까지 분과 초를 두 자리로 표시")
	check(game.hud.ticket_count.text=="보유 1장" and game.hud.ticket_meter.filled==1,"광고로 받은 한 장을 그림에 표시")
	game.tickets.refresh(refill_at)
	check(game.hud.ticket_row.title=="시청권 관리 (10:00)" and game.hud.ticket_row.state=="2장","자동 충전 시 남은 시간과 보유량 함께 갱신")
	check(game.hud.ticket_count.text=="보유 2장" and game.hud.ticket_meter.filled==2,"자동 충전으로 두 칸 표시")
	check(game.hud.ticket_preview.text=="구매 후 총 12장","자동 충전이 구매 후 잔액에도 반영됨")
	shop.pack_tag = ""
	game.hud.ticket_pack.pressed.emit()
	check(shop.pack_asked==0 and not game.hud.has("ticket_preview") and "다시 연결" in game.hud.ticket_pack.text,"가격이 사라지면 구매와 잔액 예고를 멈춤")
	shop.pack_tag = "₩1,000"
	game.hud.ticket_pack.pressed.emit()
	check(shop.pack_asked==0 and game.hud.ticket_pack.accessibility_description==shop.pack_tag,"연결 복구 후 새 가격을 먼저 확인")
	game.hud.ticket_pack.pressed.emit()
	game.hud.ticket_pack.pressed.emit()
	check(shop.pack_asked==1 and s.busy,"10장 묶음 연타해도 결제 요청은 한 번")
	game.go_back()
	check(game.tickets.modal_open(),"결제 중에는 모달 닫기 차단")
	shop.pack_done.emit("pending")
	check(not s.busy and game.tickets.left(now_sec)==1 and s.ticket_note!="","승인 대기는 미지급 및 안내")
	game.hud.ticket_pack.pressed.emit()
	shop.pack_done.emit("granted")
	check(game.tickets.modal_open() and game.tickets.left(now_sec)==11 and s.ticket_note_ok,"관리 모달에서 10장 지급 후 잔액 갱신 및 완료 안내")
	check(game.hud.ticket_count.text=="보유 11장" and game.hud.ticket_meter.multiplier=="× 11","묶음 구매 직후 총 보유량을 배수로 표시")
	check(game.hud.ticket_row.title=="시청권 관리" and game.hud.ticket_row.state=="11장","자동 충전이 멈추면 설정에서 시간 숨김")
	check(game.tickets.spend() and game.tickets.spend(),"11장에서 두 판 차감")
	game.tickets.refresh(refill_at)
	check(game.hud.ticket_meter.filled==9 and game.hud.ticket_meter.slots==9 and game.hud.ticket_meter.multiplier=="","9장까지는 한 장씩 표시")
	check(game.tickets.grant(1),"9장에서 광고로 한 장 충전")
	check(game.hud.ticket_meter.filled==1 and game.hud.ticket_meter.slots==1 and game.hud.ticket_meter.multiplier=="× 10","10장부터는 그림 한 장과 전체 수량 표시")
	game.hud.ticket_remove_ads.pressed.emit()
	check(not game.tickets.modal_open() and game.mode=="shop","모달에서 광고 없애기 선택 시 구매 화면으로 이동")
	shop.purchase_done.emit("owned")
	check(s.owned and game.tickets.unlimited(),"광고 없애기 구매 시 시청권 무제한 적용")
	game.settings()
	check(game.hud.ticket_row.title=="시청권 관리" and game.hud.ticket_row.state=="무제한","무제한이면 충전 시간 없이 표시")
	game.hud.ticket_row.pressed.emit()
	check("무제한 이용 중" in texts() and not game.hud.has("ticket_pack") and not game.hud.has("ticket_ad") and not game.hud.has("ticket_remove_ads"),"이미 무제한이면 보유 상태만 표시")

	s.set_owned(false)
	game.home(0)
	game.records.data.set_value("tickets","count",1)
	game.records.data.set_value("0","rating",64)
	game.begin(false)
	end(0.55)
	check(game.tickets.modal_open() and "푸딩 편, 한 판 더?" in texts() and game.menu_view.goal(0) in texts(),"정규 방송에서 기록에 맞는 다음 목표 표시")
	game.hud.ticket_pack.pressed.emit()
	shop.pack_done.emit("granted")
	check(game.mode=="result" and not game.tickets.modal_open() and "시청권 10장 충전!   ·   보유 10장" in texts(),"묶음 충전 후 결과를 유지하고 10장 안내")
	game.sound.stop()
	game.free()
	await create_timer(0.6).timeout
	for path in [file,file+".motion",file+".ads",file+".arcade"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("광고·결제 검사 %d개 중 %d개 실패"%[checks,failed])
	quit(1 if failed else 0)
