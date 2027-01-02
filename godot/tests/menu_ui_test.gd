extends SceneTree

# 편성표, 첫 입력, 해금 후 미리 보기. 기록과 시청권은 테스트 전용이다.
const AirButton = preload("res://game/air_button.gd")
const Catalog = preload("res://game/show_catalog.gd")
const Records = preload("res://game/records.gd")
const Shelf = preload("res://game/arcade/shelf.gd")
var game: BroadcastGame
var checks := 0
var failed := 0

func _initialize() -> void:
	run.call_deferred()
	create_timer(30).timeout.connect(func(): quit(2))

func check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		printerr("실패  ",title)

# 실제 버튼과 뒤쪽 다이얼이 터치를 함께 받지 않아야 한다.
func tap(button: Button) -> void:
	var at := button.get_global_rect().get_center()
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.global_position = at
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event,true)

func lineup() -> void:
	game.home(0)
	check("50%" in game.hud.tip.text and not game.dial.locks[0] and game.dial.locks[1],"첫 목표와 잠긴 채널 구분")
	tap(game.hud.schedule)
	check(game.hud.has("lineup") and not game.dial.visible,"편성표 열기")
	if not game.hud.has("lineup"):
		return
	check(game.hud.lineup.size()==Catalog.CHANNELS and "잠김" in game.hud.lineup[1].accessibility_name,"편성표 해금 조건")
	tap(game.hud.lineup[1])
	check(game.photos.spins==0,"편성표 선택은 다이얼 돌리기 업적에서 제외")
	check(game.picked()==1 and not game.hud.has("list") and game.dial.visible and not game.hud.has("launch"),"잠금 미리 보기만 가능")
	game.home(0)
	for band in 4:
		if band>0:
			tap(game.hud.bands[band])
		tap(game.hud.schedule)
		var slots: int = [Catalog.CHANNELS,Catalog.DESKS,game.arcade.GAMES.size(),game.cinema.FILMS.size()][band]
		check(game.hud.lineup.size()==slots,"채널 수 %d"%band)
		for i in slots:
			var row: Button = game.hud.lineup[i]
			check(game.board.get_global_rect().encloses(row.get_global_rect()),"편성표 안쪽 %d-%d"%[band,i])
			if band==1:
				var track := Catalog.desk_track(i)
				check(game.show_data(track).short in row.accessibility_name,"제작실 다이얼 순서 %d"%i)
				check(game.show_data(Catalog.previous_track(track)).short in row.accessibility_name,"제작실 잠금 조건 %d"%i)
		game.go_back()
		check(game.dial.visible and not game.hud.has("list") and game.hud.bands[band]==game.hud.schedule,"닫으면 선택 유지")
	check(game.tickets.left()==game.tickets.CAPACITY,"편성표와 미리 보기는 무료")

func swipe(by: Vector2, cancel := false, origin: Button = null) -> void:
	var start: Vector2 = game.board.get_global_transform()*game.hud.screen.get_center()
	if origin:
		start = origin.get_global_rect().get_center()
	for down in [true,false]:
		if not down:
			var drag := InputEventScreenDrag.new()
			drag.position = start+by
			root.push_input(drag,true)
		var event := InputEventScreenTouch.new()
		event.position = start if down else start+by
		event.pressed = down
		event.canceled = not down and cancel
		root.push_input(event,true)

