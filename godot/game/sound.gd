extends Node

const Catalog = preload("res://game/show_catalog.gd")
const Content = preload("res://game/show_content.gd")
const Track = Catalog.Track

# 음악과 모든 효과음을 맡는다. 응답 멜로디는 음악에서 비어 있고, 맞힌 순간에 그 음을 채운다.
const FX := {
	"pop":preload("res://sound/pop.wav"), "stretch":preload("res://sound/stretch.wav"),
	"bleep":preload("res://sound/bleep.wav"),
	"shine":preload("res://sound/shine.wav"), "miss":preload("res://sound/miss.wav"),
	"finish":preload("res://sound/finish.wav"),
	"audience":preload("res://sound/audience.wav"),
	"oops":preload("res://sound/oops.wav"), "count":preload("res://sound/count.wav"),
	"cheer":preload("res://sound/cheer.wav"),
	"dial":preload("res://sound/dial.wav"), "static":preload("res://sound/static.wav"),
	"relay":preload("res://sound/relay.wav"), "typing":preload("res://sound/typing.wav"), "soul":preload("res://sound/soul.wav"),
	"reel":preload("res://sound/reel.wav"), "servo":preload("res://sound/servo.wav"),
	"flat":preload("res://sound/fail_flat.wav"), "crow":preload("res://sound/fail_crow.wav")}
# 야구 생중계에서는 같은 이름의 공용 소리 대신 이것을 낸다. 길이 제한도 공용 소리와 같다.
const PARK := {
	"miss":preload("res://sound/park_miss.wav"), "oops":preload("res://sound/park_swing.wav"),
	"finish":preload("res://sound/park_finish.wav"), "audience":preload("res://sound/park_crowd.wav"),
	"cheer":preload("res://sound/park_cheer.wav")}
const PARK_JINGLES := {"perfect":preload("res://sound/park_perfect.wav"), "win":preload("res://sound/park_win.wav"), "fine":preload("res://sound/park_fine.wav"), "lose":preload("res://sound/park_lose.wav")}
# 본방 컷인. 다음 예고까지 빈 때에만 낸다.
const CUTINS := {"thud":preload("res://sound/cutin_thud.wav"), "crow":preload("res://sound/cutin_crow.wav")}
# 제작실 방마다 누르는 동안과 떼는 순간의 소리. note는 멜로디 음높이로 울리고, sing이면 누르는 소리도 그 음을 따라간다.
const DESKS := {
	Track.BLEEP:{"hit":preload("res://sound/hit6.wav"), "hold":"bleep", "lift":preload("res://sound/relay.wav"), "fail":"flat", "note":preload("res://sound/blip.wav"), "sing":true},
	# 키보드는 누를 때 '도'(more), 뗄 때 '각'(ups)을 따로 낸다. 키 소리가 또렷하게 반짝임은 빼고 멜로디는 낮춘다(dry).
	Track.CAPTION:{"hit":preload("res://sound/key_big.wav"), "dry":-8.0,
		"more":[preload("res://sound/key_d0.wav"),preload("res://sound/key_d1.wav"),preload("res://sound/key_d2.wav"),preload("res://sound/key_d3.wav"),preload("res://sound/key_d4.wav"),preload("res://sound/key_d5.wav")],
		"ups":[preload("res://sound/key_u0.wav"),preload("res://sound/key_u1.wav"),preload("res://sound/key_u2.wav"),preload("res://sound/key_u3.wav"),preload("res://sound/key_u4.wav"),preload("res://sound/key_u5.wav")],
		"hold":"typing", "lift":preload("res://sound/enter.wav"), "fail":"flat", "note":preload("res://sound/key_note.wav")},
	Track.CUTIN:{"hit":preload("res://sound/hit8.wav"), "hold":"soul", "lift":preload("res://sound/hit8.wav"), "fail":"crow", "note":preload("res://sound/skull_note.wav")},
	# 가위와 셔터는 실제 녹음만 들려준다. 멜로디 음과 반짝임을 겹치면 '띵' 하는 기계음이 된다(bare).
	Track.EDIT:{"hit":preload("res://sound/snip0.wav"), "bare":true,
		"more":[preload("res://sound/snip0.wav"),preload("res://sound/snip1.wav"),preload("res://sound/snip2.wav"),preload("res://sound/snip3.wav")],
		"hold":"reel", "lift":preload("res://sound/splice.wav"), "fail":"flat"},
	Track.CAMERA:{"hit":preload("res://sound/shutter0.wav"), "bare":true,
		"more":[preload("res://sound/shutter0.wav"),preload("res://sound/shutter1.wav"),preload("res://sound/shutter2.wav"),preload("res://sound/shutter3.wav")],
		"hold":"servo", "lift":preload("res://sound/boom.wav"), "fail":"flat"}}
