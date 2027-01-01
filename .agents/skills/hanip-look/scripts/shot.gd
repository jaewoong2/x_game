extends SceneTree

# 게임 화면을 상태별로 열어 PNG로 저장한다. 사용자의 기록과 설정 파일은 쓰지 않는다.
# ./scripts/run-godot.command --audio-driver Dummy --script "$PWD/.agents/skills/hanip-look/scripts/shot.gd" -- 출력폴더 390x744,360x640 title home:2 play:2:9000
const Difficulty = preload("res://game/difficulty.gd")
const Records = preload("res://game/records.gd")
const Catalog = preload("res://game/show_catalog.gd")
const ALL := ["title","home:0","home:5","settings","album","play:0:6500","play:1:6500","play:2:6500","play:3:6500","play:4:6500","practice:0:0","pause:0:6500","result:0"]
# 상태를 연 뒤 게임이 있어야 할 mode. 창이 뒤로 밀리면 게임이 스스로 일시정지하므로 다시 연다.
const MODES := {"coin":"offer","coin_shop":"offer","coin_bought":"offer","coin_encore":"offer","lives":"play","duo_lives":"play","down":"play","pro":"play","wave":"play","pro_result":"result","fail":"result","duo_fail":"result","play":"play","practice":"countdown","result":"result"}
var game
var temp := "user://look-%d.cfg"%OS.get_process_id()   # 여러 개를 동시에 돌려도 겹치지 않게
var failed := 0

func _initialize():
	run.call_deferred()
	create_timer(60).timeout.connect(func():
		printerr("60초 안에 끝나지 않아 멈춘다. 상태나 크기를 나눠서 찍는다.")
		quit(3))

func wait(seconds: float):
	await create_timer(seconds).timeout

# 본방 시계를 원하는 시각으로 옮긴다.
func jump(ms: int):
	game.start_us = Time.get_ticks_usec()-(ms-game.start_ms)*1000

func play_at(channel: int, ms: int):
	game.home(channel)
	game.begin(true)
	await wait(0.3)   # 셔터가 열릴 때까지
	jump(ms)
	await process_frame

func open(state: String) -> bool:
	var part := state.split(":")
	var channel := int(part[1]) if part.size()>1 else 0
	var ms := int(part[2]) if part.size()>2 else 6500
	game.session.tier = Difficulty.Tier.NORMAL
	game.session.relay = part[0] in ["duo_fail","duo_lives"]
	game.guide = false
	game.editions.picks.clear()
	game.coins.opened = false   # 앞 상태에서 연 충전 창을 남기지 않는다.
	if part[0] in ["pro","pro_result","pro_options"]:
		game.records.data.set_value("0","rating",90)
		game.session.tier = Difficulty.Tier.PRO
		game.guide = true
	match part[0]:
		"options","pro_options":
			game.home(channel)
			game.options()
		"cherry":
			game.home(0)
			game.cherry_view.open()
		"level","hard","hard_result":   # 난이도 창, 하드와 한 단계 빠르기를 고른 홈, 그 결과. 채널을 적는다.
			game.home(channel)
			game.editions.open()
			if part[0]!="level":
				game.editions.choose_hard(1)
				game.editions.choose_speed(2)
			if part[0]=="hard":
				game.editions.close()
			if part[0]=="hard_result":
				game.editions.go()
				await wait(0.3)
				for n in game.play.notes:
					if not n.demo:
						game.play.tap(n.at,1,n.kind=="up")
				jump(game.play.end+1)
		"extras":
			game.home(channel)
			game.editions.extras()
		"pro":
			game.home(channel)
			game.begin(false)
			await wait(0.3)
			jump(ms)
		"lives","duo_lives","down","down_result":   # 직접 하는 방송. 네 박 중 하나를 놓친 모습, 목숨이 다 된 모습과 그 결과. 6~11은 제작실, 12~14는 번외편 셋이다.
			game.records.data.set_value("5","rating",75)
			if channel>=12:
				game.home(0)
				game.editions.select(channel-12)
				game.editions.go()
			elif channel>=6:
				for id in range(7,13):
					game.records.data.set_value(str(id),"rating",75)
				game.start_studio(false,Catalog.desk_index(channel))
			else:
				game.home(channel)
				game.begin(false)
			await wait(0.3)
			var k := 0
			for n in game.play.notes:
				if not n.demo and n.at<ms:
					k += 1
					if part[0] in ["lives","duo_lives"] and k%4:
						game.play.tap(n.at,1,n.kind=="up")
			jump(ms)
			await process_frame
			if part[0]=="down_result":
				await wait(3.0)
		"coin","coin_shop","coin_bought":   # 이어하기 카드, 코인이 없어 연 충전 창, 1개를 산 직후. 채널과 탈락할 무렵의 시각을 적는다.
			game.records.data.set_value("coins","count",3 if part[0]=="coin" else 0)
			game.home(channel)
			game.begin(false)
			await wait(0.3)
			for n in game.play.notes:
				if not n.demo and n.at<ms:
					game.play.tap(n.at,1,n.kind=="up")
			jump(ms+6000)
			await wait(1.8)
			if part[0]!="coin":
				game.coins.use()
			if part[0]=="coin_bought":
				game.coins.buy(1,game.sponsor.link.coin_price(1))
				await wait(1.0)
		"coin_encore":   # 광고와 코인을 함께 고르는 앙코르
			game.records.data.set_value("5","rating",75)
			game.records.data.set_value("coins","count",3)
			game.home(5)
			game.start_encore()
			await wait(0.3)
			for n in game.play.notes:
				if not n.demo and n.at<ms:
					game.play.tap(n.at,1,n.kind=="up")
			jump(ms+6000)
			await wait(0.3)
		"coin_arcade":   # 오락실 번호를 적는다.
			game.records.data.set_value("coins","count",3)
			game.arcade.open(channel)
			game.arcade.begin(false)
			await wait(0.5)
			game.arcade.judge.lives = 0
			game.arcade.fall(ms)
			await wait(1.5)
		"wave":
			game.records.data.set_value("5","rating",75)
			game.home(5)
			game.guide = true
			game.start_encore()
			await wait(0.3)
			for wave in range(1,channel):
				for n in game.play.notes:
					if not n.demo and n.at>=game.play.start:
						game.play.tap(n.at,1,n.kind=="up")
				game.next_encore_wave(game.play.ending_ms)
		"title": game.title()
		"home": game.home(channel)
		"settings":   # settings:cues처럼 적으면 그 줄의 목록을 펼친다.
			game.home(0)
			game.settings()
			if part.size()>1:
				await wait(0.3)
				game.hud[part[1]].pressed.emit()
		"album":
			game.home(0)
			game.album(channel)
		"play": await play_at(channel,ms)
		"pause":
			await play_at(channel,ms)
			game.pause()
		"practice":
			game.home(channel)
			game.practice(ms)
		"endings":   # 엔딩을 모두 모은 앨범
			for id in Catalog.ROWS:
				game.records.data.set_value(str(id),"rating",95)
			game.home(0)
			game.album(-1)
		"result","pro_result","fail","duo_fail":
			if channel>=6:
				for id in range(7,13):
					game.records.data.set_value(str(id),"rating",75)
			game.home(channel)
			game.begin(false)
			await wait(0.3)
			for n in game.play.notes:
				if part[0] not in ["fail","duo_fail"] and not n.demo:
					game.play.tap(n.at,1,n.kind=="up")
			jump(game.play.end+1)
		_:
			return false
	return true

