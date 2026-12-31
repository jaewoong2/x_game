extends SceneTree

# ./scripts/run-godot.command --script "$PWD/scripts/preview-mochi.gd"
# 본방 저장 파일과 분리된 테스트 창에서 세 번째 방송을 바로 연다.
func _initialize():
	start_preview.call_deferred()

func start_preview():
	var game = preload("res://main.tscn").instantiate()
	var preview := "user://try-all.cfg"
	game.records = preload("res://game/records.gd").new(preview)
	game.motion_file = preview+".motion"
	for i in game.shows.size():
		if game.records.best(i)<60:
			game.records.data.set_value(str(i),"rating",60)
	root.add_child(game)
	game.home(2)