# 푸딩 원곡의 음높이에 맞춰 두 음절을 번갈아 낸다.
const PUDDING_VOICES := [preload("res://sound/song0.wav"),preload("res://sound/song0b.wav")]
const PUDDING_SPOON := preload("res://sound/pudding_spoon.wav")
const SONG_NOTES := {
	Track.MOCHI:preload("res://sound/song2.wav"),
	Track.GIMBAP:preload("res://sound/song4.wav")}
const KEY_GAP := 0.09   # ups 앞에 비워 둔 시간(초)
# 목소리는 언어를 따라간다. 언어별 파일은 project.godot의 translation_remaps에 적고, 적지 않은 언어는 한국어를 쓴다.
const VOICES := ["go","fever","super","oops"]
var voice_streams: Dictionary[String, AudioStream] = {"zap":preload("res://sound/zap.wav")}
const JINGLES := {"perfect":preload("res://sound/perfect.wav"), "win":preload("res://sound/win.wav"), "fine":preload("res://sound/fine.wav"), "lose":preload("res://sound/lose.wav"), "doom":preload("res://sound/doom.wav")}
const LOOP := 32000   # 메뉴 음악 한 바퀴(ms)
# shine은 C의 배음으로 만들었다. tune WAV의 기준음(scripts/sound.py의 base)에 맞춘다.
const BASE := [72,70,74,74,76]
var music := AudioStreamPlayer.new()
var installed_songs := {}
var lobby := AudioStreamPlayer.new()   # 메뉴 음악. 반주 하나와 방송별 멜로디 다섯을 함께 재생한다.
var lead := 0:         # 지금 들리는 멜로디의 방송 번호
	set(value):
		if lead==value:
			return
		lead = value
		if lobby.playing:
			set_process(true)
var lobby_ms := 0
var opening := false  # 첫 소리가 귀에 닿기 전이면 참
var fx := AudioStreamPlayer.new()
var calls_enabled := true
var cue_fx := AudioStreamPlayer.new()  # 보이스 큐. 판정 효과음(fx/last)과 분리한다.
var jingle := AudioStreamPlayer.new()
var tap := AudioStreamPlayer.new()
var tunes: Array = JSON.parse_string(FileAccess.get_file_as_string(Content.tune(Track.PUDDING)))
var remix_tune: Array = JSON.parse_string(FileAccess.get_file_as_string(Content.tune(Track.REMIX)))
var studio_tunes: Array = Catalog.DESK_TRACKS.map(func(id): return JSON.parse_string(FileAccess.get_file_as_string(Content.tune(id))))
var scene := 0      # 이번 방송의 번호. 리믹스에서는 음마다 적힌 번호를 먼저 쓴다.
var at_park := false   # 야구 본방부터 결과까지 참. 메뉴로 나가면 공용 소리로 돌아간다.
var all_hits: Array[AudioStream] = []
var all_notes: Array[AudioStream] = []
var hit_sound: AudioStream
var note_sound: AudioStream
var pudding_sings := false
var hold_sound: AudioStream = FX.stretch
var tune := []      # 이번 방송의 응답마다 채울 멜로디 높이
var beat_cues := false  # 1인 반주에 준비음과 접점이 들어 있다.
var pull := -1      # 재생 중인 꾹 소리
var key_up: AudioStream   # 눌린 채 아직 올라오지 않은 키의 '각'
var key_at := 0      # 그 키를 누른 때. 소리에만 쓰고 판정에는 쓰지 않는다.
var auto_lift := false   # 자동 보기처럼 손을 떼는 입력이 없으면 참
var spoken := ""    # 마지막 대사. 검사에서 읽는다.
var last := ""      # 마지막 효과음 이름. 검사에서 읽는다.

func _init() -> void:
	set_process(false)
	reload_voices()
	music.bus = &"BGM"
	lobby.bus = &"BGM"
	jingle.bus = &"BGM"
	fx.bus = &"SFX"
	tap.bus = &"SFX"
	cue_fx.bus = &"Voice"
	for node in [music,lobby,fx,cue_fx,jingle,tap]:
		add_child(node)
	fx.stream = AudioStreamPolyphonic.new()
	fx.stream.polyphony = 32
	cue_fx.stream = AudioStreamPolyphonic.new()
	cue_fx.stream.polyphony = 8
	for i in Catalog.REGULAR:
		all_hits.append(load("res://sound/hit%d.wav"%i))
		all_notes.append(load("res://sound/tune%d.wav"%i))
	tap.stream = preload("res://sound/button.wav")

