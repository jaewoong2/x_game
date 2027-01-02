extends SceneTree
# ./scripts/run-godot.command --language ko --audio-driver Dummy --script "$PWD/scripts/cinema_shots.gd" -- /tmp/cinema
const Records = preload("res://game/records.gd")
const Shelf = preload("res://game/arcade/shelf.gd")
var game: BroadcastGame
var view := SubViewport.new()
var out: String
var failed := false

func _initialize() -> void:
	run.call_deferred()
	create_timer(60).timeout.connect(func(): quit(2))

func shot(label: String) -> void:
	game.sync_edges()
	await process_frame
	RenderingServer.force_draw(false)
	var path := out.path_join("%dx%d-%s.png"%[view.size.x,view.size.y,label])
	if view.get_texture().get_image().save_png(path)!=OK:
		failed = true

func run() -> void:
	out = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	var path := "user://cinema-shots-%d"%OS.get_process_id()
	game = preload("res://main.tscn").instantiate()
	game.records = Records.new(path)
	game.arcade.shelf = Shelf.new(path+".arcade")
	game.motion_file = path+".motion"
	game.sponsor.path = path+".ads"
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	view.add_child(game)
	game.set_process(false)
	game.home(0)
	var c := game.cinema
	for size in [Vector2i(360,640),Vector2i(390,744),Vector2i(412,915),Vector2i(768,1024)]:
		view.size = size
		await create_timer(.2).timeout
		game.records.data.clear()
		game.arcade.shelf.data.clear()
		game.stage.reduced = size.x==412
		c.open(0)
		await create_timer(.3).timeout
		await shot("home")
		game.menu_view.lineup(3)
		await create_timer(.3).timeout
		await shot("list")
		game.go_back()
		for i in 4:
			c.open(i)
			c.begin(true)
			var j := c.judge
			for name in ["guide","before","hit","after","royal","combo"]:
				var ms := int(j.notes[0].at)+int({"guide":-1500,"before":-210,"hit":0,"after":184,"royal":int(j.notes[14].end)-j.notes[0].at+65,"combo":int(j.notes[17].at)-j.notes[0].at+70}[name])
				j.advance(ms)
				c.react(ms)
				await shot(c.FILMS[i]+"-"+name)
			if i==0:
				for idx in [24,29,34,39]:
					var at := int(j.notes[idx].end)+60
					j.advance(at)
					c.react(at)
					await shot("line-%d"%idx)
			c.pause()
			await shot(c.FILMS[i]+"-pause")
		c.open(0)
		c.begin(false)
		var time := int(c.judge.notes[0].at)+200
		c.judge.advance(time)
		c.react(time)
		await shot("miss")
		c.judge.watch = true
		c.judge.advance(c.judge.end)
		c.judge.watch = false
		c.finish()
		await shot("result")
		c.open()
		await shot("earned")
	game.sound.stop()
	await create_timer(.25).timeout
	view.queue_free()
	await create_timer(.3).timeout
	for ext in ["",".motion",".arcade",".ads"]:
		if FileAccess.file_exists(path+ext):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path+ext))
	quit(int(failed))
