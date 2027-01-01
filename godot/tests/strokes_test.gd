extends SceneTree

# 편집실의 긋기와 카메라실의 따라가기를 실제 터치 이벤트로 친다.
const Catalog = preload("res://game/show_catalog.gd")
const Records = preload("res://game/records.gd")
const Strokes = preload("res://game/strokes.gd")
const Track = Catalog.Track
var game
var failed := 0
var count := 0
var hand := Vector2(210, 500)
var side := 1.0

func check(ok: bool, what: String):
	count += 1
	if not ok:
		failed += 1
		printerr("실패: ", what)

func _initialize():
	run.call_deferred()

# 실제 입력과 같은 길(_input)로 보낸다. 화면 좌표로 바꿔 넣는다.
func send(phase: String, ms: int, at: Vector2, id := 0):
	var event: InputEvent
	if phase == "drag":
		event = InputEventScreenDrag.new()
	else:
		event = InputEventScreenTouch.new()
		event.pressed = phase == "start"
		event.canceled = phase == "cancel"
	event.index = id
	event.position = game.board.get_global_transform() * at
	game.start_us = Time.get_ticks_usec() - (ms - game.start_ms) * 1000
	game._input(event)
	hand = at

# 때에 맞춰 REACH를 넘도록 60ms 동안 민다.
func swipe(ms: int, by: Vector2, id := 0):
	var from := hand
	for i in range(1, 5):
		send("drag", ms - 45 + i * 15, from + by * i / 4.0, id)

func begin(track: int):
	game.records.data.set_value("tickets","count",5)   # 여러 판을 이어서 시작한다.
	game.session.relay = false
	game.start_studio(false, Catalog.desk_index(track))
	game.play.hearts = false
	check(game.picked() == track and game.play.result().hits == 0, "%d번 새 방송 시작" % track)

func answers() -> Array:
	return game.play.notes.filter(func(n): return not n.demo)

func perfect(track: int) -> Dictionary:
	begin(track)
	hand = Vector2(210, 500)
	var touching := false
	var way := 1.0
	for n in answers():
		if track == Track.CAMERA:
			if not touching:
				send("start", n.at - 400, hand)
				touching = true
			swipe(n.at, Vector2(90 * Strokes.toward(n), 0))
		elif n.kind == "down":
			if touching:
				send("end", n.at - 120, hand)
			send("start", n.at, hand)
			touching = true
		elif n.kind == "up":
			swipe(n.at, Vector2(80, -40))
			send("end", n.at + 40, hand)
			touching = false
		else:
			if not touching:
				send("start", n.at - 60, hand)
				touching = true
				way = 1.0
			swipe(n.at, Vector2(0, 90 * way))
			way = -way
	return game.play.result()

# 리믹스에서는 첫 박 직전부터 새 도구를 준비하고, 이전 방의 입력을 넘기지 않는다.
func remix(relay: bool):
	game.records.data.set_value("tickets","count",5)
	game.session.relay = relay
	game.start_studio(false, Catalog.desk_index(Track.STUDIO_REMIX))
	check(game.play.continuous != relay, "제작실 리믹스 교대 설정")
	var seen := {}
	for n in answers():
		var spot := Vector2(210,500)
		if not seen.has(n.ch):
			seen[n.ch] = true
			game.update_play(n.at-90)
			if not relay:
				check(game.hud.ring.room==n.ch,"첫 박 전에 바뀌는 조작 안내 %d"%n.ch)
		if n.ch==Track.CAMERA:
			if n.kind!="up":
				send("start",n.at-160,spot)
			swipe(n.at,Vector2(90*Strokes.toward(n),0))
		elif n.ch==Track.EDIT and n.kind!="down":
			if n.kind=="tap":
				send("start",n.at-90,spot)
			swipe(n.at,Vector2(0,90))
		elif n.kind!="up":
			send("start",n.at,spot)
		if n.kind!="down":
			send("end",n.at if n.kind=="up" and not Strokes.room(n.ch) else n.at+30,hand)
		check(n.hit>=0,"제작실 리믹스 %d번 방 %dms %s"%[n.ch,n.at,n.kind])
	var r: Dictionary = game.play.result()
	check(seen.size()==5 and r.rating==100 and r.tries==r.total,"다섯 방 터치 만점, 2인 교대 %s"%relay)
	game.session.relay = false