func _exit_tree() -> void:
	stop()
	tap.stop()

func set_muted(muted: bool) -> void:
	AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Master"),muted)

func setup(channel: int, continuous := false, cherry := false, edition := "") -> void:
	stop()
	music.pitch_scale = 1.0
	hold_sound = FX.stretch
	scene = channel
	pudding_sings = channel==Track.PUDDING and not cherry
	at_park = channel==Track.OFFICE
	beat_cues = continuous
	var path := "res://sound/show%s.ogg"%edition if edition else Content.song(channel,continuous,cherry)
	music.stream = AudioStreamOggVorbis.load_from_file(installed_songs[path]) if installed_songs.has(path) else load(path)
	if channel >= Catalog.CHANNELS:
		var desk: Dictionary = DESKS[Track.BLEEP if channel==Track.STUDIO_REMIX else channel]
		tune = studio_tunes[Catalog.desk_index(channel)]
		hit_sound = desk.hit
		note_sound = all_notes[Track.GIMBAP]
		hold_sound = FX[desk.hold]
	elif channel == Track.REMIX:
		tune = remix_tune
		hit_sound = all_hits[Track.PUDDING]
		note_sound = all_notes[Track.PUDDING]
	else:
		tune = tunes[channel]
		hit_sound = PUDDING_SPOON if pudding_sings else all_hits[channel]
		note_sound = SONG_NOTES.get(channel,all_notes[channel])
	if edition:
		tune = JSON.parse_string(FileAccess.get_file_as_string("res://sound/tune%s.json"%edition))
	elif continuous or cherry:
		tune = JSON.parse_string(FileAccess.get_file_as_string(Content.tune(channel,continuous,cherry)))

func set_speed(rate: float) -> void:
	music.pitch_scale = rate

func start(ms: int) -> void:
	pull = -1
	key_up = null
	fx.play()
	music.play(ms/1000.0)

# 박자 맞추기에서 쓰는 1초 간격 소리다. 본편과 지연이 같도록 음악과 같은 플레이어로 낸다.
func metronome() -> void:
	stop()
	at_park = false
	set_speed(1.0)
	var beat: AudioStreamWAV = load("res://sound/beat.wav")
	beat.loop_mode = AudioStreamWAV.LOOP_FORWARD
	beat.loop_begin = beat.mix_rate
	beat.loop_end = 2*beat.mix_rate
	music.stream = beat
	start(0)

func stop() -> void:
	set_process(false)
	hush()
	lobby.stop()

func hush() -> void:
	pull = -1
	for node in [music,fx,cue_fx,jingle]:
		node.stop()

func reload_voices() -> void:
	for name in VOICES:
		voice_streams[name] = load("res://sound/vo_%s.wav"%name)

# 펭귄은 원곡의 준비음만 쓴다.
func use_turn_calls(cherry: bool, track: int = scene) -> bool:
	return calls_enabled and (cherry or track!=Track.PENGUIN)

func turn_call(sample_: AudioStream, rate: float) -> void:
	if not cue_fx.playing:
		cue_fx.play()
	cue_fx.get_stream_playback().play_stream(sample_,0,0.0,rate*music.pitch_scale)

func cue(name: String, db := 0.0) -> void:
	if not voice_streams.has(name):
		return
	spoken = name
	var player := fx if name=="zap" else cue_fx
	if not player.playing:
		player.play()
	player.get_stream_playback().play_stream(voice_streams[name],0,db)

# 반주 위에 낼 소리의 칸. 0~4는 방송별 멜로디, 5는 타이틀의 숟가락, 제작실은 반주만 쓴다.
func part_on() -> int:
	return Catalog.REGULAR if lead<0 else lead

