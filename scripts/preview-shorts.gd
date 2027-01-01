extends SceneTree

# 실제 기록과 분리해서 1화부터 시작한다. 별과 금도장은 이 창에서만 이어진다.
func _initialize() -> void:
	open_preview.call_deferred()

func open_preview() -> void:
	var game = preload("res://main.tscn").instantiate()
	var path := "user://try-shorts.cfg"
	game.records = preload("res://game/records.gd").new(path)
	game.motion_file = path+".motion"
	game.sponsor.path = path+".sponsor"
	root.add_child(game)
	game.home(0)
	game.shorts.open(true)
