extends SceneTree

# python3 scripts/studio_delivery.py test 또는 preview에서 실행한다.
const Pack = preload("res://game/studio_pack.gd")
const Content = preload("res://game/show_content.gd")
const Records = preload("res://game/records.gd")
const Track = Content.Track
var failures := 0
var checks := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("실패  ",label)

func finish() -> void:
	print("배포 검사 %d개 중 %d개 실패" % [checks,failures])
	quit(int(failures>0))

func new_game(cache: String) -> BroadcastGame:
	var game = preload("res://main.tscn").instantiate()
	DirAccess.make_dir_recursive_absolute(cache)
	# 해금 기록이 저장되어도 설치 캐시와 취소 검사는 독립적이다.
	game.records = Records.new(cache+".preview.cfg")
	game.records.data.set_value("tickets","count",5)
	game.motion_file = cache.path_join("preview.motion")
	game.sponsor.path = cache.path_join("preview.sponsor")
	game.arcade.shelf = preload("res://game/arcade/shelf.gd").new(cache.path_join("preview.arcade"))
	game.menu_view.studio_cache = cache
	game.records.data.set_value(str(Content.Catalog.prerequisite(Content.Catalog.FIRST_DESK)),"rating",80)
	return game

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() not in [4,5]:
		printerr("python3 scripts/studio_delivery.py test 또는 preview로 실행하세요.")
		quit(1)
		return
	var mode := args[0]
	if mode in ["rooms","remix","cancel","retry","preview","screens","lite","series","extras","arcade","arcade-pack"]:
		await room_tests(mode,args[2].simplify_path(),args[1]=="offline")
		return
	var pack := Pack.new()
	root.add_child(pack)
	var previous := args[4] if args.size()==5 else ""
	var files := await pack.install("" if args[1]=="offline" else args[1],args[2].simplify_path(),args[3],previous)
	print("요청 %d회  %s" % [pack.requests,pack.reason])
	check(pack.peak_requests<=Pack.MAX_REQUESTS and pack.active.is_empty(),"동시 요청 제한과 종료")
	if pack.requests==6:
		check(pack.peak_requests==Pack.MAX_REQUESTS,"목록 검증 후 병렬로 받기")
	if mode=="reject":
		check(files.is_empty() and pack.active_pin.is_empty() and not pack.reason.is_empty(),"잘못된 배포본을 연결하지 않음")
		finish()
		return
	check(not files.is_empty(),"음향실 설치")
	if files.is_empty():
		finish()
		return
	check(pack.active_pin==(previous if mode=="fallback" else args[3]),"선택된 설치 버전")
	if args[1]=="offline":
		check(pack.requests==0,"오프라인 요청 없음")
	if mode=="stripped":
		for path in [Content.song(Track.BLEEP),Content.song(Track.BLEEP,true),Content.pose("console"),Content.pose("buzzer")]:
			check(not ResourceLoader.exists(path),"원본이 빠진 시험 사본 "+path)
	var game := new_game(args[2])
	check(pack.attach(game,files),"입장 전 파일 연결")
	root.add_child(game)
	if mode=="stripped":
		game.stage.cast.content.prefetch(Track.BLEEP)
		for frame in 120:
			game.stage.cast.content.poll()
			if game.stage.cast.content.pending.is_empty():
				break
			await process_frame
		check(game.stage.cast.content.textures.has(Content.pose("console")),"원본 없이 무대 미리 읽기")
	game.home(Track.BLEEP)
	game.set_process(false)
	await process_frame
	var studio = game.stage.studio_cast
	check(studio.console.resource_path==files["console.ctex"] and studio.buzzer.resource_path==files["buzzer.ctex"],"캐시에서 무대 읽기")
	if mode=="compare" and DisplayServer.get_name()!="headless":
		for name in ["console","buzzer"]:
			var original: Texture2D = load(Content.pose(name))
			var installed: Texture2D = studio.get(name)
			var data := installed.get_image().get_data()
			check(not data.is_empty() and data==original.get_image().get_data(),"렌더러에서 내장 그림과 동일 "+name)
	var before := pack.requests
	game.begin(true)
	await process_frame
	check(game.mode=="play" and game.play.is_studio and game.sound.music.playing,"음향실 자동 보기")
	check(not pack.attach(game,files),"플레이 중 파일 교체 차단")
	var stream: AudioStreamOggVorbis = game.sound.music.stream
	check(stream.resource_path.is_empty() and absf(stream.get_length()*1000-game.play.end)<2,"외부 음원의 길이와 채보")
	if mode=="compare":
		var reference = load(Content.song(Track.BLEEP,true))
		for ms in [0,2210,22000,41000]:
			var built_in = reference.instantiate_playback()
			var cached := stream.instantiate_playback()
			built_in.start(ms/1000.0)
			cached.start(ms/1000.0)
			var samples := cached.mix_audio(1.0,4096)
			check(samples.size()==4096 and samples==built_in.mix_audio(1.0,4096),"%dms 내장 음원과 동일" % ms)
	game.pause()
	await process_frame
	game.resume()
	check(game.sound.music.stream==stream and game.sound.music.playing,"일시정지 후 같은 음원으로 복귀")
	game.home(Track.BLEEP)
	game.practice(3)
	await process_frame
	check(game.play.practice==3 and game.mode=="countdown","음향실 구간 연습")
	game.resume()
	check(game.sound.music.playing,"중간 구간 재생")
	game.home(Track.CAPTION)
	check(studio.buzzer.resource_path==files["buzzer.ctex"] and studio.captions.sheet!=null,"자막실은 받은 손 그림과 내장 키보드 사용")
	game.home(Track.PUDDING)
	check(studio.console==null and studio.buzzer==null,"밴드를 바꾸면 내려받은 그림도 해제")
	game.home(Track.BLEEP)
	game.begin(false)
	await process_frame
	check(game.mode=="play" and not game.play.watch and game.sound.music.playing,"재입장과 직접 플레이")
	check(before==pack.requests,"시작 이후 네트워크 요청 없음")
	game.sound.stop()
	game.queue_free()
	for frame in 40:
		await process_frame
	finish()

