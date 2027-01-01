extends SceneTree

# Godot Master 버스에서 같은 채보를 끄고 켠 순서로 녹음한다. 마지막에 solo를 붙이면 1인 동작을 켜고 끈 순서로 녹음한다.
# ./scripts/run-godot.command --write-movie /tmp/calls.avi --fixed-fps 60 --script "$PWD/scripts/preview_turn_calls.gd" -- /tmp/calls.wav
const Round = preload("res://game/round.gd")
const Sound = preload("res://game/sound.gd")
const Calls = preload("res://game/turn_calls.gd")
var sound := Sound.new()
var calls := Calls.new()
var capture := AudioEffectCapture.new()

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if DisplayServer.get_name()=="headless" or OS.get_cmdline_user_args().is_empty():
		printerr("60fps 녹화 모드와 비교 WAV의 출력 경로를 지정해 주세요.")
		sound.free()
		quit(1)
		return
	root.add_child(sound)
	var recorder := AudioEffectRecord.new()
	# 헤드리스 Ogg 위치는 큰 단위로 뛰므로 미리 듣기에서만 실제 믹스한 표본 수를 읽는다.
	AudioServer.add_bus_effect(0,capture)
	AudioServer.add_bus_effect(0,recorder)
	recorder.set_recording_active(true)
	var shows: Array = JSON.parse_string(FileAccess.get_file_as_string("res://game/shows.json"))
	var mix: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/remix.json"))
	var baseball := Round.new(shows[1],false,-1,false,true)
	if "solo" in OS.get_cmdline_user_args():
		for enabled in [true,false]:
			await excerpt(1,baseball,1100,8500,enabled)
			await excerpt(1,baseball,47300,50000,enabled)
			await excerpt(2,Round.new(shows[2],false,-1,false,true),17600,19850,enabled)
	else:
		for enabled in [false,true]:
			await excerpt(1,Round.new(shows[1]),3150,11950,enabled)
			await excerpt(1,baseball,25800,29600,enabled)
			await excerpt(5,Round.new(mix,false,-1,false,true),8070,11100,enabled)
	recorder.set_recording_active(false)
	var wav := recorder.get_recording()
	for i in 2:
		AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
	sound.free()
	var error := wav.save_to_wav(OS.get_cmdline_user_args()[0])
	print("차례 소리 비교 %.2f초"%wav.get_length())
	quit(error)

func excerpt(id: int, play: Round, start: int, end: int, enabled: bool) -> void:
	sound.setup(id,play.continuous)
	calls.broadcast(play,0)
	var index := play.note_times.bsearch(start)
	var origin := capture.get_pushed_frames()
	sound.start(start)
	while true:
		await process_frame
		var ms := start+roundi((capture.get_pushed_frames()-origin)*1000.0/AudioServer.get_mix_rate())
		capture.clear_buffer()
		if ms>=end:
			break
		if enabled and sound.use_turn_calls(false):
			var index_before := calls.next
			calls.advance(ms,sound)
			for j in range(index_before,calls.next):
				var event := calls.events[j]
				if event.at>=start:
					print("%s 예정 %dms · 녹음 요청 %dms"%[event.name,event.at,ms])
		while index<play.notes.size() and play.notes[index].at<=ms:
			var note := play.notes[index]
			if not note.demo:
				sound.strike(note,true,1)
			index += 1
	sound.stop()
	await create_timer(.24).timeout
