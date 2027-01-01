extends SceneTree

var checks := 0
var failed := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		printerr("실패  ",label)

func _initialize() -> void:
	run.call_deferred()

func tap(button: Button) -> void:
	var where := button.get_global_rect().get_center()
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = where
		root.push_input(event,true)
		await process_frame

func run() -> void:
	var game = load("res://main.tscn").instantiate()
	var path := "user://idle-test-%d.cfg"%OS.get_process_id()
	game.records = load("res://game/records.gd").new(path)
	game.motion_file = path+".motion"
	root.add_child(game)
	var sound = game.sound
	game.motion_mode = 2
	game.apply_motion()
	game.home(0)
	var track = sound.lobby.get_stream_playback()
	var deadline := Time.get_ticks_msec()+4000
	while sound.is_processing() and Time.get_ticks_msec()<deadline:
		await process_frame
	check(not sound.opening and not sound.is_processing() and sound.lobby.playing,"첫 박 보정 뒤에는 반주만 재생")
	sound.lead = 1
	check(sound.is_processing(),"리믹스 악기 직접 변경 시 전환 시작")
	sound._process(0.05)
	var gain := db_to_linear(sound.lobby.stream.get_sync_stream_volume(2))
	check(gain>0.2 and gain<0.3,"0.2초 전환 중간 음량")
	sound.menu(2)
	for i in 6:
		sound._process(0.05)
	check(not sound.is_processing() and sound.lobby.get_stream_playback()==track,"연속 변경 후 같은 반주 유지")
	for i in sound.Catalog.CHANNELS:
		var expected := 1.0 if i==2 else 0.001
		check(is_equal_approx(db_to_linear(sound.lobby.stream.get_sync_stream_volume(i+1)),expected),"최종 악기 음량 %d"%i)
	sound.lead = 2
	check(not sound.is_processing(),"같은 악기는 재계산 생략")
	game.notification(NOTIFICATION_APPLICATION_PAUSED)
	game.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	game.notification(NOTIFICATION_APPLICATION_RESUMED)
	var drift: float = game.wall.drift
	game._process(0.1)
	check(not sound.lobby.playing and game.wall.drift==drift,"포커스가 없으면 음악과 배경 정지")
	game.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	check(sound.lobby.playing and sound.is_processing(),"포커스 복귀 후 첫 박 보정 재시작")
	game.begin(true)
	check(game.mode=="play" and not sound.is_processing() and sound.music.playing,"본방 도중 메뉴 전환 중지")
	game.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	game.notification(NOTIFICATION_APPLICATION_PAUSED)
	game.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	await process_frame
	await process_frame
	var resume_button: Button
	for button in game.ui.find_children("*","Button",true,false):
		if button.text=="계속하기":
			resume_button = button
			break
	check(resume_button!=null,"계속하기 단추")
	if resume_button:
		await tap(resume_button)
	check(game.mode=="pause" and not sound.music.playing,"복귀가 끝나기 전의 탭 무시")
	game.notification(NOTIFICATION_APPLICATION_RESUMED)
	check(game.mode=="pause" and not sound.music.playing,"복귀해도 본방 일시정지 유지")
	if is_instance_valid(resume_button):
		await tap(resume_button)
	check(game.mode=="play" and sound.music.playing,"직접 이어하기")
	sound.stop()
	await process_frame
	game.queue_free()
	await create_timer(0.3).timeout
	for file in [path,path+".motion"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	print("대기 검사 %d개 중 %d개 실패"%[checks,failed])
	quit(int(failed>0))
