extends SceneTree

# 인형뽑기를 바로 고른다. 방송과 오락실 모두 시험용으로 따로 저장한다.
func _initialize() -> void:
	start_preview.call_deferred()

func start_preview() -> void:
	var game: BroadcastGame = preload("res://main.tscn").instantiate()
	var preview := "user://try-claw.cfg"
	game.records = preload("res://game/records.gd").new(preview)
	game.motion_file = preview+".motion"
	game.sponsor.path = preview+".sponsor"
	game.arcade.shelf = preload("res://game/arcade/shelf.gd").new(preview+".arcade")
	root.add_child(game)
	game.home(0)
	game.arcade.open(game.arcade.CLAW)
	auto_accept_quit = false
	root.close_requested.connect(close_preview.bind(game),CONNECT_ONE_SHOT)
	if DisplayServer.get_name()=="headless":
		await create_timer(.4).timeout
		root.close_requested.emit()

func close_preview(game: BroadcastGame) -> void:
	game.set_process(false)
	game.sound.stop()
	await create_timer(.25).timeout
	game.queue_free()
	await create_timer(.25).timeout
	quit()
