extends SceneTree

# 오늘의 방송 1화에서 푸딩 피날레를 바로 시작한다. 본방과 기존 시험 창의 기록은 그대로 둔다.
func _initialize() -> void:
	open_preview.call_deferred()

func open_preview() -> void:
	var game: BroadcastGame = preload("res://main.tscn").instantiate()
	var path := "user://try-finale.cfg"
	game.records = preload("res://game/records.gd").new(path)
	game.motion_file = path+".motion"
	game.sponsor.path = path+".sponsor"
	root.add_child(game)
	game.home(0)
	game.shorts.open(true)
	game.shorts.start()
