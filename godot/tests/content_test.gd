extends SceneTree

const Content = preload("res://game/show_content.gd")
const Catalog = preload("res://game/show_catalog.gd")
const Track = Catalog.Track
const Records = preload("res://game/records.gd")
var checks := 0
var failed := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		printerr("실패  ",label)

func wait_for_preview(content: Content) -> void:
	for frame in 180:
		if content.pending.is_empty():
			break
		await process_frame
	check(content.pending.is_empty(),"미리 읽기 완료")

func dial_checks(game: BroadcastGame, content: Content) -> void:
	game.home(Track.PUDDING)
	var dial = game.dial
	var center: Vector2 = dial.center()
	var first := Content.room(Track.OFFICE)
	dial.press(1,center)
	check(first in content.hinted and game.picked()==Track.PUDDING,"손잡이를 누르면 선택 전 다음 편 그림만 요청")
	dial.release(1,center,true)
	await wait_for_preview(content)
	check(content.textures.is_empty() and game.picked()==Track.PUDDING,"취소 후 늦게 끝난 요청은 버림")
	dial.press(2,center)
	await wait_for_preview(content)
	check(content.textures.has(first) and game.stage.channel==Track.PUDDING,"원화 준비 중에는 푸딩 유지")
	var ready: WeakRef = weakref(content.textures[first])
	dial.release(2,center)
	check(ready.get_ref()!=null and game.stage.cast.scenery==ready.get_ref() and content.hinted.is_empty(),"떼면 준비한 원화로 방송 전환")
	var kept := content.textures.keys()
	var rim: Vector2 = center+Vector2.UP.rotated(dial.step*Track.PENGUIN)*dial.size.x*0.43
	dial.press(3,rim)
	await wait_for_preview(content)
	check(content.textures.has(Content.room(Track.PENGUIN)),"둘레는 누른 눈금의 방송 준비")
	dial.let_go()
	check(content.textures.size()==kept.size() and content.textures.has_all(kept),"다이얼을 놓으면 기존 방송과 공유 그림만 유지")
	dial.press(4,center)
	game.begin(true)
	await wait_for_preview(content)
	check(content.hinted.is_empty() and content.textures.size()==kept.size() and content.textures.has_all(kept),"본방 시작 시 다음 편 그림 해제")
	game.title()

func run() -> void:
	var game = preload("res://main.tscn").instantiate()
	var temp := "user://content-test-%d" % Time.get_ticks_usec()
	game.records = Records.new(temp+".cfg")
	game.motion_file = temp+".motion"
	game.sponsor.path = temp+".sponsor"
	root.add_child(game)
	game.set_process(false)
	game.motion_mode = 2
	game.apply_motion()
	var stage = game.stage
	var content: Content = stage.cast.content
	var studio = stage.studio_cast
	await dial_checks(game,content)
	var counts := [0,3,4,3,3,11,5,6,5,7]
	for id in counts.size():
		var files := Content.images(id)
		check(files.size()==counts[id],"%d번 무대별 그림 수" % id)
		check(FileAccess.file_exists(Content.chart(id)) and FileAccess.file_exists(Content.tune(id)) and ResourceLoader.exists(Content.song(id)),"%d번 채보·음높이·본방 파일" % id)
		game.home(id)
		game.begin(true)
		check(game.sound.music.stream.resource_path==Content.song(id,id<Catalog.REGULAR),"%d번 자동 보기 음원" % id)
		check(content.textures.size()==files.size() and content.textures.has_all(files.keys()) and not content.textures.values().has(null),"%d번 재생 전 필요한 원화만 준비" % id)
		await process_frame
	check(Content.images(Track.PENGUIN).has(Content.pose("props")),"체육관 매트를 재생 전 준비")
	game.home(Track.PUDDING)
	check(game.sound.music.stream==null,"홈에서 지난 곡 참조 해제")
	check(content.textures.is_empty() and studio.panel_box.texture==null and studio.buzzer==null and studio.captions.sheet==null and studio.cutins.sheet==null,"제작실을 나가면 콘솔과 도구 해제")
	game.home(Track.OFFICE)
	var props: WeakRef = weakref(stage.cast.poses.props.tex)
	game.home(Track.GIMBAP)
	check(props.get_ref()==stage.cast.poses.props.tex and content.textures.size()==5,"직장인과 김밥이 소품 한 장 공유")
	game.home(Track.MOCHI)
	check(not content.textures.has(Content.room(Track.OFFICE)) and content.textures.has(Content.room(Track.GIMBAP)),"같은 밴드는 직전 채널까지만 유지")
	game.home(Track.CAPTION)
	check(stage.cast.ears==null and stage.cast.scenery==null and studio.buzzer!=null and studio.captions.sheet!=null,"자막실은 토끼 귀 대신 손과 키보드 준비")
	game.home(Track.PUDDING)
	await process_frame
	check(props.get_ref()==null and not ResourceLoader.has_cached(Content.pose("mochi")),"마지막 사용자가 나가면 공유 그림 해제")
	game.home(Track.REMIX)
	game.preview(0)
	check(not content.pending.is_empty() or content.textures.has(Content.room(Track.OFFICE)),"다음 시범을 미리 요청")
	game.home(Track.PUDDING)
	await wait_for_preview(content)
	check(content.textures.is_empty() and stage.channel==Track.PUDDING,"늦게 끝난 요청이 푸딩을 바꾸지 않음")
	game.home(Track.REMIX)
	game.preview(0)
	await wait_for_preview(content)
	check(content.textures.has_all(Content.images(Track.OFFICE).keys()),"교대 전에 직장인 원화 준비")
	for cycle in 2:
		for i in Catalog.SPOTS.size():
			game.preview(i*4000+10)
			check(stage.channel==Catalog.SPOTS[i] and (stage.channel==0 or stage.cast.scenery!=null),"특집 %d바퀴 %d번 교대" % [cycle+1,i])
		check(content.textures.size()==11,"특집 한 바퀴의 정규 무대만 유지")
	game.records.data.set_value(str(Track.REMIX),"rating",100)
	game.encore.start_encore()
	check(game.encore_mode and content.textures.size()==11 and content.pending.is_empty() and game.sound.music.stream.resource_path==Content.song(Track.REMIX),"앙코르는 정규 무대 전체와 리믹스 음원 사용")
	game.home(Track.STUDIO_REMIX)
	game.title()
	check(content.textures.is_empty() and studio.panel_box.texture==null,"타이틀에서 모든 추가 무대 해제")
	game.sound.stop()
	game.queue_free()
	await create_timer(0.25).timeout
	print("콘텐츠 검사 %d개 중 %d개 실패" % [checks,failed])
	quit(1 if failed else 0)
