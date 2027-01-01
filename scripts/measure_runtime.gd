extends SceneTree

# 측정 대상 스크립트와 텍스처를 미리 불러오지 않는다.
var metrics := {}
var game
var launched := 0

func _initialize() -> void:
	run.call_deferred()

func elapsed(start: int) -> float:
	return (Time.get_ticks_usec()-start)/1000.0

func snapshot(label: String) -> void:
	metrics[label+"_texture_mib"] = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)/1048576.0
	metrics[label+"_static_mib"] = OS.get_static_memory_usage()/1048576.0

func frames(label: String, count: int) -> void:
	var samples := PackedFloat64Array()
	var late := 0
	var last := Time.get_ticks_usec()
	for i in count:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		var ms := (now-last)/1000.0
		last = now
		samples.append(ms)
		late += int(ms>25)
	samples.sort()
	metrics[label+"_frame_p50_ms"] = samples[count/2]
	metrics[label+"_frame_p95_ms"] = samples[ceili(count*0.95)-1]
	metrics[label+"_frame_max_ms"] = samples[-1]
	metrics[label+"_over25"] = late

func run() -> void:
	if DisplayServer.get_name()=="headless":
		printerr("프레임과 텍스처를 재려면 화면 렌더러가 필요합니다.")
		quit(2)
		return
	var args := OS.get_cmdline_user_args()
	var count := maxi(1,int(args[0])) if args else 120
	var project_name := str(ProjectSettings.get_setting("application/config/name"))
	if not project_name.begins_with("HanipBench-") or OS.get_user_data_dir().get_file()!=project_name:
		printerr("저장 기록을 보호하려면 별도 HanipBench- 프로젝트에서 실행하세요.")
		quit(2)
		return
	launched = Time.get_ticks_usec()
	var scene = load("res://main.tscn" if "direct" in args else ProjectSettings.get_setting("application/run/main_scene"))
	metrics.scene_ms = elapsed(launched)
	var start := Time.get_ticks_usec()
	var entry = scene.instantiate()
	metrics.instance_ms = elapsed(start)
	var boot: bool = "game" in entry
	if not boot:
		game = entry
	start = Time.get_ticks_usec()
	root.add_child(entry)
	metrics.ready_ms = elapsed(start)
	await RenderingServer.frame_post_draw
	metrics.title_ms = elapsed(launched)
	metrics.engine_title_ms = Time.get_ticks_usec()/1000.0
	snapshot("title")
	if "early" not in args:
		await frames("title",mini(count,30))
	metrics.loading_at_tap = boot and not entry.game
	await process_frame
	start = Time.get_ticks_usec()
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = root.get_visible_rect().size*0.5
		event.pressed = down
		root.push_input(event,true)
	metrics.input_ms = elapsed(start)
	for i in 300:
		await RenderingServer.frame_post_draw
		if boot:
			game = entry.game
		if game and game.mode=="home":
			break
	metrics.home_from_start_ms = elapsed(launched)
	metrics.open_ms = elapsed(start)
	if not game or game.mode!="home":
		printerr("타이틀 터치 후 방송 선택으로 이동하지 못했습니다.")
		quit(1)
		return
	await frames("home",mini(count,30))
	snapshot("home")
	await process_frame
	start = Time.get_ticks_usec()
	game.begin(true)
	metrics.launch_ms = elapsed(start)
	await RenderingServer.frame_post_draw
	metrics.play_ms = elapsed(start)
	if game.mode!="play" or not game.sound.music.playing:
		printerr("푸딩 재생 실패")
		quit(1)
		return
	await frames("play",count)
	snapshot("play")
	if not game.menu_view.downloads:
		var times := []
		for id in range(1,10):
			await process_frame
			start = Time.get_ticks_usec()
			game.home(id)
			await RenderingServer.frame_post_draw
			times.append(elapsed(start))
			await RenderingServer.frame_post_draw
		metrics.switch_ms = times
		snapshot("studio")
		game.home(0)
		for i in 5:
			await RenderingServer.frame_post_draw
		snapshot("back")
	if "dial" in args:
		if game.menu_view.downloads or not await dial_trials():
			printerr("다이얼 검사는 10편 내장 프로젝트에서 채널 이동이 가능해야 합니다.")
			quit(1)
			return
		hud_trials()
	print("RUNTIME ",JSON.stringify(metrics))
	game.sound.stop()
	entry.queue_free()
	await create_timer(0.2).timeout
	quit()

func dial_button(down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = game.dial.get_global_rect().get_center()
	event.pressed = down
	root.push_input(event,true)

# 손잡이 가운데를 약 100ms씩 누른다. 누르는 동안으로 지연을 옮겼는지도 함께 본다.
func dial_trials() -> bool:
	var releases := PackedFloat64Array()
	var holds := PackedFloat64Array()
	var handlers := PackedFloat64Array()
	for first in [0,6]:
		game.home(first)
		for frame in 10:
			await RenderingServer.frame_post_draw
		for id in range(first+1,5 if first==0 else 10):
			await process_frame
			var last := Time.get_ticks_usec()
			dial_button(true)
			var longest := 0.0
			for frame in 6:
				await RenderingServer.frame_post_draw
				longest = maxf(longest,elapsed(last))
				last = Time.get_ticks_usec()
			holds.append(longest)
			if game.picked()!=id-1:
				return false
			await process_frame
			last = Time.get_ticks_usec()
			dial_button(false)
			handlers.append(elapsed(last))
			await RenderingServer.frame_post_draw
			releases.append(elapsed(last))
			if game.picked()!=id:
				return false
			for frame in 6:
				await RenderingServer.frame_post_draw
	metrics.dial_release_ms = Array(releases)
	metrics.dial_held_max_ms = Array(holds)
	releases.sort()
	handlers.sort()
	holds.sort()
	metrics.dial_release_p50_ms = releases[3]
	metrics.dial_handler_p50_ms = handlers[3]
	metrics.dial_held_p50_max_ms = holds[3]
	game.home(0)
	for frame in 10:
		await RenderingServer.frame_post_draw
	snapshot("dial_back")
	return true

# 렌더링과 수직 동기 대기를 빼고 실제 플레이 HUD의 갱신만 같은 시각열로 재생한다.
func hud_trials() -> void:
	game.set_process(false)
	game.begin(false)
	var samples := PackedFloat64Array()
	var layout := PackedFloat64Array()
	for trial in 7:
		var start := Time.get_ticks_usec()
		for frame in 600:
			var ms := 2000+frame*1000/60
			game.play_hud.update_cues(ms,game.play.live_result(ms))
		samples.append(elapsed(start)*1000/600)
		start = Time.get_ticks_usec()
		for frame in 600:
			game.play_hud.fit_judge()
		layout.append(elapsed(start)*1000/600)
	samples.sort()
	layout.sort()
	metrics.cues_us = samples[3]
	metrics.fit_judge_us = layout[3]