func navigation() -> void:
	game.home(0)
	check(game.hud.today is AirButton and "오늘의 방송" in game.hud.today.accessibility_name,"오늘의 방송 아이콘 이름")
	swipe(Vector2(-10,2))
	swipe(Vector2(-105,150))
	swipe(Vector2(-120,0),true)
	check(game.hud.band==0,"짧거나 세로로 쓸거나 취소하면 유지")
	swipe(Vector2(-100,6))
	check(game.hud.band==1 and game.studio_mode,"왼쪽으로 쓸어 제작실")
	swipe(Vector2(-120,0))
	check(game.hud.band==2 and game.arcade.in_menu(),"다음은 오락실")
	swipe(Vector2(-120,0))
	check(game.hud.band==3 and game.cinema.in_menu(),"다음은 영화관")
	swipe(Vector2(-120,0))
	check(game.hud.band==0 and game.picked()==0,"네 방송국 순환")
	swipe(Vector2(120,0),false,game.hud.schedule)
	check(game.hud.band==3 and not game.hud.has("list"),"방송국 이름에서 반대 방향 순환")
	game.arcade.open(game.arcade.KEYS)
	tap(game.hud.more)
	await process_frame
	var speed := game.arcade.speed
	tap(game.hud.links[1])
	check(game.arcade.speed!=speed and game.hud.has("list"),"오락실 속도 조절 후 목록 유지")
	game.go_back()
	tap(game.hud.schedule)
	tap(game.hud.lineup_tabs[1])
	check(game.hud.band==2 and game.hud.lineup.size()==Catalog.DESKS,"편성표 안에서만 제작실 탐색")
	game.go_back()
	check(game.hud.band==2 and game.dial.visible,"편성표 닫으면 오락실 유지")
	tap(game.hud.schedule)
	tap(game.hud.lineup_tabs[0])
	tap(game.hud.lineup[0])
	check(game.mode=="home" and game.hud.band==0 and game.picked()==0,"편성표에서 다른 방송국으로 바로 이동")
	check(not game.hud.practice.is_visible_in_tree(),"연습은 처음에 접힘")
	swipe(Vector2(2,-115),false,game.hud.more)
	check(game.hud.practice.is_visible_in_tree() and not game.dial.visible,"더보기를 위로 쓸어 연습 펼치기")
	game.go_back()
	check(game.dial.visible and not game.hud.practice.is_visible_in_tree(),"뒤로 가기로 더보기 접기")
	tap(game.hud.more)
	await process_frame
	tap(game.hud.options)
	check(game.mode=="options" and game.tickets.left()==game.tickets.CAPACITY,"다시 펼쳐 방송 방식 열기")
	game.go_back()

func ticket_menu() -> void:
	var due := int(Time.get_unix_time_from_system())+300
	game.records.data.set_value("tickets","count",0)
	game.records.data.set_value("tickets","next_at",due)
	game.home(0)
	check(game.hud.free_practice.is_visible_in_tree() and "시범 보기" in game.hud.more.text,"0장일 때 무료 연습을 앞에 표시")
	tap(game.hud.more)
	await process_frame
	check(game.hud.watch_free.is_visible_in_tree() and not game.hud.practice.visible,"0장일 때 메뉴에서 시범 보기")
	game.tickets.refresh(due)
	check(game.hud.practice.is_visible_in_tree() and not game.hud.watch_free.visible and "무료 연습" in game.hud.more.text,"열어 둔 메뉴에서 충전 반영")
	tap(game.hud.list)
	check(not game.hud.has("list") and game.dial.visible,"바깥을 눌러 더보기 닫기")
	game.records.data.clear()

func studio_records() -> void:
	for i in Catalog.DESKS:
		var id := Catalog.record(Catalog.desk_track(i))
		game.records.data.set_value(str(id),"rating",70+i)
	game.home(Catalog.desk_track(0))
	for i in Catalog.DESKS:
		tap(game.hud.schedule)
		check(("%d.0%%"%(70+i)) in game.hud.lineup[i].accessibility_name,"제작실 기록 연결 %d"%i)
		tap(game.hud.lineup[i])
		check(game.picked()==Catalog.desk_track(i) and game.dial.value==i and game.hud.has("launch"),"제작실 선택과 다이얼 일치 %d"%i)
	check(game.tickets.left()==game.tickets.CAPACITY,"제작실 탐색에 시청권 유지")
	check(game.picked()==Catalog.Track.STUDIO_REMIX and game.dial.value==Catalog.DESKS-1,"마지막 칸은 리믹스")
	game.records.data.clear()