func run():
	var args := OS.get_cmdline_user_args()
	if args.size()<2 or not args[0].is_absolute_path():
		printerr("사용법: -- 출력폴더(절대 경로) 너비x높이[,너비x높이] [상태 ...]")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(args[0])
	var states: Array = Array(args.slice(2)) if args.size()>2 else ALL
	game = preload("res://main.tscn").instantiate()
	game.records = Records.new(temp)
	game.motion_file = temp+".motion"
	root.add_child(game)
	for size in args[1].split(","):
		var wh := size.split("x")
		root.size = Vector2i(int(wh[0]),int(wh[1]))
		await wait(0.2)
		# 앞 크기에서 찍은 결과가 앨범에 남지 않게 매번 같은 기록으로 시작한다.
		game.records.data.clear()
		for i in game.shows.size():
			game.records.data.set_value(str(i),"rating",75)
		for state in states:
			if not await open(state):
				printerr("모르는 상태: ",state)
				failed += 1
				continue
			if not state.begins_with("play"):
				await wait(2.0 if state.split(":")[0] in ["result","pro_result","fail","duo_fail"] else 0.45)   # 등장 효과가 끝난 뒤
			var want: String = MODES.get(state.split(":")[0],game.mode)
			await process_frame   # 여기부터 그릴 때까지 기다리는 곳이 없어야 그사이 멈추지 않는다.
			for again in 3:
				if game.mode==want:
					break
				await open(state)
				if want!="play":
					await wait(0.45)
				await process_frame
			if game.mode!=want:
				printerr("일시정지돼서 찍지 못함: ",state)
				failed += 1
				continue
			RenderingServer.force_draw(false)   # 창이 가려지면 맥이 그리기를 멈추므로 직접 그린다.
			var file: String = args[0].path_join("%s-%s.png"%[size,state.replace(":","-")])
			if root.get_texture().get_image().save_png(file)!=OK:
				printerr("저장 실패: ",file)
				failed += 1
			else:
				print(file)
	game.queue_free()
	await wait(0.3)
	for file in [temp,temp+".motion"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	quit(1 if failed else 0)
