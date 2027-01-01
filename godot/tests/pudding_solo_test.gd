extends SceneTree

const Round = preload("res://game/round.gd")
const BeatGuide = preload("res://game/beat_guide.gd")
const Kitchen = preload("res://game/kitchen.gd")
const Records = preload("res://game/records.gd")
const Backup = preload("res://game/backup.gd")
const Content = preload("res://game/show_content.gd")
var failed := 0
var checks := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		printerr("실패  ",label)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var game = preload("res://main.tscn").instantiate()
	var tmp := "user://pudding-solo-%d"%OS.get_process_id()
	game.records = Records.new(tmp+".cfg")
	game.motion_file = tmp+".motion"
	game.sponsor.path = tmp+".sponsor"
	root.add_child(game)
	game.set_process(false)
	game.home(0)
	game.guide = false
	game.begin(false)
	var play: Round = game.play
	var show: Dictionary = game.shows[0]
	check(play.continuous and play.total==68 and play.notes.size()==68 and play.patterns.size()==16,"푸딩 연속 16구간 68타")
	check(play.end==Round.new(show).end and play.finish_ms==Round.new(show).finish_ms,"같은 곡 길이와 피니시")
	check(play.notes.all(func(n): return not n.demo and n.hit<0) and play.result().hits==0,"자동 성공 없음")
	check(game.sound.tune.size()==play.total and absf(game.sound.music.stream.get_length()*1000-play.end)<1,"멜로디 수와 반주 길이")
	check(game.sound.music.stream.resource_path==Content.song(0,true),"연속 방송 전용 반주")
	var first := play.note_times[0]
	check(play.bpm==112 and abs(first-roundi(5*play.beat_ms))<=1 and play.is_responding(first) and play.is_responding(play.turn_at(0)),"첫 박부터 양쪽 모두 내 입력")
	check(Kitchen.chef_frame(play,first-500,true)==Kitchen.Chef.READY and Kitchen.pose(play,first-500,false).due==999,"요리사가 먼저 준비")
	check(Kitchen.pose(play,first-250,false).due==250 and Kitchen.chef_frame(play,first,true)==Kitchen.Chef.NOD,"숟가락은 반 박 전 준비")
	game.update_play(first-100)
	check(not game.hud.turn.visible and not game.hud.beats.visible,"상단 점과 교대 표시 없이 플레이")
	for n in play.notes:
		game.press(n.at,1,false)
		game.update_play(n.at)
	check(play.result().hits==68 and play.result().exact==68 and play.result().rating==100,"전부 직접 쳐서 100%")
	check(play.bar_stats().points.all(func(p): return p==100.0),"모든 구간 분모에 두 마디 합산")
	var rising := play.bar_times[1]+roundi(2*play.beat_ms)
	var covered := play.bar_times[1]+roundi(5*play.beat_ms)
	check(BeatGuide.cover(play,play.bar_times[1])==0 and BeatGuide.cover(play,rising)>0 and BeatGuide.cover(play,rising)<0.5 and BeatGuide.cover(play,covered)==1,"김이 단계적으로 올라옴")
	check(BeatGuide.cover(play,play.bar_times[2])==0 and BeatGuide.cover(play,play.turn_at(14))==1 and BeatGuide.cover(play,play.turn_at(15))==0,"새 패턴 전에 복귀, 막판 관객과 피니시")
	game.records.data.set_value("0","exact",45)
	game.records.record(0,play)
	var rec := Records.new(tmp+".copy")
	check(Backup.merge(rec,Backup.encode(game.records)) and rec.best(0,"exact")==45 and rec.best(0,"solo_exact")==68 and rec.unlocked(1),"기존 기록과 새 타수 분리, 해금 유지")
	var cursor := 0
	for g in play.patterns.size():
		var part := Round.new(show,false,g,false,true)
		check(part.total==play.group_total(g) and part.notes[0].order==cursor and part.notes[-1].order==cursor+part.total-1 and BeatGuide.cover(part,part.start+500)==0,"연습 %d 입력 수와 음높이 순서"%g)
		cursor += part.total
	play.rewind(play.bar_times[1])
	check(play.result().hits==4 and BeatGuide.cover(play,covered)==0,"되감은 마디의 누락으로 가림 해제")
	play.tap(play.note_times[4],1)
	play.tap(play.note_times[5],1)
	var miss := play.note_times[6]+Round.WINDOW
	check(BeatGuide.cover(play,miss)==1 and BeatGuide.cover(play,miss+302)==0,"놓치고 반 박 뒤에는 요리사가 보인다")
	play.tap(miss+336,1)
	check(BeatGuide.cover(play,miss+347)==0,"추가 헛손질로 김이 다시 생기지 않는다")
	play.rewind(play.bar_times[1])
	for i in range(4,8):
		play.tap(play.note_times[i],1)
	check(play.penalties.is_empty() and BeatGuide.cover(play,covered)==1,"되감은 뒤 다시 성공하면 김도 복원")
	game.home(0)
	game.settings()
	var old := ConfigFile.new()
	old.set_value("screen","beat_ring",false)
	old.set_value("screen","keep_chef",true)
	old.save(game.motion_file)
	game.settings_view.load_motion()
	check(game.settings_view.cues()==2 and game.stage.keep_guide and game.guide and game.beat_ring,"예전에 따로 켠 요리사 설정은 많이로 이어짐")
	game.home(0)
	game.practice(2)
	check(game.clock.count_beat==4 and game.play.total==6,"연습 네 박 준비와 6타")
	game.resume()
	game.update_play(game.play.start+50)
	check(game.hud.beats.visible and game.hud.beats.responding,"연습 첫 마디부터 점 표시")
	game.finish()
	check(game.mode=="review" and game.play.result().hits==0,"무입력 6타 연습 결과")
	game.home(0)
	game.session.relay = true
	game.begin(false)
	check(not game.play.continuous and game.play.total==42 and game.play.notes[0].demo and game.sound.music.stream.resource_path==Content.song(0),"2인 교대와 기존 반주 유지")
	var calls = game.voice.calls
	check(calls.events.size()>=2 and calls.events[1].target==game.play.phrases[1][0].at,"푸딩 교대에서 시범 뒤 첫 입력을 예고")
	if not calls.events.is_empty():
		game.update_play(calls.events[0].at)
	check(game.sound.cue_fx.playing,"교대 구령 재생")
	# 교대 반주와 음성 재생을 바로 종료해도 믹서에서 해제되어야 한다.
	var playing: Array[WeakRef] = []
	for player in [game.sound.music,game.sound.fx,game.sound.cue_fx]:
		playing.append(weakref(player.get_stream_playback()))
	game.sound.stop()
	game.free()
	var deadline := Time.get_ticks_msec()+2000
	for playback in playing:
		while playback.get_ref()!=null and Time.get_ticks_msec()<deadline:
			await process_frame
		check(playback.get_ref()==null,"교대 반주·효과음·음성 재생 객체 해제")
	for ext in [".cfg",".motion",".sponsor"]:
		if FileAccess.file_exists(tmp+ext):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp+ext))
	print("푸딩 연속 방송 검사 %d개 중 %d개 실패"%[checks,failed])
	quit(int(failed>0))
