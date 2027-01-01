extends SceneTree

# 광고가 나올 때와 나오지 않을 때, 광고 없애기, 앙코르 이어하기를 가짜 스토어로 검사한다.
const Records = preload("res://game/records.gd")
const Sponsor = preload("res://game/sponsor.gd")
const Link = preload("res://game/store_link.gd")

class Fake extends "res://game/store_link.gd":
	var stock := true
	var shown: Array[String] = []
	var tag := "₩4,400"
	var asked := 0
	func ready(_kind: String) -> bool: return stock
	func show_ad(kind: String) -> void: shown.append(kind)
	func sells() -> bool: return true
	func price() -> String: return tag
	func buy() -> void: asked += 1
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
	game.begin(false)
	end(share)

func end(share := 1.0):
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
	check(s.caption("앙코르 재도전")=="광고 보고 앙코르 재도전" and s.caption("한 번 더!")=="광고 보고 한 번 더!","특집의 단추도 광고를 알림")
	var again: Button = game.ui.get_children().filter(func(n): return n is Button and n.text=="다시 하기")[0]
	again.pressed.emit()
	check(game.mode=="play" and shop.shown.is_empty(),"광고를 적지 않은 다시 하기에는 광고 없음")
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
	check(game.mode=="break" and s.step=="before" and shop.shown.is_empty(),"결과의 큰 단추 뒤에 예고부터")
	check(game.ui.find_children("*","Button",true,false).is_empty() and "끝나면 직장인 편이 이어져요" in texts(),"예고에는 누를 것이 없고 다음 방송을 알림")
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
	check(game.mode=="play" and game.channel==1 and not game.play.watch,"약속한 직장인 편 시작")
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
	s.note = "결제가 승인되면 바로 광고가 사라져요"
	game.hud.restore.pressed.emit()
	shop.purchase_done.emit("owned")
	check(s.owned and game.hud.has("done") and not game.hud.note.text.contains("승인되면"),"복원하면 바로 적용하고 기다린다는 안내를 지움")
	game.hud.done.pressed.emit()
	check(game.mode=="settings" and game.hud.shop.text.contains("광고 없음"),"설정에서 상태 확인")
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
		# 꾹을 잡은 동안에는 추가 탭이 무시되므로 응답의 빈 박에 헛친다.
		var t: int = game.play.turn_at(group)+(230 if group==5 else 100)
		for i in 14:
			if game.mode=="play":
				game.press(t+i*40,1,false)
	var clear := func(group: int, from := 0):
		for n in game.play.notes:
			if not n.demo and n.at>=game.play.bar_starts[from] and n.at<game.play.bar_starts[group]:
				game.play.tap(n.at,1,n.kind=="up")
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

	game.sound.stop()
	game.free()
	await create_timer(0.6).timeout
	for path in [file,file+".motion",file+".ads"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("광고·결제 검사 %d개 중 %d개 실패"%[checks,failed])
	quit(1 if failed else 0)
