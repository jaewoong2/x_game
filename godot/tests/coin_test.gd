extends SceneTree

# 이어하기 코인을 가짜 스토어로 검사한다: 구매와 저장, 틀린 구간부터 풀 목숨, 방송·앙코르·오락실 연결.
const Records = preload("res://game/records.gd")
const Round = preload("res://game/round.gd")
const Link = preload("res://game/store_link.gd")

class Fake extends "res://game/store_link.gd":
	var open := true
	var ads := false
	var tags := {1:"₩500",10:"₩2,500",20:"₩3,900"}
	var asked: Array[int] = []
	var shown := 0
	func ready(_kind: String) -> bool: return ads
	func show_ad(_kind: String) -> void: shown += 1
	func sells_coins() -> bool: return open
	func coin_price(amount: int) -> String: return tags.get(amount,"")
	func buy_coins(amount: int) -> void: asked.append(amount)

var checks := 0
var failed := 0
var game
var shop: Fake
var file := "user://coin-test-%d.cfg"%OS.get_process_id()

func _initialize():
	run.call_deferred()
	create_timer(50).timeout.connect(func():
		printerr("실패  50초 안에 끝나지 않음")
		quit(3))

func check(ok: bool, title: String):
	checks += 1
	if not ok:
		failed += 1
		printerr("실패  ",title)

func coins(n: int):
	game.records.data.set_value("coins","count",n)
	game.records.data.set_value("tickets","count",5)

func skip():
	if game.hud.has("skip_lessons"):
		game.hud.skip_lessons.pressed.emit()

# 지정한 구간 앞까지 모두 맞히고 그 뒤로는 놓쳐 탈락한다.
func fall(group := 0):
	skip()
	for n in game.play.notes:
		if not n.demo and n.at<game.play.bar_times[group]:
			game.play.tap(n.at,1,n.kind=="up")
	for ms in range(game.play.bar_times[group],game.play.ending_ms,40):
		game.update_play(ms)
		if game.mode!="play" or game.play.fell_at>=0:
			break
	if game.mode=="play":
		game.play_hud.down_until = 0
		game.tick()

func unlock():
	for b in [game.hud.get("coin"),game.hud.get("accept"),game.hud.decline]:
		if b:
			b.disabled = false

func store():
	coins(0)
	check(game.coins.count()==0 and not game.coins.change(-1),"코인 0개에서는 쓸 수 없음")
	game.settings()
	check(game.hud.coin_row.state=="0개","설정에 보유 수량")
	game.hud.coin_row.pressed.emit()
	check(game.coins.opened and game.hud.coin_packs.keys()==[1,10,20],"코인 1개, 10개, 20개를 판매")
	for n in [1,10,20]:
		var b: Button = game.hud.coin_packs[n]
		check("코인 %d개"%n in b.text and b.accessibility_description==shop.tags[n] and b.get_meta("preview").text=="구매 후 총 %d개"%n,"%d개의 가격과 구매 후 수량"%n)
	var total := 0
	for n in [1,10,20]:
		var b: Button = game.hud.coin_packs[n]
		b.pressed.emit()
		b.pressed.emit()
		check(shop.asked==[n] and game.sponsor.busy and game.hud.coin_packs[n].disabled,"%d개 단추를 연타해도 결제 요청은 한 번"%n)
		game.go_back()
		check(game.coins.opened and game.mode=="settings","결제 중에는 닫히지 않음")
		shop.coins_done.emit("granted",n)
		total += n
		check(game.coins.count()==total and game.coins.note_ok and "보유 %d개"%total==game.hud.coin_count.text,"%d개 지급"%n)
		shop.asked.clear()
	var disk := Records.new(file)
	check(int(disk.data.get_value("coins","count",0))==31,"구매한 코인을 파일에 저장")
	check(game.tickets.left()==5,"코인을 사도 시청권은 그대로")
	for state in ["cancelled","pending","failed"]:
		game.hud.coin_packs[10].pressed.emit()
		shop.coins_done.emit(state,10)
		check(game.coins.count()==31 and not game.sponsor.busy and (game.coins.note=="")==(state=="cancelled"),"%s이면 지급하지 않음"%state)
	shop.coins_done.emit("granted",10)
	check(game.coins.count()==41,"나중에 승인된 구매도 지급")
	shop.asked.clear()
	shop.tags[10] = "₩3,300"
	game.hud.coin_packs[10].pressed.emit()
	check(shop.asked.is_empty() and game.hud.coin_packs[10].accessibility_description=="₩3,300","가격이 바뀌었으면 새 가격부터 표시")
	shop.tags[10] = ""
	game.coins.update()
	game.hud.coin_packs[10].pressed.emit()
	check(shop.asked.is_empty() and not game.hud.coin_packs[10].has_meta("preview"),"가격을 모르면 결제하지 않음")
	shop.tags[10] = "₩2,500"
	game.go_back()
	check(not game.coins.opened and game.mode=="settings" and game.hud.coin_row.state=="41개","닫으면 설정의 수량도 갱신")
	var path: String = game.records.path
	game.records.path = "user://없는-폴더-%d/x.cfg"%OS.get_process_id()
	check(not game.coins.change(5) and game.coins.count()==41,"저장에 실패하면 잔액을 되돌림")
	game.records.path = path
	game.records.save()

