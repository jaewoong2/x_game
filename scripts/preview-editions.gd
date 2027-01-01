extends SceneTree

# 테스트 기록은 본방과 분리한다. 메인 화면에서 채널을 바꾸면 다른 편의 하드도 고를 수 있다.
func _initialize() -> void:
	start_preview.call_deferred()

func start_preview() -> void:
	var game: BroadcastGame = preload("res://main.tscn").instantiate()
	var preview := "user://try-editions.cfg"
	game.records = preload("res://game/records.gd").new(preview)
	game.motion_file = preview+".motion"
	for i in game.editions.library.hard.size():
		var id := game.Catalog.record(i)
		game.records.data.set_value(str(id),"rating",maxf(75,game.records.best(id)))
		unlock(game,str(i))
	for show in game.editions.library.specials:
		unlock(game,show.id)
	root.add_child(game)
	game.home(0)
	game.editions.open()
	game.editions.choose_hard(1)

func unlock(game: BroadcastGame, id: String) -> void:
	for speed in [100,108,116]:
		var key := "live%d"%speed
		game.records.data.set_value("edition_"+id,key,maxf(75,game.records.edition_best(id,key)))