func run():
	game = preload("res://main.tscn").instantiate()
	var file := "user://strokes-%d.cfg" % OS.get_process_id()
	game.records = Records.new(file)
	game.motion_file = file + ".motion"
	root.add_child(game)
	game.set_process(false)
	for id in Catalog.ROWS:
		game.records.data.set_value(str(id), "rating", 80.0)
	await process_frame

	for track in [Track.EDIT, Track.CAMERA]:
		var name: String = game.studio_shows[Catalog.desk_index(track)].short
		var r := perfect(track)
		check(r.hits == r.total and r.tries == r.total, "%s: 터치만으로 전부 맞힘 %d/%d, 시도 %d" % [name, r.hits, r.total, r.tries])
		check(r.rating == 100.0, "%s: 시청률 %s" % [name, r.rating])

	remix(false)
	remix(true)

	# 화면을 두드리기만 해서는 아무 것도 맞지 않는다.
	for track in [Track.EDIT, Track.CAMERA]:
		begin(track)
		for n in answers():
			if n.kind == "tap":
				send("start", n.at, Vector2(210, 500))
				send("end", n.at + 40, Vector2(210, 500))
		check(answers().all(func(n): return n.kind != "tap" or n.hit < 0), "%d번: 두드리기로는 맞지 않음" % track)

	# 카메라는 반대쪽으로 밀면 맞지 않고, 까닭을 알려 준다.
	begin(Track.CAMERA)
	var first: Dictionary = answers()[0]
	send("start", first.at - 200, Vector2(210, 500))
	game.update_play(first.at - 170)
	check(game.stage.swing_depth()>0, "손만 올려도 카메라가 움직임")
	swipe(first.at, Vector2(-90 * Strokes.toward(first), 0))
	check(first.hit < 0 and game.play.feedback == "wrong", "반대쪽은 맞지 않음")
	swipe(first.at + 70, Vector2(90 * Strokes.toward(first), 0))
	game.update_play(first.at + 85)
	check(first.hit >= 0 and game.stage.swing_age()<0, "바로 되돌리면 맞고 헛손질도 멈춤")

	# 천천히 밀린 손과 준비하느라 되돌린 손은 세지 않는다.
	begin(Track.EDIT)
	first = answers()[0]
	var before: int = game.play.penalties.size()
	send("start", first.at, Vector2(210, 500))
	for i in 12:
		send("drag", first.at + 600 + i * 60, Vector2(210, 500 + i * 6))
	check(game.play.penalties.size() == before, "천천히 밀린 손은 무시")
	begin(Track.EDIT)
	first = answers()[0]
	send("start", first.at - 60, Vector2(210, 500))
	swipe(first.at, Vector2(0, 90))
	swipe(first.at + 300, Vector2(0, -90))
	check(first.hit >= 0 and game.play.penalties.is_empty(), "되돌린 손은 헛침이 아님")

	# 통편집: 잡은 손을 그냥 떼도 놓은 것으로 본다. 기기가 터치를 끊으면 놓는다.
	begin(Track.EDIT)
	var list := answers()
	var down := 0
	while list[down].kind != "down":
		down += 1
	send("start", list[down].at, Vector2(210, 500))
	check(game.play.active >= 0, "장면을 짚으면 잡힘")
	send("end", list[down + 1].at, Vector2(210, 500))
	check(list[down + 1].hit >= 0 and game.play.active < 0, "그 자리에서 떼도 놓임")
	begin(Track.EDIT)
	list = answers()
	send("start", list[down].at, Vector2(210, 500))
	send("cancel", list[down].at + 60, Vector2(210, 500))
	check(game.play.active < 0 and game.play_hud.strokes.finger == Strokes.NONE, "터치가 끊기면 놓음")

	# 카메라: 얼어붙은 동안 같은 쪽으로 더 밀려도 괜찮고, 손을 일찍 떼면 놓친다.
	begin(Track.CAMERA)
	list = answers()
	down = 0
	while list[down].kind != "down":
		down += 1
	send("start", list[down].at - 200, Vector2(210, 500))
	swipe(list[down].at, Vector2(90 * Strokes.toward(list[down]), 0))
	swipe(list[down].at + 90, Vector2(40 * Strokes.toward(list[down]), 0))
	check(game.play.active >= 0 and not list[down + 1].has("release_miss"), "멈추는 동안 같은 쪽으로 밀려도 유지")
	send("end", list[down].at + 200, hand)
	check(list[down + 1].has("release_miss") == (list[down + 1].at - list[down].at - 200 > list[down + 1].window_ms), "일찍 뗀 손")

	# 안내에 누르라는 말이 남지 않는다.
	for track in [Track.EDIT, Track.CAMERA]:
		begin(track)
		for ms in range(0, game.play.end, 50):
			var said: String = game.play_hud.judgment(ms, game.play.live_result(ms), true, false, 9999)
			for old in ["눌러", "톡!", "꾹", "떼"]:
				if old in said:
					check(false, "%d번 안내에 예전 말: %s" % [track, said])
					break
	print("긋기 %d개 확인, 실패 %d" % [count, failed])
	game.sound.stop()
	game.sound.tap.stop()
	game.queue_free()
	await create_timer(0.6).timeout
	for path in [file, file + ".motion", file + ".bak"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	quit(1 if failed else 0)
