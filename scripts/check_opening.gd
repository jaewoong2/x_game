extends SceneTree

# measure_runtime.py가 만든 격리 사본에서 실제 시작 장면과 터치 경로를 검사한다.
var failures := 0
var checks := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		printerr("실패  ",message)
		failures += 1

func press(down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = root.get_visible_rect().size*0.5
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	root.push_input(event,true)

func scenario(scene: PackedScene, kind: String) -> void:
	var entry = scene.instantiate()
	root.add_child(entry)
	var player = entry.sound.lobby
	var playback = player.get_stream_playback()
	check(player.playing and entry.sound.lead==-1,"첫 프레임부터 메뉴 반주")
	check(entry.title.reduced and entry.shift==47,"동작 줄이기와 소리 보정값")
	var board: Rect2 = entry.board.get_global_rect()
	if kind=="early":
		press(true)
		press(false)
		check(entry.started and entry.title.enter.disabled,"로딩 중 탭 예약")
	elif kind=="hold":
		press(true)
		check(entry.holding,"버튼 누름")
	elif kind=="resume":
		press(true)
		entry.notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_OUT)
		press(false)
		check(not player.playing and not entry.started,"이탈 중 떼기 취소")
	var until := Time.get_ticks_msec()+10000
	while entry.worker.is_alive() and Time.get_ticks_msec()<until:
		await process_frame
	await process_frame
	await process_frame
	if kind=="hold":
		check(not entry.game,"누르는 동안 장면 유지")
		press(false)
	elif kind=="resume":
		check(not entry.game,"백그라운드에서 장면 유지")
		entry.notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_IN)
		playback = player.get_stream_playback()
	for i in 4:
		await process_frame
	var game = entry.game
	check(is_instance_valid(game),"본체 연결")
	if game:
		check(game.board.get_global_rect().is_equal_approx(board),"안전 영역 유지")
		check(game.stage.reduced and game.shift==47,"본체 설정 유지")
		if kind=="resume":
			check(game.mode=="title","복귀 후 타이틀")
			press(true)
			press(false)
		check(game.mode=="home" and game.sound.lead==0,"첫 방송 선택")
		check(game.sound.lobby==player and player.get_stream_playback()==playback,"음악 재시작 없음")
		await process_frame
		await process_frame
		check(not ResourceLoader.has_cached("res://art/tv/title_studio.png"),"타이틀 전용 그림 해제")
		check(game.hud.left.accessibility_name+game.hud.right.accessibility_name=="테레비트","방송 선택 로고")
		game.go_back()
		check(game.mode=="title" and game.hud.title.background!=null,"타이틀 복귀")
		press(true)
		press(false)
		check(game.mode=="home","타이틀 재입력")
	entry.sound.stop()
	entry.queue_free()
	await create_timer(0.2).timeout

func run() -> void:
	var project_name := str(ProjectSettings.get_setting("application/config/name"))
	if not project_name.begins_with("HanipBench-") or OS.get_user_data_dir().get_file()!=project_name:
		quit(2)
		return
	var settings := ConfigFile.new()
	settings.set_value("screen","reduce",1)
	settings.set_value("sound","shift",47)
	if settings.save("user://motion.cfg")!=OK:
		quit(2)
		return
	var scene = load(ProjectSettings.get_setting("application/run/main_scene"))
	for kind in ["early","hold","resume"]:
		await scenario(scene,kind)
	DirAccess.remove_absolute("user://motion.cfg")
	print("OPENING ",checks," checks, ",failures," failed")
	quit(int(failures>0))