func show():
	shop.open = false
	coins(0)
	game.home(0)
	game.begin(false)
	fall()
	check(game.mode=="result","코인도 없고 팔지도 않으면 묻지 않고 결과로")
	shop.open = true
	coins(0)
	game.home(0)
	game.begin(false)
	fall(5)
	var old: Round = game.play
	check(game.mode=="offer" and game.hud.has("coin") and not game.hud.has("accept"),"목숨이 다 되면 코인 이어하기를 물음")
	check(game.hud.coin.disabled and game.hud.decline.disabled,"치던 손가락이 누르지 않게 잠깐 잠금")
	var group: int = game.sponsor.fall.group   # 다섯 번째로 놓친 음의 구간
	check(group>=5 and "%d/%d구간"%[group+1,old.patterns.size()] in game.ui.find_children("*","Label",true,false).map(func(n): return n.text),"틀린 구간 표시")
	unlock()
	game.hud.coin.pressed.emit()
	check(game.coins.opened and game.mode=="offer","코인이 없으면 충전 창")
	game.hud.coin_packs[1].pressed.emit()
	game.hud.decline.pressed.emit()
	check(game.mode=="offer","결제 중에는 끝내기도 막음")
	shop.coins_done.emit("granted",1)
	check(not game.coins.opened and game.mode=="offer" and game.coins.count()==1,"산 뒤에는 이어하기로 돌아오고 저절로 쓰지 않음")
	var before: Dictionary = old.result(old.bar_times[group]-1)
	unlock()
	var b: Button = game.hud.coin
	b.pressed.emit()
	b.pressed.emit()
	check(game.coins.count()==0 and game.tickets.left()==4,"한 개만 쓰고 시청권은 더 쓰지 않음")
	check(game.mode=="countdown" and game.play==old and game.start_ms==old.bar_times[group] and old.fell_at<0,"같은 판의 틀린 구간부터")
	game.resume()
	check(game.hud.hearts.lives==5 and old.result(game.start_ms).lives==5,"목숨 다섯 개로 시작")
	check(old.result(game.start_ms).hits==before.hits and before.hits>0,"앞 구간의 점수 유지")
	var miss: Dictionary = old.notes.filter(func(n): return not n.demo and n.at>=game.start_ms)[0]
	check(old.result(miss.at+miss.window_ms+1).lives==4,"다시 놓치면 네 개")
	game.sponsor.since = 0
	# 같은 판에서 또 다 잃어도 코인이 있으면 다시 이어 한다.
	coins(2)
	fall(9)
	check(game.mode=="offer" and game.sponsor.fall.group>=9,"두 번째 탈락도 물음")
	unlock()
	game.hud.coin.pressed.emit()
	game.resume()
	for n in old.notes:
		if not n.demo and n.at>=game.start_ms:
			old.tap(n.at,1,n.kind=="up")
	check(old.result().lives==5 and old.result().rating>=70,"끝까지 이어서 완주")
	game.finish()
	check(game.mode=="result" and is_equal_approx(game.records.best(0),old.result().rating),"이어서 마친 기록 저장")
	check(game.PhotoBook.stat(game.records,"last_heart")==0 and game.PhotoBook.stat(game.records,"recovery")==0,"목숨 업적에서는 제외")
	check(game.coins.left()==0,"두 번 이어 하면 횟수를 다 씀")
	game.home(0)
	game.begin(false)
	check(game.coins.left()==2,"새 판에서는 다시 두 번")
	coins(3)
	for turn in 2:
		fall(3+turn)
		check(game.hud.coin_left.text=="한 판에 2번까지 · %d번 남음"%(2-turn),"남은 횟수 표시 %d"%turn)
		unlock()
		game.hud.coin.pressed.emit()
		game.resume()
	fall(6)
	check(game.mode=="result" and game.coins.count()==1,"세 번째는 코인이 남아도 묻지 않고 결과로")
	game.result_view.retry()
	check(game.coins.left()==2,"다시 하기도 새 판")
	game.home(0)
	game.begin(false)
	coins(1)
	fall(3)
	unlock()
	game.hud.decline.pressed.emit()
	check(game.mode=="result" and game.coins.count()==1 and game.sponsor.fall.is_empty(),"끝내면 코인을 쓰지 않고 결과로")
	game.home(0)
	game.begin(false)
	fall(3)
	game.go_back()
	check(game.mode=="result","뒤로 가기도 끝내기")
	# 앞 구간의 마지막 박을 놓치면 판정이 다음 구간에서 정해져도 앞 구간부터 다시 한다.
	var edge := Round.new({"patterns":"01234 567 0"},false,-1,false,true)
	edge.hearts = true
	for n in edge.notes:
		if n.at<edge.bar_times[1]:
			edge.tap(n.at,1)
	var late: Array = edge.notes.filter(func(n): return not n.demo and edge.group_of(n.at)==1)
	edge.fell_at = late[4].at+late[4].window_ms+1
	check(edge.result(edge.fell_at).lives==0 and edge.fell_group()==1,"경계를 넘어 정해진 놓침도 제 구간으로")