# 메뉴 음악을 켠다. 이미 나오고 있으면 끊지 않고 멜로디 악기만 그 방송 것으로 바꾼다. -1이면 타이틀이다.
func menu(channel: int) -> void:
	hush()
	at_park = false
	music.stream = null
	lead = channel
	if lobby.playing:
		return
	if not lobby.stream:
		lobby.stream = AudioStreamSynchronized.new()
		lobby.stream.stream_count = Catalog.CHANNELS+1
		for i in Catalog.CHANNELS:
			var part: AudioStreamWAV = load("res://sound/menu%s.wav"%(str(i-1) if i else ""))
			part.loop_mode = AudioStreamWAV.LOOP_FORWARD
			part.loop_begin = 0
			part.loop_end = roundi(part.mix_rate*LOOP/1000.0)
			lobby.stream.set_sync_stream(i,part)
		# 타이틀의 숟가락 소리. 2초짜리를 되풀이해 반주와 한 샘플도 어긋나지 않는다.
		var spoon: AudioStreamWAV = load("res://sound/title.wav")
		spoon.loop_mode = AudioStreamWAV.LOOP_FORWARD
		spoon.loop_begin = 0
		spoon.loop_end = roundi(spoon.mix_rate*2.0)
		lobby.stream.set_sync_stream(Catalog.CHANNELS,spoon)
	for i in Catalog.CHANNELS:
		lobby.stream.set_sync_stream_volume(i+1,0.0 if i==part_on() else -60.0)
	lobby_ms = 0
	opening = true
	lobby.play()
	set_process(true)

func _process(delta) -> void:
	if not lobby.playing:
		set_process(false)
		return
	if opening and lobby.get_playback_position()>1:
		opening = false
	# 멜로디를 0.2초에 걸쳐 바꿔 끼워 튀는 소리를 막는다.
	var moving := false
	var target := part_on()
	for i in Catalog.CHANNELS:
		var now: float = db_to_linear(lobby.stream.get_sync_stream_volume(i+1))
		var goal := 1.0 if i==target else 0.001
		if not is_equal_approx(now,goal):
			moving = true
			lobby.stream.set_sync_stream_volume(i+1,linear_to_db(move_toward(now,goal,delta*5)))
	if not moving and not opening:
		set_process(false)

# 메뉴 음악에서 지금 귀에 들리는 위치(0~31999ms). 홈 무대가 이 시계로 움직인다.
func menu_ms(shift := 0) -> int:
	if not lobby.playing:
		return 0
	var at := lobby.get_playback_position()+AudioServer.get_time_since_last_mix()-AudioServer.get_output_latency()
	var heard := roundi(at*1000)-shift
	# 켠 직후에는 지연만큼 음수가 된다. 지난 바퀴의 끝을 보여 주지 않고 첫 박에서 기다린다.
	if opening and heard<0:
		return 0
	var ms := posmod(heard,LOOP)
	# 믹싱 간격이나 기기 멈춤 때문에 조금 되돌아가는 값은 버려 그림이 뒤로 튀지 않게 한다.
	if posmod(lobby_ms-ms,LOOP) > 400:
		lobby_ms = ms
	return lobby_ms

func effect(name: String, db := 0.0) -> int:
	last = name
	if not fx.playing:
		fx.play()
	return fx.get_stream_playback().play_stream(sample(name),0,db)

# 리믹스처럼 음마다 방송이 다르면 그 음의 방송을, 아니면 지금 방송을 따른다.
func sample(name: String, channel := -1) -> AudioStream:
	var park := at_park if channel<0 else channel==Track.OFFICE
	return PARK[name] if park and PARK.has(name) else FX[name]

func release() -> void:
	if pull >= 0 and fx.playing:
		fx.get_stream_playback().stop_stream(pull)
	pull = -1

func note_pitch(order: int) -> float:
	return music.pitch_scale * pow(2.0, tune[order]/12.0)

# 연습이나 되감기 후에도 채보에서 같은 자리는 같은 음절이다.
func response_note(order: int, channel := -1) -> AudioStream:
	if channel>=0 and channel<Catalog.REGULAR:
		return all_notes[channel]
	if pudding_sings:
		return PUDDING_VOICES[order%PUDDING_VOICES.size()]
	return note_sound

# 시범과 같은 강약. 제작실은 방마다 정해 둔 키와 버튼의 크기를 유지한다.
func accent_db(note: Dictionary) -> float:
	return -2.5 if scene < Catalog.CHANNELS and note.offbeat else 0.0

# 피버와 슈퍼 피버의 정확한 끝박. 연타 중간, 피니시, 제작실은 비운다.
func audience_on(note: Dictionary, combo: int) -> bool:
	return scene < Catalog.CHANNELS and combo >= 15 and note.phrase_end and not note.get("finish",false)

