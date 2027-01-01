extends SceneTree

const Records = preload("res://game/records.gd")
const Backup = preload("res://game/backup.gd")
const Book = preload("res://game/shorts_book.gd")
const Tier = preload("res://game/difficulty.gd").Tier
var game: BroadcastGame
var checks := 0
var failed := 0
var tmp := "user://shorts-%d"%OS.get_process_id()

func _initialize() -> void:
	run.call_deferred()
	create_timer(35).timeout.connect(func(): quit(1))

func check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		printerr("실패  ",title)

func take(miss := false) -> void:
	var p := game.play
	check(game.mode=="countdown" and p.short_take and p.start==p.bar_times[12],"13구간 준비")
	check(not game.coop_mode and not p.hearts and p.exact_ms==55 and p.continuous,"혼자, 기본 판정, 목숨 없음")
	game.resume()
	for n in p.notes:
		if n.at>=p.start and not miss:
			game.press(n.at,1,n.kind=="up")
		if n.at>=p.start:
			game.update_play(n.at)
	game.update_play(p.ending_ms+20)
	check(game.mode=="play" and game.hud.has("closing") and not game.hud.has("special"),"마지막까지 진행")
	check(p.result().rating==(0.0 if miss else 100.0),"구간 집계")
	game.finish()

func run() -> void:
	game = preload("res://main.tscn").instantiate()
	game.records = Records.new(tmp+".cfg")
	game.motion_file = tmp+".motion"
	game.sponsor.path = tmp+".ads"
	root.add_child(game)
	game.set_process(false)
	game.home(0)
	game.hud.today.pressed.emit()
	var s := game.shorts
	check(game.mode=="shorts" and s.episode==0 and s.stars()==0,"첫 화면")
	s.select(7)
	check(s.episode==0 and not game.hud.has("bonus"),"보너스 잠김")
	s.select(3)
	s.start()
	game.count_until = Time.get_ticks_msec()+190
	game.clock.update_countdown()
	check(game.mode=="play" and game.start_ms<game.play.start,"김밥 시작 전 판정 열림")
	var first := game.play.start
	game.press(first-121,1,false)
	check(game.play.result().hits==0 and game.play.penalties.is_empty(),"범위 밖 준비 입력")
	game.press(first-100,1,false)
	check(game.play.result().hits==1 and game.play.result().exact==0,"첫 박 빠른 입력 허용")
	game.pause()
	check(game.start_ms==first and game.play.result().hits==0,"준비 중 멈춰도 직전 구간 제외")
	s.close()
	game.hud.today.pressed.emit()
	game.hud.shoot.pressed.emit()
	check(game.play.lessons==[12] and not game.play.hearts,"쇼츠는 실제 첫 구간만 연습")
	game.resume()
	game.finish()
	check(s.results.is_empty() and game.play.after_lessons,"연습을 기록하지 않고 첫 장면으로")
	check(game.play.total==12,"푸딩 12타")
	game.go_back()
	check(game.mode=="pause","준비 중 멈춤")
	game.go_back()
	game.resume()
	var p := game.play
	for mask in 16:
		p.rewind(p.start)
		for i in 4:
			if mask&(1<<i):
				p.tap(roundi(p.bar_starts[-1]+p.beat_ms*i),1)
		var landing := 3 if mask==10 else 2 if (mask&10)==10 else 1
		check(p.cherry_landing()==landing,"체리 네 박 %d"%mask)
	game.pause()
	check(game.start_ms>=p.start,"되감기 경계")
	game.clock.show_demo()
	game.pause()
	check(game.play==p and game.mode=="pause","시범 후 복귀")
	s.close()
	game.session.relay = true
	game.session.tier = Tier.PRO
	game.series = true
	game.home(2)
	game.hud.today.pressed.emit()
	s.start()
	take(true)
	check(game.mode=="shorts" and s.finished and s.score==0 and s.landing==1,"모두 놓쳐도 결말")
	game.hud.shoot.pressed.emit()
	take()
	check(s.landing==3 and s.score==1000 and s.personal_best,"재도전 성공")
	check(game.ui.get_children().all(func(n): return not n is Button or n.size.y>=48),"결과 조작 영역")
	game.hud.next_show.pressed.emit()
	check(s.episode==1 and not s.finished,"다음 회 예고")
	for i in range(1,8):
		game.records.data.set_value("tickets","count",5)
		s.select(i)
		check(s.episode==i,"특집 선택 %d"%i)
		s.start()
		for j in s.SHOWS[i].size():
			take()
		check(game.mode=="shorts" and s.finished and s.best(i)==1000,"최고 기록 %d"%i)
		check(s.unlocked==(i==4),"별 14개 돌파 최초 한 번")
	check(Book.read(game.records,Book.DAY)==s.date and s.stars()==21,"오늘의 금도장과 별")
	check(game.records.count()==0 and not game.records.unlocked(1) and game.sponsor.plays==0,"본방과 광고 분리")
	check(Book.read(Records.new(tmp+".cfg"),0)==1000,"기기 재시작")
	var copy := Records.new(tmp+".copy")
	var text := Backup.encode(game.records)
	check(Backup.merge(copy,text) and Backup.encode(copy)==text,"기록 이동")
	var bad: Dictionary = JSON.parse_string(text)
	bad.shorts[0] = 1001
	check(not Backup.merge(copy,JSON.stringify(bad)),"잘못된 기록 차단")
	s.select(0)
	s.start()
	take(true)
	check(s.best(0)==1000 and Book.read(game.records,Book.LANDING)==3 and not s.stamped,"좋은 기록 유지")
	game.hud.back.pressed.emit()
	check(game.mode=="shorts" and not s.finished and s.episode==0,"결과 왼쪽 위에서 같은 회차로 복귀")
	game.go_back()
	check(game.mode=="home" and game.channel==2 and game.coop_mode and game.session.is_pro() and game.series and not s.active,"설정과 채널 복귀")
	game.session.relay = false
	game.session.tier = Tier.NORMAL
	game.series = false
	game.home(0)
	game.begin(false)
	check(game.play.start==0 and game.play.hearts and game.play.total==68 and not game.play.short_take,"본방 68타 유지")
	game.finish()
	game.hud.today.pressed.emit()
	check(game.mode=="shorts" and s.episode==0,"결과에서 바로 재촬영")
	game.sound.stop()
	game.queue_free()
	await create_timer(0.45).timeout
	for suffix in [".cfg",".ads",".motion"]:
		if FileAccess.file_exists(tmp+suffix):
			DirAccess.remove_absolute(tmp+suffix)
	print("체리의 행방 검사 %d개 중 %d개 실패"%[checks,failed])
	quit(1 if failed else 0)