# 목숨이 있는 모든 방송에서 같은 판을 잇는다.
func everywhere():
	var ways := {
		"찹쌀떡":func(): game.home(2); game.begin(false),
		"리믹스":func(): game.start_remix(false),
		"편집실":func(): game.start_studio(false,3),
		"카메라실":func(): game.start_studio(false,4),
		"체리 특집":func(): game.home(0); game.cherry_view.open(); game.begin(false),
		"하드":func(): game.home(0); game.editions.open(); game.editions.choose_hard(1); game.editions.go(),
		"보스전":func(): game.home(0); game.editions.select(2); game.editions.go()}
	for name in ways:
		coins(1)
		ways[name].call()
		fall()
		check(game.mode=="offer",name+" 이어하기")
		var group: int = game.sponsor.fall.group
		unlock()
		game.hud.coin.pressed.emit()
		game.resume()
		check(game.mode=="play" and game.start_ms==game.play.bar_times[group] and game.hud.hearts.lives==5 and game.coins.count()==0,name+" 틀린 구간부터 풀 목숨")
		game.pause()
		check(game.mode=="pause" and game.play.result(game.start_ms).lives==5,name+" 이어 한 뒤 멈춰도 목숨 유지")
		game.editions.active = false
	game.home(0)

func encore():
	game.records.data.set_value("5","rating",100.0)
	coins(2)
	game.start_encore()
	fall(1)
	check(game.mode=="offer" and not game.hud.has("accept"),"앙코르는 첫 구간부터 코인을 쓸 수 있고 광고는 그대로 네 구간 뒤")
	var where: int = game.sponsor.fall.group
	unlock()
	game.hud.coin.pressed.emit()
	check(game.encore_lives==3 and game.coins.count()==1 and not game.sponsor.revived,"앙코르 목숨 셋, 광고 기회는 남김")
	check(game.start_ms==game.play.bar_times[where],"앙코르도 틀린 구간부터")
	game.resume()
	shop.ads = true
	fall(6)
	check(game.hud.has("coin") and game.hud.has("accept"),"광고 이어하기도 함께 고를 수 있음")
	unlock()
	game.hud.accept.pressed.emit()
	game.hud.coin.pressed.emit()
	check(shop.shown==1 and game.coins.count()==1,"광고를 보는 동안 코인을 쓰지 않음")
	shop.ad_closed.emit(true)
	check(game.encore_lives==1 and game.sponsor.revived and game.coins.count()==1,"광고는 목숨 하나")
	game.resume()
	fall(8)
	var passed: int = game.sponsor.fall.passed
	check(game.hud.has("coin") and not game.hud.has("accept"),"광고는 한 번, 남은 코인 횟수는 유지")
	unlock()
	game.hud.coin.pressed.emit()
	game.resume()
	fall(9)
	check(game.mode=="result" and game.encore_failed and game.coins.count()==0,"앙코르도 코인 두 번까지")
	coins(1)
	shop.ads = false
	game.start_encore()
	fall(8)
	passed = game.sponsor.fall.passed
	unlock()
	game.hud.decline.pressed.emit()
	check(game.mode=="result" and game.encore_failed and game.encore_bars==passed,"끝내면 원래대로 강제 종영")
	shop.ads = false

