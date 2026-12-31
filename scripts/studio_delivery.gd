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

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() not in [4,5]:
		printerr("python3 scripts/studio_delivery.py test 또는 preview로 실행하세요.")
		quit(1)
		return
	var mode := args[0]
	var pack := Pack.new()
	root.add_child(pack)
	var previous := args[4] if args.size()==5 else ""
	var files := await pack.install("" if args[1]=="offline" else args[1],args[2].simplify_path(),args[3],previous)
	print("요청 %d회  %s" % [pack.requests,pack.reason])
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
		for path in [Content.song(Track.BLEEP),Content.pose("console"),Content.pose("buzzer")]:
			check(not ResourceLoader.exists(path),"원본이 빠진 시험 사본 "+path)
	var game = preload("res://main.tscn").instantiate()
	game.records = Records.new(args[2].path_join("preview.cfg"))
	game.motion_file = args[2].path_join("preview.motion")
	game.sponsor.path = args[2].path_join("preview.sponsor")
	game.records.data.set_value(str(Track.OFFICE),"rating",80)
	check(Pack.attach(game,files),"입장 전 파일 연결")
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
	if mode=="preview":
		return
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
	check(not Pack.attach(game,files),"플레이 중 파일 교체 차단")
	var stream: AudioStreamOggVorbis = game.sound.music.stream
	check(stream.resource_path.is_empty() and absf(stream.get_length()*1000-game.play.end)<2,"외부 음원의 길이와 채보")
	if mode=="compare":
		var reference = load(Content.song(Track.BLEEP))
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