func opening() -> void:
	game.home(0)
	game.guide = false
	game.beat_ring = true
	game.hud.launch.pressed.emit()
	if game.mode=="countdown":
		game.resume()
	game.update_play(0)
	check(game.hud.has("ring") and not game.hud.beats.visible and "화면 어디든" in game.hud.judge.text,"첫 연습은 숟가락과 원으로 안내")
	game.guide = true
	game.refresh_ui()
	check(game.hud.beats.visible,"직접 켠 박자 점은 첫 연습에도 표시")
	game.guide = false
	game.beat_ring = false
	game.refresh_ui()
	check(game.hud.beats.visible and not game.hud.has("ring"),"박자 원을 끄면 점으로 안내")
	game.beat_ring = true
	game.finish()
	if game.mode=="countdown":
		game.resume()
	check(game.hud.beats.visible and game.play.practice>0,"다음 연습은 점으로 박자 표시")
	game.hud.skip_lessons.pressed.emit()
	for n in game.play.notes:
		if not n.demo:
			game.play.tap(n.at,1,n.kind=="up")
	game.play.advance(game.play.end)
	game.finish()
	check(game.hud.has("peek") and game.hud.peek.visible,"첫 별을 얻으면 새 방송 예고")
	var due := game.tickets.left()
	tap(game.hud.peek)
	check(game.picked()==1 and game.mode=="home" and game.tickets.left()==due,"시청권 차감 없이 새 채널로")
	game.hud.today.pressed.emit()
	# 날짜에 관계없이 다른 회차에서 오늘로 돌아온다.
	game.shorts.select((game.shorts.today+1)%7)
	tap(game.hud.daily)
	check(game.shorts.episode==game.shorts.today and game.hud.shoot.text=="%d화 시작"%(game.shorts.today+1),"오늘 회차 선택과 버튼 일치")

func remix_preview() -> void:
	game.records.data.set_value(str(Catalog.Track.PENGUIN),"rating",75)
	game.home(Catalog.Track.GIMBAP)
	game.begin(false)
	if game.mode=="countdown":
		game.resume()
	if game.hud.has("skip_lessons"):
		game.hud.skip_lessons.pressed.emit()
	for n in game.play.notes:
		if not n.demo:
			game.play.tap(n.at,1,n.kind=="up")
	game.play.advance(game.play.end)
	game.finish()
	check(game.hud.has("peek"),"김밥 뒤의 새 방송 예고")
	if game.hud.has("peek"):
		var due := game.tickets.left()
		tap(game.hud.peek)
		check(game.remix_mode and game.tickets.left()==due,"김밥 뒤 리믹스 무료 미리 보기")

func option_levels() -> void:
	game.records.data.set_value(str(Catalog.Track.PENGUIN),"rating",75)
	game.home(Catalog.Track.PUDDING)
	game.hud.options.pressed.emit()
	game.hud.options_level.pressed.emit()
	game.hud.edition_types[1].pressed.emit()
	game.hud.rates[2].pressed.emit()
	game.go_back()
	check(game.mode=="options","방송 방식에서 연 난이도 창은 방송 방식으로 돌아간다")
	if game.mode!="options":
		return
	var picked: String = game.hud.options_level.state
	check("하드" in picked and "1.08" in picked,"난이도 선택이 방송 방식에 반영")
	for key in ["coop","series"]:
		game.hud[key].pressed.emit()
		check(game.hud.options_level.state=="기본 속도 고정" and not game.editions.challenge(),"고정 빠르기와 실제 설정 일치 "+key)
		game.hud["solo" if key=="coop" else "series"].pressed.emit()
		check(game.hud.options_level.state==picked and game.editions.challenge(),"혼자 하기 선택 복원 "+key)
	game.go_back()
	check(game.mode=="home" and game.hud.level.label.ends_with(picked),"홈에 같은 난이도 유지")
	game.hud.difficulty.pressed.emit()
	game.go_back()
	check(game.mode=="home","홈에서 연 난이도는 홈으로 복귀")

