extends SceneTree

# ./scripts/run-godot.command --headless --script "$PWD/scripts/check_game_contracts.gd"
const Catalog = preload("res://game/show_catalog.gd")
const Records = preload("res://game/records.gd")
var game: BroadcastGame
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		printerr("실패  ",label)
		failures += 1

func run() -> void:
	var file := "user://contracts-%d.cfg"%Time.get_ticks_usec()
	game = preload("res://main.tscn").instantiate()
	game.records = Records.new(file)
	game.motion_file = file+".motion"
	game.sponsor.path = file+".sponsor"
	root.add_child(game)
	game.set_process(false)
	check_toggles()
	check_buttons()
	check_results()
	game.sound.stop()
	game.free()
	await create_timer(0.55).timeout
	for suffix in ["",".motion",".sponsor"]:
		if FileAccess.file_exists(file+suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(file+suffix))
	print("화면·입력·저장 검사 %d개 중 %d개 실패"%[checks,failures])
	quit(1 if failures else 0)

func check_toggles() -> void:
	game.home(0)
	var sound: Button = game.hud.sound
	game.mute()
	check(sound==game.hud.sound and game.muted,"소리 버튼 유지")
	game.mute()
	game.settings()
	var motion: Button = game.hud.motion
	var cues: Button = game.hud.cues
	game.set_motion(1)
	game.settings_view.set_cues(2)
	check(motion==game.hud.motion and cues==game.hud.cues and game.guide,"설정 단추 유지")
	game.records.data.set_value("3","rating",50)
	game.options()
	var launch: Button = game.hud.launch
	game.toggle_series()
	game.toggle_coop()
	check(launch==game.hud.launch and game.series and game.coop_mode,"방식 전환 중 시작 단추 유지")
	game.toggle_series()
	game.toggle_coop()

func touch(id: int, at: Vector2, down: bool, canceled := false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = id
	event.position = at
	event.pressed = down
	event.canceled = canceled
	game._input(event)

func check_buttons() -> void:
	game.home(0)
	game.begin(false)
	game.start_us = Time.get_ticks_usec()-10000000
	var button: Vector2 = game.hud.pause.get_global_rect().get_center()
	for canceled in [false,true]:
		touch(1,button,true)
		touch(1,Vector2(100,350),false,canceled)
		check(game.play.next==0,"일시정지 단추에서 시작한 포인터의 떼기·취소 차단")
	game.pause()
	var sound: Vector2 = game.hud.sound.get_global_rect().get_center()
	touch(2,sound,true)
	game.resume()
	game.start_us = Time.get_ticks_usec()-30000000
	var before := game.play.next
	touch(2,Vector2(100,350),false)
	check(game.play.next==before,"화면 전환 뒤 소리 단추 떼기 차단")
	touch(2,Vector2(100,350),true)
	check(game.play.next>before,"같은 번호의 새 입력 허용")

func check_results() -> void:
	game.home(0)
	game.toggle_coop()
	game.begin(false)
	game.records.save_error = true
	game.finish()
	check(game.news.contains("2인") and game.next_goal()=="막상막하예요!","저장 실패와 교대 결과 분리")
	game.toggle_coop()
	for track in [6,7,8,9,10,11]:
		var id: int = track+1
		game.records.data.clear()
		game.records.data.set_value(str(id),"rating",89.99)
		check(game.records.special_endings().is_empty(),"제작실 %d번 엔딩 경계 미만"%id)
		game.records.data.set_value(str(id),"rating",90.0)
		check(game.records.special_endings()==[track],"제작실 %d번 엔딩 90%%"%id)
		game.home(track)
		game.begin(false)
		game.finish()
		check(game.hud.has("album"),"제작실 %d번 결과의 앨범"%id)
		game.album(-1)
		var title: String = game.show_data(track).short+" 엔딩"
		var found := false
		for node in game.ui.get_children():
			if node is Button and node.text==title:
				node.pressed.emit()
				found = true
				break
		check(found and game.selected==Catalog.album_slot(track) and Catalog.album_track(game.selected)==track,"제작실 %d번 앨범 선택"%id)
