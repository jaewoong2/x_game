extends SceneTree

# 백룸을 바로 고른다. 방송과 오락실 모두 시험용으로 따로 저장한다.
func _initialize() -> void:
	start_preview.call_deferred()

func start_preview() -> void:
	var game: BroadcastGame = preload("res://main.tscn").instantiate()
	var preview := "user://try-backrooms.cfg"
	game.records = preload("res://game/records.gd").new(preview)
	game.motion_file = preview+".motion"
	game.arcade.shelf = preload("res://game/arcade/shelf.gd").new(preview+".arcade")
	root.add_child(game)
	game.home(0)
	game.arcade.open(game.arcade.MAZE)
