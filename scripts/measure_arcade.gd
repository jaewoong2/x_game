extends SceneTree

# 데스크톱 경량 사본과 해당 사본의 public 폴더로 설치 완료 후 오락실 진입을 잰다.
# 재현 명령은 docs/hanip/PERFORMANCE-REVIEW.md에 있다.
const Records = preload("res://game/records.gd")
const Shelf = preload("res://game/arcade/shelf.gd")
const SAMPLES := 7

func _initialize() -> void:
	run.call_deferred()

func measure(game: BroadcastGame, index: int) -> bool:
	var delivery = game.menu_view.downloads
	var calls := []
	var ready := []
	for i in SAMPLES:
		var start := Time.get_ticks_usec()
		game.arcade.open(index)
		calls.append((Time.get_ticks_usec()-start)/1000.0)
		for frame in 600:
			if not delivery.pack or not delivery.pack.reading_art:
				break
			await process_frame
		ready.append((Time.get_ticks_usec()-start)/1000.0)
		if delivery.pack or delivery.requests or game.arcade.pick!=index or not game.arcade.view():
			printerr("설치된 무대를 열지 못했습니다. 사본과 public 폴더 조합을 확인하세요.")
			return false
		for frame in 8:
			await process_frame
		game.home(0)
		for frame in 8:
			await process_frame
	calls.sort()
	ready.sort()
	print("%s %d회 중앙값  호출 %.2f ms  무대 준비 %.2f ms  요청 %d회" % [
		game.arcade.GAMES[index].id,SAMPLES,calls[SAMPLES/2],ready[SAMPLES/2],delivery.requests])
	return true

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=1 or not DirAccess.dir_exists_absolute(args[0]) or not FileAccess.file_exists("res://studio_delivery.json"):
		printerr("경량 사본에서 실행하고 public 폴더의 절대 경로를 넘기세요.")
		quit(1)
		return
	var game: BroadcastGame = load("res://main.tscn").instantiate()
	var temp := "user://measure-arcade-%d" % Time.get_ticks_usec()
	game.records = Records.new(temp+".cfg")
	game.motion_file = temp+".motion"
	game.sponsor.path = temp+".sponsor"
	game.arcade.shelf = Shelf.new(temp+".arcade")
	game.menu_view.studio_cache = args[0]
	root.add_child(game)
	game.set_process(false)
	game.motion_mode = 1
	game.apply_motion()
	var delivery = game.menu_view.downloads
	delivery.checked_cache = true  # 배포 폴더를 읽기만 하고 캐시 정리는 건너뛴다.
	delivery.origin = ""
	game.home(0)
	for frame in 12:
		await process_frame
	var ok := await measure(game,game.arcade.WAX)
	if ok:
		ok = await measure(game,game.arcade.REMIX)
	game.queue_free()
	await create_timer(1.2).timeout
	for suffix in [".cfg",".motion",".sponsor",".arcade"]:
		if FileAccess.file_exists(temp+suffix):
			DirAccess.remove_absolute(temp+suffix)
	quit(int(not ok))
