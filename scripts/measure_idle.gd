extends Node

# 측정 전용 프로젝트의 시작 장면에만 포함한다. 정지 화면에서는 draw 신호가 오지 않을 수 있다.
var metrics := {}
var game
var draws := 0
var last_draw := 0
var intervals := PackedFloat64Array()

func _ready() -> void:
	if not str(ProjectSettings.get_setting("application/config/name")).begins_with("HanipBench-"):
		push_error("측정용 사본에서만 실행하세요")
		get_tree().quit(1)
		return
	run.call_deferred()

func drawn() -> void:
	var now := Time.get_ticks_usec()
	if last_draw:
		intervals.append((now-last_draw)/1000.0)
	last_draw = now
	draws += 1

func sample(label: String) -> bool:
	await get_tree().create_timer(0.65).timeout
	intervals.clear()
	last_draw = 0
	draws = 0
	var frames := Engine.get_process_frames()
	var start := Time.get_ticks_usec()
	await get_tree().create_timer(1.5).timeout
	var seconds := (Time.get_ticks_usec()-start)/1000000.0
	var expected := "play" if label in ["play","resume"] else "pause" if label in ["hidden","pause"] else "home"
	if game.mode!=expected or (game.unfocused or game.backgrounded)!=(label=="hidden"):
		push_error("측정 중 화면 변경 %s (%s, unfocused=%s, backgrounded=%s)"%[label,game.mode,game.unfocused,game.backgrounded])
		return false
	metrics[label+"_draw_hz"] = snappedf(draws/seconds,0.01)
	metrics[label+"_process_hz"] = snappedf((Engine.get_process_frames()-frames)/seconds,0.01)
	if label in ["play","resume","home"]:
		if intervals.is_empty():
			push_error("화면 갱신 없음 " + label)
			return false
		intervals.sort()
		metrics[label+"_p95_ms"] = intervals[ceili(intervals.size()*0.95)-1]
		metrics[label+"_over25"] = Array(intervals).filter(func(ms): return ms>25.0).size()
	return true

func scenario() -> bool:
	game.motion_mode = 2
	game.apply_motion()
	game.home(0)
	if not await sample("home"):
		return false
	game.motion_mode = 1
	game.apply_motion()
	game.home(0)
	if not await sample("reduced"):
		return false
	game.motion_mode = 2
	game.apply_motion()
	game.home(0)
	game.begin(true)
	if not await sample("play"):
		return false
	game.pause()
	if not await sample("pause"):
		return false
	game.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	game.notification(NOTIFICATION_APPLICATION_PAUSED)
	if not await sample("hidden"):
		return false
	game.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	game.notification(NOTIFICATION_APPLICATION_RESUMED)
	game.resume()
	return await sample("resume")

func run() -> void:
	# macOS에서 새 창을 띄운 직후 발생하는 포커스 전환은 측정에서 제외한다.
	if OS.get_name()=="macOS":
		await get_tree().create_timer(1.5).timeout
	game = load("res://main.tscn").instantiate()
	add_child(game)
	RenderingServer.frame_post_draw.connect(drawn)
	var valid := await scenario()
	RenderingServer.frame_post_draw.disconnect(drawn)
	game.sound.stop()
	await get_tree().process_frame
	game.queue_free()
	await get_tree().create_timer(0.3).timeout
	if not valid:
		finish(false)
		return
	var report := JSON.stringify(metrics)
	var file := FileAccess.open("user://idle.json",FileAccess.WRITE)
	if not file:
		push_error("측정 결과 저장 실패")
		finish(false)
		return
	file.store_line(report)
	file.close()
	print("IDLE ",report)
	finish(true)

func finish(valid: bool) -> void:
	if OS.get_name() in ["Android","iOS"]:
		var result := Label.new()
		result.text = "측정 완료\nuser://idle.json" if valid else "측정 중단\n앱을 다시 열어 주세요"
		add_child(result)
	else:
		get_tree().quit(0 if valid else 1)
