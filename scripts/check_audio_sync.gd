extends SceneTree

# ./scripts/run-godot.command --headless --script "$PWD/scripts/check_audio_sync.gd"
# 같은 디코더로 처음부터 재생한 구간과 곧장 찾아간 구간을 비교한다.
const Catalog = preload("res://game/show_catalog.gd")
const Content = preload("res://game/show_content.gd")
const Clock = preload("res://game/clock_controller.gd")
const TIMES := [2210,22000,41000]
var errors := 0
var seeks := 0

func _initialize() -> void:
	for i in Catalog.CHANNELS+Catalog.DESKS:
		check_track(Content.song(i))
		check_track(Content.song(i,true))
		check_track("res://sound/show_hard%d.ogg"%i)
	check_track(Content.song(0,false,true))
	var editions: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/editions.json"))
	for show in editions.specials:
		for suffix in ["","_hard"]:
			check_track("res://sound/show_%s%s.ogg"%[show.id,suffix])
	check_clock()
	print("Ogg 시크 %d개와 시계 보정 검사, 실패 %d개"%[seeks,errors])
	quit(1 if errors else 0)

func check(ok: bool, label: String) -> void:
	if not ok:
		errors += 1
		printerr("실패  ",label)

func check_track(path: String) -> void:
	var stream: AudioStreamOggVorbis = load(path)
	var straight := stream.instantiate_playback()
	straight.start()
	var cursor := 0
	for ms in TIMES:
		var frame := roundi(AudioServer.get_mix_rate()*ms/1000.0)
		while cursor<frame:
			var count := mini(8192,frame-cursor)
			straight.mix_audio(1.0,count)
			cursor += count
		var expected := straight.mix_audio(1.0,2048)
		cursor += 2048
		var playback := stream.instantiate_playback()
		playback.start(ms/1000.0)
		var actual := playback.mix_audio(1.0,2048)
		# 리샘플러의 초기 이력은 건너뛰고 같은 위치의 1,536 프레임을 샘플별로 비교한다.
		var energy := 0.0
		for j in range(512,expected.size()):
			energy += expected[j].length_squared()
		check(energy>0 and actual.slice(512)==expected.slice(512),"%s, %dms"%[path,ms])
		seeks += 1

func check_clock() -> void:
	var clock := Clock.new(null)
	for error in [30,30,-30,-30,14,-14,0]:
		clock.follow(error)
	check(clock.correction_ms==0,"일시적인 편차 무시")
	for error in [15,15]:
		clock.follow(error)
	check(clock.correction_ms==0,"경계 편차 두 번은 무시")
	clock.follow(15)
	check(clock.correction_ms==0.5,"같은 방향의 15ms 편차 세 번째부터 보정")
	clock.start_us = 0
	check(clock.drift_samples==0 and clock.correction_ms==0,"시작 시각 변경 시 누적 편차 초기화")
	for target in [30.0,-30.0]:
		for i in 150:
			var prev := clock.correction_ms
			clock.follow(target-prev)
			check(absf(clock.correction_ms-prev)<=0.5,"보정 속도 상한")
		check(absf(target-clock.correction_ms)<3,"지속 편차 수렴")
	clock.tracking = true
	clock.start_us = 100000
	check(not clock.tracking and clock.correction_ms==0,"수동 시각 우선")