func arcade():
	var a = game.arcade
	for pick in [a.WAX,a.KEYS,a.BURGER,a.MAZE,a.BIRD,a.CLAW,a.REMIX]:
		coins(1)
		a.open(pick)
		a.begin(false)
		var title: String = a.GAMES[pick].id
		var judge = a.judge
		if pick==a.MAZE:
			judge.room = 1
			judge.enter(1)
			for i in 5:
				judge.error_step(judge.notes[i],"wall",5000)
			a.fall(5000)
		else:
			var from := 3
			for n in judge.notes:
				if n.group<from and n.kind!="trap":
					judge.press(n.at,n.lane,1)
					if n.kind=="hold":
						judge.release(n.until,1)
			for ms in range(judge.groups[from][0],judge.end,40):
				a.update(ms)
				if a.step==a.Step.DOWN:
					break
		check(a.step==a.Step.DOWN and judge.lives==0,title+" 목숨이 다 됨")
		a.down_until = 0
		game.tick()
		check(a.step==a.Step.OFFER and game.hud.has("coin"),title+" 이어하기")
		var group: int = judge.fell_group
		var cell = judge.cell if pick==a.MAZE else null
		unlock()
		game.hud.coin.pressed.emit()
		check(a.judge==judge and judge.lives==5 and game.coins.count()==0 and a.step==a.Step.COUNT,title+" 풀 목숨으로 준비 숫자")
		if pick==a.MAZE:
			check(a.from_ms==5000 and judge.room==1 and judge.cell==cell,title+" 서 있던 자리 유지")
		else:
			var back: int = judge.groups[group][0]
			check(a.from_ms==a.lead_in(back) and judge.notes.all(func(n): return n.at<back or n.hit<0 and not n.missed),title+" 틀린 묶음부터 다시")
		a.count_until = 0
		game.tick()
		check(a.step==a.Step.PLAY and game.hud.hearts.lives==5,title+" 다시 시작")
		a.pause()
		check(judge.lives==5,title+" 멈춰도 목숨 유지")
	coins(1)
	a.open(a.WAX)
	a.begin(false)
	a.judge.lives = 0
	a.fall(3000)
	a.down_until = 0
	game.tick()
	unlock()
	game.go_back()
	check(a.step==a.Step.RESULT and game.coins.count()==1,"오락실도 끝내면 코인 없이 결과로")

func run():
	game = preload("res://main.tscn").instantiate()
	game.records = Records.new(file)
	game.arcade.shelf = preload("res://game/arcade/shelf.gd").new(file+".arcade")
	game.motion_file = file+".motion"
	root.add_child(game)
	game.set_process(false)
	check(not Link.new().sells_coins() and not game.coins.can_offer(),"SDK가 없는 기본형은 코인을 팔지 않음")
	game.sponsor.path = file+".ads"
	shop = Fake.new()
	game.sponsor.attach(shop)
	store()
	show()
	for i in 13:
		game.records.data.set_value(str(i),"rating",75)
	everywhere()
	encore()
	arcade()
	check(not preload("res://game/backup.gd").encode(game.records).contains("coins"),"기록 백업에 코인을 넣지 않음")
	game.sound.stop()
	game.free()
	await create_timer(0.6).timeout
	for path in [file,file+".motion",file+".ads",file+".arcade"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("코인 검사 %d개 중 %d개 실패"%[checks,failed])
	quit(1 if failed else 0)