func result_navigation() -> void:
	var camera := Catalog.Track.CAMERA
	game.records.data.set_value(str(Catalog.prerequisite(Catalog.record(camera))),"rating",75)
	game.home(camera)
	game.begin(false)
	game.finish()
	var left := game.tickets.left()
	var choices := game.ui.find_children("*","Button",true,false).filter(func(b): return b.text=="방송 선택")
	check(choices==[game.hud.back],"결과의 방송 선택은 왼쪽 위 한 곳에만 표시")
	check(game.hud.back.get_theme_stylebox("normal") is StyleBoxEmpty,"방송 선택은 배경 없는 링크")
	check(game.hud.back.get_rect().end.y<=game.hud.heading.position.y,"방송 선택 아래에 방송 제목 배치")
	tap(game.hud.back)
	check(game.mode=="home" and game.picked()==camera and game.tickets.left()==left,"제작실 결과에서 카메라실로 무료 이동")
	game.begin(true)
	game.finish()
	tap(game.hud.back)
	check(game.mode=="home" and game.picked()==camera and game.tickets.left()==left,"시범 결과에서 방송 선택으로 무료 이동")

func arcade_result_navigation() -> void:
	var arc := game.arcade
	game.records.data.set_value("tickets","count",5)
	arc.open(arc.BURGER)
	for watch in [false,true]:
		arc.begin(watch)
		arc.finish()
		var left := game.tickets.left()
		var choices := game.ui.find_children("*","Button",true,false).filter(func(b): return b.text=="오락실")
		check(choices==[game.hud.back] and game.hud.back.get_theme_stylebox("normal") is StyleBoxEmpty,"오락실 복귀 링크는 왼쪽 위에 하나")
		check(game.hud.back.get_rect().end.y<=game.hud.heading.position.y and game.hud.heading.text==arc.full_title(arc.BURGER),"뒤로 가기 아래에 게임 제목 표시")
		for link in ([game.hud.watch] if watch else [game.hud.same_map,game.hud.next_game]):
			check(link.get_theme_stylebox("normal") is StyleBoxEmpty and link.size.y>=48 and link.position.y>game.hud.go.get_rect().end.y,"오락실 하단은 배경 없는 글자 링크")
		tap(game.hud.back)
		check(arc.in_menu() and arc.pick==arc.BURGER and game.tickets.left()==left,"결과에서 방금 한 오락실 게임으로 무료 복귀")

func cherry_return() -> void:
	for track in [Catalog.Track.OFFICE,Catalog.desk_track(Catalog.DESKS-2),Catalog.Track.REMIX]:
		game.records.data.set_value(str(Catalog.record(track)),"rating",75)
		game.home(track)
		var regular: int = game.regular_pick
		game.hud.extras.pressed.emit()
		game.hud.cherry.pressed.emit()
		game.cherry_view.open()
		if track==Catalog.Track.OFFICE:
			game.hud.back.pressed.emit()
		else:
			game.go_back()
		check(game.mode=="editions" and game.editions.listing and not game.cherry_mode,"체리에서 번외편 목록 복귀 %d"%track)
		game.go_back()
		check(game.mode=="home" and game.picked()==track and game.regular_pick==regular,"체리 종료 후 이전 채널 복원 %d"%track)

	game.home(Catalog.Track.OFFICE)
	game.hud.extras.pressed.emit()
	game.hud.cherry.pressed.emit()
	game.hud.demo.pressed.emit()
	game.pause()
	var left := false
	for button in game.ui.find_children("*","Button",true,false):
		if button.text=="방송 선택":
			button.pressed.emit()
			left = true
			break
	check(left and game.mode=="home" and game.picked()==Catalog.Track.OFFICE,"체리 시범을 멈추고 방송 선택으로 복귀")

func run() -> void:
	var path := "user://menu-ui-%d.cfg"%OS.get_process_id()
	game = preload("res://main.tscn").instantiate()
	game.records = Records.new(path)
	game.arcade.shelf = Shelf.new(path+".arcade")
	game.motion_file = path+".motion"
	game.sponsor.path = path+".ads"
	root.add_child(game)
	game.set_process(false)
	game.stage.reduced = true
	await process_frame
	lineup()
	await navigation()
	await ticket_menu()
	studio_records()
	opening()
	remix_preview()
	option_levels()
	result_navigation()
	arcade_result_navigation()
	cherry_return()
	game.sound.stop()
	game.sound.tap.stop()
	await create_timer(0.15).timeout
	game.queue_free()
	await create_timer(0.6).timeout
	for file in [path,path+".motion",path+".ads",path+".arcade"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("메뉴 UI 검사 %d개 중 %d개 실패"%[checks,failed])
	quit(1 if failed else 0)