func press_download(game: BroadcastGame) -> void:
	check(game.hud.has("download"),"받기 단추 표시")
	if not game.hud.has("download"):
		return
	var center: Vector2 = game.hud.download.get_global_rect().get_center()
	for down in [true,false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = center
		click.pressed = down
		root.push_input(click,true)
	var delivery = game.menu_view.downloads
	while delivery.pack and delivery.pack.busy:
		await process_frame
	await process_frame

func room_tests(mode: String, cache: String, offline: bool) -> void:
	var game := new_game(cache)
	root.add_child(game)
	var delivery = game.menu_view.downloads
	if mode=="preview":
		game.home(Track.BLEEP)
		return
	check(delivery!=null and delivery.requests==0,"타이틀 요청 없음")
	game.home(Track.PUDDING)
	game.arcade.open(game.arcade.KEYS)
	check(game.arcade.view()!=null and delivery.requests==0,"키캡 콘서트는 내장 파일 사용")
	for track in Content.Catalog.DESK_TRACKS:
		for path in Content.studio_files(track).values():
			check(not ResourceLoader.exists(path),"분리한 원본이 없음 "+path)
		game.home(track)
	check(delivery.requests==0,"다이얼을 돌려도 받지 않음")
	if mode in ["lite","series","extras"]:
		await lite_tests(game,mode,offline)
	elif mode=="arcade":
		await arcade_recovery(game,cache)
	elif mode=="arcade-pack":
		if offline:
			delivery.origin = ""
		await arcade_tests(game,offline)
		check(delivery.requests==(0 if offline else 10),"오락실 전체 요청 수")
	elif mode=="screens":
		await screens(game,cache)
	elif mode=="cancel":
		cache_test(cache.path_join("history"))
		game.home(Track.BLEEP)
		game.hud.download.pressed.emit()
		check(delivery.pack.busy,"받기 시작")
		game.home(Track.PUDDING)
		await process_frame
		check(game.picked()==Track.PUDDING and not delivery.pack,"채널 변경으로 중단")
		game.home(Track.CAPTION)
		game.hud.download.pressed.emit()
		game.hud.download.pressed.emit()
		await process_frame
		check(not delivery.pack.busy and not delivery.failed and game.hud.has("download"),"직접 취소 후 다시 받기 가능")
		check(DirAccess.get_files_at(cache)==PackedStringArray(["revisions.json"]),"취소 뒤 임시 파일 없음")
	elif mode=="retry":
		game.home(Track.BLEEP)
		var room: Dictionary = delivery.rooms["studio-bleep"]
		var pin: String = room.pin
		room.pin = "2".repeat(64)
		await press_download(game)
		check(delivery.failed and game.hud.download.text.contains("다시"),"실패 안내")
		room.pin = pin
		await press_download(game)
		check(not delivery.pack and game.stage.visible,"재시도 성공")
	else:
		if mode=="rooms":
			game.start_studio(false,0)
			check(game.mode==("play" if offline else "home"),"목록으로 바로 들어올 때 설치 여부 확인")
			if not offline:
				game.practice(3)
				check(game.mode=="home" and game.hud.has("download"),"설치 전 연습 진입 방지")
		var tracks := [Track.STUDIO_REMIX] if mode=="remix" else Content.Catalog.DESK_TRACKS
		for track in tracks:
			await play_room(game,track,offline)
	print("요청 %d회" % delivery.requests)
	game.sound.stop()
	game.queue_free()
	for frame in 40:
		await process_frame
	finish()

func play_room(game: BroadcastGame, track: int, offline: bool) -> void:
	var delivery = game.menu_view.downloads
	game.records.data.set_value("tickets","count",5)   # 방이 시청권보다 많다.
	game.home(track)
	var locked := not game.records.unlocked(Content.Catalog.record(track))
	var before: int = delivery.requests
	if not offline:
		if locked:
			check(game.hud.download.text.contains("미리 보기"),"미리 보기와 해금 구분")
		var missing := 0
		var bytes := 0
		var room: Dictionary = delivery.rooms[delivery.pack.room_id()]
		for name in room.files:
			var entry: Dictionary = room.files[name]
			if not FileAccess.file_exists(delivery.cache.path_join(entry.sha256+"."+name.get_extension())):
				bytes += int(entry.bytes)
				missing += 1
		check(delivery.remaining==bytes,"남은 파일만 용량에 포함")
		await press_download(game)
		check(delivery.requests-before==missing+1,"목록과 없는 파일만 요청")
		print(game.show_data().short,"  ",bytes," bytes  요청 ",delivery.requests-before,"회")
	check(not delivery.pack and not game.hud.has("download") and game.stage.visible,"설치한 방송 미리 보기")
	if delivery.pack:
		printerr(delivery.pack.reason)
		return
	if locked:
		game.begin(false)
		check(game.mode=="home","설치로 잠금이 풀리지 않음")
	for path in Content.studio_files(track).values():
		if path.ends_with(".png"):
			var texture: Texture2D = game.stage.cast.content.textures[path]
			check(texture.resource_path.begins_with(delivery.cache+"/"),"캐시 그림 "+path)
	before = delivery.requests
	game.begin(true)
	await process_frame
	check(game.mode=="play" and game.play.watch and game.play.is_studio and game.sound.music.playing,"자동 보기")
	check(game.sound.music.stream.resource_path.is_empty(),"내려받은 음원 사용")
	game.pause()
	game.resume()
	check(game.sound.music.playing,"재개")
	game.records.data.set_value(str(Content.Catalog.record(track)),"rating",30)
	game.home(track)
	game.practice(3)
	check(game.mode=="countdown" and game.play.practice==3,"구간 연습")
	game.home(track)
	game.begin(false)
	await process_frame
	check(game.mode=="play" and not game.play.watch and game.sound.music.playing,"직접 재생")
	check(delivery.requests==before,"재생 중 추가 요청 없음")
	game.home(Track.PUDDING)
	check(game.stage.studio_cast.console==null,"공용 무대 해제")

func screens(game: BroadcastGame, cache: String) -> void:
	for size in [Vector2i(360,640),Vector2i(390,744),Vector2i(412,915)]:
		root.size = size
		await create_timer(0.2).timeout
		var lite: bool = game.menu_view.downloads.rooms.has("lite")
		for track in ([Track.OFFICE,Track.PENGUIN,Track.REMIX] if lite else [Track.BLEEP,Track.STUDIO_REMIX]):
			game.home(track)
			await save_screen(cache,size,str(track))
		if lite:
			game.arcade.open(game.arcade.REMIX)
			await save_screen(cache,size,"arcade")
			game.records.data.set_value("0","rating",80)
			game.home(0)
			game.editions.open()
			game.editions.choose_hard(1)
			await save_screen(cache,size,"hard")
			game.editions.select(0)
			await save_screen(cache,size,"wake")
			game.editions.close()
			game.records.data.set_value("3","rating",80)
			game.series = true
			game.home(0)
			await save_screen(cache,size,"series")
			game.series = false
			game.records.data.clear()

func save_screen(cache: String, size: Vector2i, label: String) -> void:
	await create_timer(0.45).timeout
	RenderingServer.force_draw(false)
	var path := cache.path_join("%dx%d-%s.png" % [size.x,size.y,label])
	check(root.get_texture().get_image().save_png(path)==OK,"화면 저장")


func cache_test(folder: String) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	var shared := "a".repeat(64)
	var old := "1".repeat(64)
	var last := "2".repeat(64)
	var current := "3".repeat(64)
	var foreign := "4".repeat(64)
	for file in [old+".json",old+".ogg",last+".ogg",current+".ogg",shared+".ctex",current+".ogg.part",foreign+".ogg","keep.cfg"]:
		var output := FileAccess.open(folder.path_join(file),FileAccess.WRITE)
		output.store_string("test")
		output.close()
	for pin in [old,last,last,current,current]:
		var files := {"console.ctex":{"sha256":shared},"show6.ogg":{"sha256":pin}}
		Pack.maintain_cache(folder,{"studio-bleep":{"pin":pin,"files":files}})
	for file in [old+".json",old+".ogg",current+".ogg.part"]:
		check(not FileAccess.file_exists(folder.path_join(file)),"오래된 버전과 임시 파일 정리 "+file)
	for file in [last+".ogg",current+".ogg",shared+".ctex",foreign+".ogg","keep.cfg"]:
		check(FileAccess.file_exists(folder.path_join(file)),"공유·직전·현재 및 관리 외 파일 보존 "+file)

func wait_for_cache(delivery) -> void:
	for frame in 600:
		if not delivery.pack or not delivery.pack.reading_art:
			await process_frame
			return
		await process_frame
	check(false,"오락실 캐시 확인 시간 초과")

func arcade_recovery(game: BroadcastGame, cache: String) -> void:
	var arc := game.arcade
	var delivery := game.menu_view.downloads
	arc.open(arc.REMIX)
	await wait_for_cache(delivery)
	game.hud.download.pressed.emit()
	check(delivery.pack.active.size()==Pack.MAX_REQUESTS,"동시 요청 상한만큼 시작")
	arc.turn(arc.KEYS)
	await process_frame
	check(not delivery.pack and arc.view() and arc.pick==arc.KEYS,"다이얼 변경 시 오락실 받기 취소")
	arc.begin(true)
	check(game.sound.music.playing and delivery.requests==Pack.MAX_REQUESTS,"키캡은 설치 없이 플레이")
	arc.open(arc.REMIX)
	await wait_for_cache(delivery)
	await press_download(game)
	check(not delivery.pack and delivery.requests==Pack.MAX_REQUESTS+7,"리믹스를 먼저 받으면 그림 여섯 장과 전용 음원만 설치")
	if delivery.pack:
		return
	arc.begin(true)
	check(arc.stages.size()==6 and game.sound.music.playing,"리믹스 여섯 무대 준비")
	var path: String = arc.installed["res://art/arcade/diner.png"]
	game.home(0)
	await process_frame
	arc.open(arc.REMIX)
	check(delivery.pack and delivery.pack.reading_art,"오프라인 그림은 비동기 준비")
	arc.turn(arc.KEYS)
	arc.open(arc.REMIX)
	for i in 600:
		if not delivery.pack or not delivery.pack.pending_art.is_empty():
			break
		await process_frame
	check(delivery.pack and not delivery.pack.pending_art.is_empty(),"검증을 마친 그림을 읽는 중")
	arc.turn(arc.KEYS)
	for i in 60:
		await process_frame
	check(arc.pick==arc.KEYS and arc.active==arc.KEYS and not delivery.pack,"늦게 끝난 그림은 새 선택을 덮지 않음")
	game.home(0)
	var broken := FileAccess.open(path,FileAccess.READ_WRITE)
	var byte := broken.get_8()
	broken.seek(0)
	broken.store_8(byte^1)
	broken.close()
	arc.open(arc.REMIX)
	await wait_for_cache(delivery)
	check(delivery.pack and not arc.view(),"손상된 설치본에서는 무대를 열지 않음")
	await press_download(game)
	check(not delivery.pack and delivery.requests==Pack.MAX_REQUESTS+8,"손상된 파일 하나만 복구")
	check(not Array(DirAccess.get_files_at(cache)).any(func(file): return file.ends_with(".part")),"오락실 임시 파일 정리")

func arcade_tests(game: BroadcastGame, offline: bool) -> void:
	var arc := game.arcade
	var delivery := game.menu_view.downloads
	var expected := {"wax":5,"toy":1,"burger":3,"remix":1}
	for index in [arc.WAX,arc.TOY,arc.BURGER,arc.REMIX]:
		var id: String = arc.GAMES[index].id
		for path in Content.arcade_files(id).values():
			check(not ResourceLoader.exists(path),"오락실 내장 원본 제외 "+path)
		var before: int = delivery.requests
		if index==arc.TOY:
			arc.visit(arc.Toys.GIFTS[0])
		else:
			arc.open(index)
		await wait_for_cache(delivery)
		if offline and index==arc.TOY:
			check(not arc.in_menu(),"설치한 말랑이 선물은 바로 열림")
		check(delivery.requests==before,"게임을 고를 때는 요청 없음 "+id)
		if not offline:
			check(delivery.pack and not arc.view() and not game.hud.has("go"),"설치 전 시작 차단 "+id)
			var size: int = delivery.remaining
			await press_download(game)
			print("오락실 ",id,"  ",size," bytes  요청 ",delivery.requests-before,"회")
		if delivery.pack:
			check(false,"오락실 설치 실패 "+id+" "+delivery.pack.reason)
			return
		check(arc.view()!=null and arc.pick==index and arc.layer.visible,"오락실 미리보기 "+id)
		if index!=arc.TOY:
			arc.begin(true)
		elif arc.in_menu():
			arc.start()
		await process_frame
		check(game.sound.music.playing and game.sound.music.stream.resource_path.is_empty(),"오락실 캐시 재생 "+id)
		if index==arc.REMIX:
			check(arc.stages.has_all([arc.WAX,arc.KEYS,arc.BURGER]),"교대 무대 누락 없음")
		check(delivery.requests-before==(0 if offline else expected[id]),"공용 그림 재사용 "+id)
	game.home(0)
	check(arc.stages.is_empty() and arc.Toys.sheets.is_empty(),"오락실 그림 해제")

func lite_tests(game: BroadcastGame, mode: String, offline: bool) -> void:
	var delivery = game.menu_view.downloads
	game.home(Track.PUDDING)
	var center: Vector2 = game.dial.center()
	game.dial.press(1,center)
	var content: Content = game.stage.cast.content
	check(content.hinted.is_empty() and content.pending.is_empty() and not delivery.pack and not delivery.requests,"미설치 방송은 누르기만 해서는 설치나 미리 읽기를 시작하지 않음")
	game.dial.release(1,center,true)
	for id in range(1,Track.REMIX+1):
		game.home(id)
		for path in Content.lite_files(id,"",false).values():
			check(not ResourceLoader.exists(path),"정규 방송 원본 제외 "+path)
	game.home(0)
	game.begin(false)
	check(game.mode=="play" and game.sound.music.playing and delivery.requests==0,"푸딩은 처음부터 오프라인")
	game.home(0)
	game.records.data.set_value("0","rating",0)
	game.editions.open()
	game.editions.select(0)
	check(game.hud.launch.disabled and not delivery.pack,"잠긴 특집 받기 차단")
	game.editions.close()
	for id in Content.Catalog.ROWS:
		game.records.data.set_value(str(id),"rating",80)
	if mode=="series":
		game.series = true
		game.begin(false)
		if not offline:
			check(game.mode=="home" and delivery.pack and delivery.pack.series,"5편 시작 전에 모두 준비")
			await press_download(game)
			if delivery.pack:
				check(false,"5편 설치 "+delivery.pack.reason)
				return
			game.begin(false)
		var count: int = delivery.requests
		for id in 5:
			check(game.mode=="play" and game.channel==id and game.remaining==4-id,"5편 순서 %d"%id)
			if game.mode!="play":
				return
			game.play.advance(game.play.end)
			game.finish()
		check(delivery.requests==count,"연속 방송 중 추가 요청 없음")
		return
	if mode=="extras":
		game.editions.open()
		game.editions.select(0)
		game.hud.launch.pressed.emit()
		check(delivery.pack.busy,"도전 받기 시작")
		game.editions.select(1)
		check(not delivery.pack.busy and game.editions.audio=="_dub","탭 변경 시 이전 다운로드 취소")
		await install_challenge(game,false)
		check(delivery.missing(Track.STUDIO_REMIX),"통역실에서 제작실 리믹스 음원 제외")
		return
	for id in range(1,Track.CAMERA+1):
		game.home(id)
		var count: int = delivery.requests
		if not offline:
			var size: int = delivery.remaining
			await press_download(game)
			print("방송 ",id,"  ",size," bytes  요청 ",delivery.requests-count,"회")
		if delivery.pack:
			check(false,"방송 %d 설치 실패 "%id+delivery.pack.reason)
			return
		if id==Track.OFFICE:
			var installed_requests: int = delivery.requests
			game.title()
			game.home(Track.PUDDING)
			game.dial.press(2,center)
			for frame in 180:
				if content.pending.is_empty():
					break
				await process_frame
			var room := Content.room(id)
			check(content.textures.has(room) and content.textures[room]!=null and game.picked()==Track.PUDDING,"설치한 방송은 기기 캐시에서 미리 읽기")
			game.dial.release(2,center)
			check(game.picked()==id and not delivery.pack and delivery.requests==installed_requests,"설치된 방송 탭에 추가 요청 없음")
		game.records.data.set_value("tickets","count",5)
		for pair in [false,true]:
			game.session.relay = pair
			game.home(id)
			game.begin(false)
			check(game.mode=="play" and game.sound.music.playing and game.sound.music.stream.resource_path.is_empty(),"방송 재생 %d"%id)
			check(game.sound.tune.size()==game.play.total,"음높이와 응답 %d"%id)
			game.pause()
			game.resume()
			await process_frame
		game.session.relay = false
		game.home(id)
		game.practice(2)
		check(game.play.practice==2,"연습 %d"%id)
	game.home(Track.REMIX)
	game.start_encore()
	check(game.encore_mode and game.sound.music.playing,"앙코르 리믹스 재사용")
	for id in 13:
		game.records.data.set_value("tickets","count",5)
		game.home(id if id<10 else 0)
		game.editions.open()
		if id>=10:
			game.editions.select(id-10)
			game.records.data.set_value("edition_"+game.editions.key(),"live100",80)
			await install_challenge(game,offline)
			game.editions.configure()
		game.editions.choose_hard(1)
		check(game.editions.hard,"하드 선택 %d"%id)
		await install_challenge(game,offline)
		game.editions.close()
	await arcade_tests(game,offline)

func install_challenge(game: BroadcastGame, offline: bool) -> void:
	var delivery = game.menu_view.downloads
	var audio := game.editions.audio
	check(not ResourceLoader.exists("res://sound/show%s.ogg"%audio),"도전 음원 원본 제외 "+audio)
	if game.editions.track>=Track.BLEEP and game.editions.extra<0:
		check(not delivery.pack and not delivery.missing(game.editions.track,audio),"제작실 하드 전용 반주 설치 확인 "+audio)
	elif not offline:
		check(delivery.pack!=null and game.hud.launch.text.contains("받기"),"도전 받기 표시 "+audio)
		game.hud.launch.pressed.emit()
		while delivery.pack and delivery.pack.busy:
			await process_frame
		await process_frame
	if delivery.pack:
		check(false,"도전 설치 실패 "+audio+" "+delivery.pack.reason)
		return
	var count: int = delivery.requests
	game.hud.launch.pressed.emit()
	check(game.mode=="play" and game.editions.active and game.sound.music.playing,"도전 재생 "+audio)
	if not game.play.lessons.is_empty():
		check(game.sound.music.stream.resource_path.is_empty(),"도전 연습도 설치한 음원 사용 "+audio)
		game.hud.skip_lessons.pressed.emit()
	check(game.play.practice<0 and game.sound.tune.size()==game.play.total and game.sound.music.stream.resource_path.is_empty(),"도전 음원과 응답 "+audio)
	game.pause()
	game.resume()
	await process_frame
	check(delivery.requests==count,"도전 중 요청 없음 "+audio)
