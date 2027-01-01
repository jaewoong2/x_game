extends SceneTree

const A = preload("res://game/achievements.gd")
const Book = A.Book
const Records = A.Records
const Backup = A.Backup
const Shelf = preload("res://game/arcade/shelf.gd")
const Card = preload("res://game/ui/photo_card.gd")
const Round = preload("res://game/round.gd")
var path := "user://photos-%d.cfg"%OS.get_process_id()
var game: BroadcastGame
var failed := 0
var checks := 0

func check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		printerr("실패  ",title)
		failed += 1

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	game = preload("res://main.tscn").instantiate()
	game.records = Records.new(path)
	game.arcade.shelf = Shelf.new(path+".arcade")
	game.motion_file = path+".motion"
	var r := game.records
	r.data.set_value("0","rating",50)
	r.data.set_value("0","solo_longest",30)
	root.add_child(game)
	game.set_process(false)
	check(A.count(r)==2 and Book.unread(r,1) and Book.unread(r,2),"첫 실행 소급 및 1인 콤보")
	check(game.photos.evaluate().is_empty() and A.count(r,true)==2,"중복 현상 방지")
	conditions()
	difficulty()
	mistakes()
	settings()
	backup()
	navigation()
	marathon()
	game.home(0)
	game.sound.stop()
	await process_frame
	game.queue_free()
	for frame in 40:
		await process_frame
	for file in [path,path+".arcade",path+".motion",path+".json",path+".copy"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("업적 사진 검사 %d개 중 %d개 실패"%[checks,failed])
	quit(1 if failed else 0)

func conditions() -> void:
	var r := game.records
	var arc := game.arcade
	for i in 5:
		r.data.set_value(str(i),"rating",100)
		r.data.set_value(str(i),"crown",true)
	r.data.set_value("7","rating",50)
	r.data.set_value("0","pro_rating",90)
	r.data.set_value("6","bars",20)
	r.record_edition("boss","hard124",70,true)
	for i in 3:
		A.Shorts.keep(r,i,500)
	A.Shorts.keep(r,A.Shorts.LANDING,2)
	arc.shelf.data.set_value("wax/1","rating",10)
	arc.shelf.data.set_value("keys2","combo",1)
	arc.shelf.data.set_value("backrooms/1","tapes",3)
	arc.shelf.data.set_value("bird/2","rating",70)
	check(game.photos.evaluate()==[3,4,5,6,7,8,9,10,13,14,18,20,21,22],"기존 성적·왕관·번외편·오락실·체리 소급")
	for value in [20.0,47.9,50.0,87.9,90.0]:
		A.rating(r,value,false)
	check(game.photos.evaluate().is_empty(),"경계 밖에서 비밀 사진 잠금 유지")
	A.rating(r,49.9,false)
	check(game.photos.evaluate()==[12] and not Book.date(r,25),"한 끗만 달성")
	A.rating(r,80,true)
	check(game.photos.evaluate()==[11,25],"탈락과 기본 12장 완성 보너스 동시 지급")
	for i in 12:
		arc.shelf.add_toy(i)
	var legacy := Records.new(path+".old")
	Book.merge(legacy,{"unlock_17":20261231,"seen_17":1})
	check(A.progress(legacy,arc)[17]==20 and Book.date(legacy,17)==20261231 and not Book.unread(legacy,17),"기존 컬렉터 사진의 달성일과 열람 상태 유지")
	for i in range(12,19):
		arc.shelf.add_toy(i)
	check(A.progress(r,arc)[17]==19 and game.photos.evaluate().is_empty(),"19종에서는 컬렉터 사진 잠금")
	arc.shelf.add_toy(19)
	Book.keep(r,"series",800)
	Book.keep(r,"coop",850)
	var burger := arc.make_judge(arc.chart(arc.BURGER),false)
	burger.hits = burger.total
	var trap: Dictionary = burger.notes.filter(func(n): return n.kind=="trap").front()
	trap.hit = trap.at
	A.arcade_result(r,"burger",burger)
	check(Book.stat(r,"clean_burger")==0,"함정 피격 시 한입 타워 제외")
	trap.hit = -1
	A.arcade_result(r,"burger",burger)
	check(game.photos.evaluate()==[15,16,17,19],"연속·교대·말랑이·한입 타워")
	Book.keep(r,"squish",49)
	check(A.evaluate(r,arc,19).is_empty(),"한 번 모자란 카운터")
	Book.keep(r,"squish",50)
	check(A.evaluate(r,arc,20)==[23,24] and A.count(r)==25,"기존 25장")
	for id in A.photos:
		var texture := Card.texture(id)
		check(texture.get_width()==texture.get_height() and texture.get_width()>=500,"정사각 원화 "+A.number(id))
	check(A.number(25)=="#EX" and Card.texture(25).resource_path.ends_with("achievements_ex.png"),"기존 보너스 번호 유지")
	check(A.number(26)=="#25" and Card.texture(26).atlas.resource_path.ends_with("achievements5.png"),"다섯째 시트 시작")
	check(A.number(37)=="#36" and Card.texture(37).atlas.resource_path.ends_with("achievements6.png"),"여섯째 시트 끝")

func difficulty() -> void:
	var r := game.records
	var arc := game.arcade
	r.record_edition("boss","hard100",90,true)
	r.record_edition("boss","hard124",89.9,true)
	r.record_edition("0","live92",69.9,false)
	r.record_edition("0","hard108",70,false)
	r.record_edition("1","hard100",69.9,false)
	arc.shelf.data.set_value("keys2","rating",70)
	var p := A.progress(r,arc)
	check(p[27]==2 and p[29]==2 and game.photos.evaluate().is_empty(),"속도별 중복 제외와 하드·배속 경계")
	r.record_edition("0","live92",70,false)
	r.record_edition("1","hard100",70,false)
	r.record_edition("boss","hard124",90,true)
	arc.shelf.data.set_value("wax/2","rating",70)
	check(game.photos.evaluate()==[26,27,28,29],"난이도 조합과 오락실 세 종 소급")

func mistakes() -> void:
	var r := game.records
	var play := Round.new(game.shows[0],false,-1,false,true)
	play.hearts = true
	var notes := play.notes.filter(func(n): return not n.demo)
	for n in notes.slice(0,-1):
		play.tap(n.at,1,n.kind=="up")
	play.penalties.append(notes[-1].at)
	A.take(r,play,play.result())
	check(game.photos.evaluate().is_empty(),"놓친 박 주변의 헛탭을 무실수 입력으로 세지 않음")
	play.penalties.clear()
	A.take(r,play,play.result())
	check(game.photos.evaluate()==[30],"딱 한 박만 놓침")
	play = Round.new(game.shows[0],false,-1,false,true)
	play.hearts = true
	for n in play.notes:
		if not n.demo:
			play.tap(n.at,1,n.kind=="up")
	play.penalties.append(play.end-1)
	A.take(r,play,play.result())
	check(game.photos.evaluate()==[31],"전부 맞히고 헛탭 한 번")
	play = Round.new(game.shows[0],false,-1,false,true)
	play.hearts = true
	var late := play.notes.filter(func(n): return not n.demo)
	for n in late.slice(4,19):
		play.tap(n.at,1,n.kind=="up")
	var start := play.resume_at(late[18].at)
	play.pause_at(start,late[18].at)
	for n in late:
		if n.at>=start:
			play.tap(n.at,1,n.kind=="up")
	var score := play.result()
	play.fell_at = play.end-1
	A.take(r,play,score)
	check(game.photos.evaluate().is_empty(),"피버 후 탈락 제외")
	play.fell_at = -1
	score.lives = 1
	score.rating = 49.9
	A.take(r,play,score)
	check(game.photos.evaluate()==[32],"일시정지 이전 회복 유지 및 하트 조건 미달")
	score.rating = 50
	A.take(r,play,score)
	check(game.photos.evaluate()==[33],"마지막 하트 경계")

func settings() -> void:
	var r := game.records
	game.home(0)
	game.settings_view.set_cues(2)
	game.settings_view.set_timing(1)
	game.set_motion(1)
	game.mute()
	game.begin(false)
	check(game.play.photo_options==["guided","silent","still"],"시작 설정 세 가지")
	game.session.tier = Difficulty.Tier.PRO
	check(A.options(game).is_empty(),"프로 PD는 설정 사진 제외")
	game.session.tier = Difficulty.Tier.NORMAL
	game.editions.active = true
	check(A.options(game).is_empty(),"하드·배속·번외편에서는 설정 사진 제외")
	game.editions.active = false
	game.pause()
	game.mute()
	game.mute()
	game.settings_view.set_cues(1)
	game.settings_view.set_cues(2)
	check(game.play.photo_options==["still"],"중간 변경 후 되돌린 조건만 제외")
	game.home(0)
	game.begin(false)
	for n in game.play.notes:
		if not n.demo:
			game.play.tap(n.at,1,n.kind=="up")
	game.play.advance(game.play.end)
	game.finish()
	check(Book.date(r,34)>0 and Book.date(r,36)>0 and Book.date(r,37)>0 and not Book.date(r,35),"같은 정규 방송에서 설정 3장")
	game.home(0)
	game.mute()
	game.set_motion(2)
	game.settings_view.set_timing(0)
	game.settings_view.set_cues(0)
	game.begin(false)
	var score := game.play.result()
	score.lives = 2
	score.rating = 69.9
	A.take(r,game.play,score)
	check(not Book.stat(r,"no_cues"),"안내 없음 70% 미만")
	score.rating = 70
	A.take(r,game.play,score)
	check(game.photos.evaluate()==[35] and A.count(r)==37,"안내 없음 70%와 전체 37장")
	game.home(0)
	game.settings_view.set_cues(1)

func backup() -> void:
	var r := game.records
	Book.seen(r,1)
	var exported := Backup.encode(r)
	var copy := Records.new(path+".copy")
	copy.data.set_value(Book.SECTION,"unlock_1",20010101)
	copy.data.set_value(Book.SECTION,"unlock_25",20251231)
	Book.seen(copy,25)
	Book.keep(copy,"squish",20)
	check(Backup.merge(copy,exported) and A.count(copy)==37 and not Book.unread(copy,1),"미열람 및 전체 백업")
	check(not Book.unread(copy,25) and Book.date(copy,25)==20251231 and Book.stat(copy,"still")==1,"기존 보너스 열람일과 새 설정 업적 병합")
	check(Book.date(copy,1)==20010101 and Book.stat(copy,"squish")==50,"이른 달성일과 큰 카운터 우선")
	var doc: Dictionary = JSON.parse_string(exported)
	doc.achievements = {"unlock_1":20000229,"stat_squish":2}
	check(Backup.merge(copy,JSON.stringify(doc)) and Book.date(copy,1)==20000229 and Book.stat(copy,"squish")==50,"윤년 및 반복 병합")
	var before := copy.data.encode_to_text()
	doc.records[1].longest = 55
	for bad in [{"unlock_1":20230229},{"unlock_39":20260101},{"seen_2":1},{"stat_squish":51},{"stat_still":2},{"stat_hat":0.5},[]]:
		doc.achievements = bad
		check(not Backup.merge(copy,JSON.stringify(doc)) and copy.data.encode_to_text()==before,"잘못된 백업 전체 거부")
	doc.erase("achievements")
	r.data.clear()
	game.arcade.shelf.data.clear()
	var file := FileAccess.open(path+".json",FileAccess.WRITE)
	file.store_string(JSON.stringify(doc))
	file.close()
	check(game.Extras.transfer(game,"restore",path+".json").contains("반영") and Book.date(r,3)>0,"이전 백업 복원 직후 소급")

func navigation() -> void:
	var r := game.records
	r.data.clear()
	game.home(0)
	game.begin(true)
	game.finish()
	check(not r.data.has_section(Book.SECTION) and not game.hud.has("photo_link"),"자동 보기 제외")
	var practice := Round.new({"patterns":"0"},false,0)
	A.take(r,practice,practice.result())
	check(not r.data.has_section(Book.SECTION),"구간 연습 제외")
	game.home(0)
	game.begin(false)
	for n in game.play.notes:
		if not n.demo:
			game.play.tap(n.at,1,n.kind=="up")
	game.play.advance(game.play.end)
	game.finish()
	check(game.hud.has("photo_link") and game.sponsor.new_photos and not game.sponsor.planned,"실전 결과 배너 및 광고 연기")
	game.hud.photo_link.pressed.emit()
	check(game.mode=="album" and game.photos.selected==0 and game.hud.photo_cards.size()==9,"여러 장은 목록으로")
	game.hud.photo_cards[1].pressed.emit()
	check(game.hud.has("preview") and not Book.unread(Records.new(path),1),"상세를 열 때 열람 저장")
	game.go_back()
	game.hud.next_photos.pressed.emit()
	game.hud.photo_cards[11].pressed.emit()
	check(not game.hud.has("preview"),"비밀 사진 저장 차단")
	game.go_back()
	check(game.photos.page==1,"목록 위치 유지")
	game.photos.filter(3)
	check(game.hud.photo_cards.keys()==[5,17,18,19,20,29,38],"오락실 필터")
	game.photos.filter(5)
	check(game.hud.photo_cards.keys()==[30,31,32,33],"실수 필터")
	game.photos.filter(6)
	check(game.hud.photo_cards.keys()==[34,35,36,37],"설정 필터")
	game.photos.open(37)
	game.go_back()
	check(game.photos.page==3 and game.hud.photo_cards.has(37),"36번에서 네 번째 쪽으로 복귀")
	game.hud.next_photos.pressed.emit()
	check(game.hud.photo_cards.keys()==[38,25],"인형뽑기와 보너스 마지막 쪽")
	game.close_album()
	check(game.mode=="result" and not game.hud.has("photo_link"),"결과로 복귀")
	game.home(0)
	game.stage.reduced = true
	game.photos.spins = 19
	game.turn_dial(1)
	game.hud.photo_link.pressed.emit()
	check(game.photos.selected==24 and game.hud.has("preview"),"단일 사진 바로 열기")
	game.go_back()
	check(game.hud.photo_cards.has(24),"원래 사진이 있는 쪽으로 복귀")
	game.close_album()
	var arc := game.arcade
	Book.keep(r,"squish",49)
	arc.open(arc.TOY)
	arc.play_toy()
	arc.feel("squish",0.5)
	game.hud.photo_link.pressed.emit()
	game.close_album()
	check(game.mode=="arcade" and arc.step==arc.Step.TOY and arc.view()!=null and Book.date(r,23)>0,"말랑이 방 복귀")

func marathon() -> void:
	game.home(0)
	var r := game.records
	r.data.clear()
	r.data.set_value("tickets","count",5)
	for i in 5:
		r.data.set_value(str(i),"rating",50)
	game.photos.evaluate()
	game.series = true
	game.begin(false)
	for i in 5:
		for n in game.play.notes:
			if not n.demo:
				game.play.tap(n.at,1,n.kind=="up")
		game.play.advance(game.play.end)
		game.finish()
		if i<4:
			check(game.mode=="play" and not game.hud.has("photo_link"),"연속 방송 중 배너 숨김")
	check(game.mode=="result" and game.hud.has("photo_link") and Book.date(r,15)>0,"다섯 편 평균과 마지막 배너")
	game.home(0)
	game.series = false
	game.session.relay = true
	game.begin(false)
	for n in game.play.notes:
		if not n.demo:
			game.play.tap(n.at,1,n.kind=="up")
	game.play.advance(game.play.end)
	game.finish()
	check(Book.date(r,16)>0 and game.hud.has("photo_link"),"2인 교대 실전 합산")