func strike(note: Dictionary, exact: bool, combo: int) -> void:
	release()
	if not fx.playing:
		fx.play()
	var voice = fx.get_stream_playback()
	var ch: int = note.get("ch", -1)
	var accent := accent_db(note)
	var finish: bool = note.get("finish",false)
	var pitch := note_pitch(note.order)
	var desk: Dictionary = DESKS.get(ch if ch>=0 else scene,{})
	var h_snd: AudioStream = all_hits[ch] if ch >= 0 and ch < Catalog.REGULAR else hit_sound
	var n_snd := response_note(note.order,ch)
	if not desk.is_empty():
		h_snd = desk.more[note.order%desk.more.size()] if desk.has("more") and note.kind=="tap" else desk.hit
		n_snd = desk.get("note",n_snd)
	if note.kind=="up" and not desk.is_empty():
		last = "pop"
		voice.play_stream(desk.lift)
	elif note.kind=="up":
		effect("pop",accent)
	else:
		last = "hit"
		voice.play_stream(h_snd,0,accent+(3.0 if finish else 0.0))
	key_up = desk.ups[note.order%desk.ups.size()] if desk.has("ups") and note.kind=="tap" else null
	key_at = Time.get_ticks_msec()
	if auto_lift:
		lift_key()
	# 긴 삐는 첫소리부터 이어지므로 짧은 삐를 겹치지 않는다.
	if not desk.has("bare") and (note.kind!="down" or not desk.has("sing")):
		voice.play_stream(n_snd,0,accent+(0.0 if exact else -4.0)+desk.get("dry",0.0),pitch)
	# 푸딩은 정타에도 숟가락 접점과 탱·글만 낸다.
	if exact and not pudding_sings and not desk.has("dry") and not desk.has("bare"):
		var track: int = ch if ch >= 0 else scene
		var base: int = BASE[track] if desk.is_empty() else 74
		var sparkle := pitch * pow(2.0,(base-72)/12.0)
		# 칼과 떡메의 접점 위에서는 정타 반짝임을 뒤로 뺀다.
		var shine_db := -12.0 if track in [Track.GIMBAP, Track.MOCHI] else 0.0
		voice.play_stream(FX.shine,0,accent+shine_db+(0.0 if note.phrase_end else -5.0),sparkle)
	if finish:
		voice.play_stream(sample("finish",ch))
	elif exact and audience_on(note,combo):
		voice.play_stream(sample("audience",ch),0,0.0 if combo>=25 else -5.0)
	if note.kind=="down":
		if desk.is_empty():
			pull = voice.play_stream(hold_sound,0,0.0,music.pitch_scale*note.bpm/120.0)
		else:
			pull = voice.play_stream(FX[desk.hold],0,0.0,pitch if desk.has("sing") else 1.0)

# 손을 떼면 키가 올라오며 '각' 한다. 너무 빨리 떼어도 '도'와 뭉개지지 않게 KEY_GAP은 띄운다.
func lift_key() -> void:
	if key_up and fx.playing:
		fx.get_stream_playback().play_stream(key_up,clampf((Time.get_ticks_msec()-key_at)/1000.0,0.0,KEY_GAP))
	key_up = null

# 새로 정해진 판정을 들려준다. 화면이 밀려 같은 판정이 몰리면 마지막 하나만 낸다.
func hear(events: Array[Dictionary], combo := 0) -> void:
	for i in events.size():
		var event := events[i]
		# 앞선 탭을 놓쳤다는 판정이 새로 시작한 꾹 소리를 끊지 않게, 떼는 박에서만 멈춘다.
		if event.what=="cancel" or event.what=="miss" and event.note.kind=="up":
			release()
		# 같은 실수의 두 번째 판정은 소리를 내지 않는다. 꾹 해제는 위에서 먼저 처리한다.
		if event.get("same",false):
			continue
		if i+1<events.size() and events[i+1].what==event.what and not events[i+1].get("same",false):
			continue
		match event.what:
			"hit": strike(event.note,event.why=="exact",combo)
			"miss": fail(event)
			"extra": effect("oops")

# 제작실에서는 방에 맞는 소리로 놓친 것을 알린다. 모두 miss처럼 0.2초 안에 끝난다.
func fail(event: Dictionary) -> void:
	var desk: Dictionary = DESKS.get(event.note.get("ch",scene),{})
	if desk.is_empty():
		last = "miss"
		if not fx.playing:
			fx.play()
		fx.get_stream_playback().play_stream(sample("miss",event.note.get("ch",-1)))
		return
	effect(desk.fail)
	last = "miss"

# 컷인 소리를 내고 그 길이(ms)를 돌려준다.
func cutin(name: String) -> int:
	if not fx.playing:
		fx.play()
	fx.get_stream_playback().play_stream(CUTINS[name],0,-3.0)
	return roundi(CUTINS[name].get_length()*1000)

func ending(name: String) -> void:
	last = name
	jingle.stream = PARK_JINGLES[name] if at_park and PARK_JINGLES.has(name) else JINGLES[name]
	jingle.play()
