extends SceneTree

# 방송 기록과 시청권, 영화관 성적은 시험 창에서만 쓴다.
func _initialize() -> void:
	start_preview.call_deferred()

func start_preview() -> void:
	var game: BroadcastGame = preload("res://main.tscn").instantiate()
	var path := "user://try-cinema.cfg"
	game.records = preload("res://game/records.gd").new(path)
	game.motion_file = path+".motion"
	game.sponsor.path = path+".sponsor"
	game.arcade.shelf = preload("res://game/arcade/shelf.gd").new(path+".arcade")
	root.add_child(game)
	game.home(0)
	game.cinema.open()
	auto_accept_quit = false
	root.close_requested.connect(close_preview.bind(game),CONNECT_ONE_SHOT)
	if "reel" in OS.get_cmdline_user_args():
		await reel(game)
		root.close_requested.emit()
	elif DisplayServer.get_name()=="headless":
		await create_timer(.4).timeout
		root.close_requested.emit()

func close_preview(game: BroadcastGame) -> void:
	game.set_process(false)
	game.sound.stop()
	await create_timer(.25).timeout
	game.queue_free()
	await create_timer(.25).timeout
	quit()

# --write-movie /tmp/cinema.avi --fixed-fps 60 -- reel
# 녹화 모드에서만 실제로 믹스된 오디오 프레임을 재생 시계의 입력으로 쓴다.
func reel(game: BroadcastGame) -> void:
	game.set_process(false)
	var capture := AudioEffectCapture.new()
	AudioServer.add_bus_effect(0,capture)
	var c := game.cinema
	for i in 4:
		c.open(i)
		for frame in (150 if i==0 else 52):
			if not game.sound.music.playing:
				c.lobby()
			c.tick()
			game.sync_edges()
			await process_frame
		c.begin(true)
		var origin := capture.get_pushed_frames()
		capture.clear_buffer()
		var start := 0
		if i>=2:
			start = roundi((35 if i==2 else 59)*c.judge.beat)
			c.judge.advance(start-1)
			c.paused_at = start
			c.resume()
		game.lead = 0
		while true:
			var ms := roundi(1000.0*(capture.get_pushed_frames()-origin)/AudioServer.get_mix_rate())
			capture.clear_buffer()
			if ms>=roundi(c.judge.beat*[72,13,11,13][i]) or c.step==c.Step.RESULT:
				break
			# 녹화 중 창을 전환해도 이미 기록한 프레임을 다시 쓰지 않는다.
			if c.step==c.Step.PAUSE:
				c.paused_at = start+ms
				c.resume()
				game.lead = 0
			game.start_ms = start+ms
			game.start_us = Time.get_ticks_usec()+100000
			c.tick()
			game.sync_edges()
			await process_frame
		game.sound.stop()
	AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
