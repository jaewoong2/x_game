extends Node

# 음악과 모든 효과음을 맡는다. 응답 멜로디는 음악에서 비어 있고, 맞힌 순간에 그 음을 채운다.
const FX := {
	"pop":preload("res://sound/pop.wav"), "stretch":preload("res://sound/stretch.wav"),
	"bleep":preload("res://sound/bleep.wav"),
	"shine":preload("res://sound/shine.wav"), "miss":preload("res://sound/miss.wav"),
	"oops":preload("res://sound/oops.wav"), "count":preload("res://sound/count.wav"),
	"cheer":preload("res://sound/cheer.wav"),
	"dial":preload("res://sound/dial.wav"), "static":preload("res://sound/static.wav")}
const VOICE := {
	"go":preload("res://sound/vo_go.wav"), "fever":preload("res://sound/vo_fever.wav"),
	"super":preload("res://sound/vo_super.wav"), "oops":preload("res://sound/vo_oops.wav"),
	"zap":preload("res://sound/zap.wav")}
const JINGLES := {"perfect":preload("res://sound/perfect.wav"), "win":preload("res://sound/win.wav"), "fine":preload("res://sound/fine.wav"), "lose":preload("res://sound/lose.wav")}
const LOOP := 32000   # 메뉴 음악 한 바퀴(ms)
var music := AudioStreamPlayer.new()
var lobby := AudioStreamPlayer.new()   # 메뉴 음악. 반주 하나와 방송별 멜로디 다섯을 함께 재생한다.
var lead := 0         # 지금 들리는 멜로디의 방송 번호
var lobby_ms := 0
var opening := false  # 첫 소리가 귀에 닿기 전이면 참
var fx := AudioStreamPlayer.new()
var cue_fx := AudioStreamPlayer.new()  # 보이스 큐와 채널 전환음. 판정 효과음(fx/last)과 분리한다.
var jingle := AudioStreamPlayer.new()
var tap := AudioStreamPlayer.new()
var tunes = JSON.parse_string(FileAccess.get_file_as_string("res://sound/tune.json"))
var remix_tune = JSON.parse_string(FileAccess.get_file_as_string("res://sound/tune_remix.json"))
var studio_tune = JSON.parse_string(FileAccess.get_file_as_string("res://sound/tune_studio.json"))
var all_hits: Array[AudioStream] = []
var all_notes: Array[AudioStream] = []
var hit_sound: AudioStream
var note_sound: AudioStream
var hold_sound: AudioStream = FX.stretch
var tune := []      # 이번 방송의 응답마다 채울 멜로디 높이
var pull := -1      # 재생 중인 꾹 소리
var spoken := ""    # 마지막 대사. 검사에서 읽는다.
var last := ""      # 마지막 효과음 이름. 검사에서 읽는다.

func _init():
	for node in [music,lobby,fx,cue_fx,jingle,tap]:
		add_child(node)
	fx.stream = AudioStreamPolyphonic.new()
	fx.stream.polyphony = 16
	cue_fx.stream = AudioStreamPolyphonic.new()
	cue_fx.stream.polyphony = 8
	for i in 5:
		all_hits.append(load("res://sound/hit%d.wav"%i))
		all_notes.append(load("res://sound/tune%d.wav"%i))
	tap.stream = preload("res://sound/button.wav")

func _ready():
	# 음악과 타격음이 겹치는 순간에도 소리가 찢어지지 않게 한다.
	if AudioServer.get_bus_effect_count(0)==0:
		var guard := AudioEffectHardLimiter.new()
		guard.ceiling_db = -1.0
		AudioServer.add_bus_effect(0,guard)

func setup(channel: int):
	stop()
	music.pitch_scale = 1.0
	hold_sound = FX.stretch
	if channel == 6:
		tune = studio_tune
		music.stream = load("res://sound/show6.mp3")
		hit_sound = load("res://sound/hit6.wav")
		note_sound = all_notes[4]
		hold_sound = FX.bleep
	elif channel == 5:
		tune = remix_tune
		music.stream = load("res://sound/show5.mp3")
		hit_sound = all_hits[0]
		note_sound = all_notes[0]
	else:
		tune = tunes[channel]
		music.stream = load("res://sound/show%d.mp3"%channel)
		hit_sound = all_hits[channel]
		note_sound = all_notes[channel]

func set_speed(rate: float):
	music.pitch_scale = rate

func start(ms: int):
	pull = -1
	fx.play()
	music.play(ms/1000.0)

# 박자 맞추기에서 쓰는 1초 간격 소리다. 본편과 지연이 같도록 음악과 같은 플레이어로 낸다.
func metronome():
	stop()
	var beat: AudioStreamWAV = load("res://sound/beat.wav")
	beat.loop_mode = AudioStreamWAV.LOOP_FORWARD
	beat.loop_begin = beat.mix_rate
	beat.loop_end = 2*beat.mix_rate
	music.stream = beat
	start(0)

func stop():
	hush()
	lobby.stop()

func hush():
	pull = -1
	for node in [music,fx,cue_fx,jingle]:
		node.stop()

func cue(name: String, db := 0.0):
	if not VOICE.has(name):
		return
	spoken = name
	if not cue_fx.playing:
		cue_fx.play()
	cue_fx.get_stream_playback().play_stream(VOICE[name],0,db)

# 반주 위에 낼 소리의 칸. 0~4는 방송별 멜로디, 5는 타이틀의 숟가락이다.
func part_on() -> int:
	return 5 if lead<0 else lead

# 메뉴 음악을 켠다. 이미 나오고 있으면 끊지 않고 멜로디 악기만 그 방송 것으로 바꾼다. -1이면 타이틀이다.
func menu(channel: int):
	hush()
	lead = channel
	if lobby.playing:
		return
	if not lobby.stream:
		lobby.stream = AudioStreamSynchronized.new()
		lobby.stream.stream_count = 7
		for i in 6:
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
		lobby.stream.set_sync_stream(6,spoon)
	for i in 6:
		lobby.stream.set_sync_stream_volume(i+1,0.0 if i==part_on() else -60.0)
	lobby_ms = 0
	opening = true
	lobby.play()

func _process(delta):
	if not lobby.playing:
		return
	if lobby.get_playback_position()>1:
		opening = false
	# 멜로디를 0.2초에 걸쳐 바꿔 끼워 튀는 소리를 막는다.
	for i in 6:
		var now: float = db_to_linear(lobby.stream.get_sync_stream_volume(i+1))
		var goal := 1.0 if i==part_on() else 0.001
		if not is_equal_approx(now,goal):
			lobby.stream.set_sync_stream_volume(i+1,linear_to_db(move_toward(now,goal,delta*5)))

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
	return fx.get_stream_playback().play_stream(FX[name],0,db)

func release():
	if pull >= 0 and fx.playing:
		fx.get_stream_playback().stop_stream(pull)
	pull = -1

# 정확하면 반짝임까지, 살짝 어긋나면 멜로디만 조금 작게 낸다. 타격음은 늘 같다.
func strike(note: Dictionary, exact: bool):
	release()
	if not fx.playing:
		fx.play()
	var voice = fx.get_stream_playback()
	var ch: int = note.get("ch", -1)
	var h_snd: AudioStream = all_hits[ch] if ch >= 0 else hit_sound
	var n_snd: AudioStream = all_notes[ch] if ch >= 0 else note_sound
	if note.kind=="up":
		effect("pop")
	else:
		last = "hit"
		voice.play_stream(h_snd)
	voice.play_stream(n_snd,0,0.0 if exact else -4.0,pow(2,tune[note.order]/12.0))
	if exact:
		voice.play_stream(FX.shine)
	if note.kind=="down":
		pull = voice.play_stream(hold_sound)

# 새로 정해진 판정을 들려준다. 화면이 밀려 같은 판정이 몰리면 마지막 하나만 낸다.
func hear(events: Array[Dictionary]):
	for i in events.size():
		var event := events[i]
		# 앞선 탭을 놓쳤다는 판정이 새로 시작한 꾹 소리를 끊지 않게, 떼는 박에서만 멈춘다.
		if event.what=="cancel" or event.what=="miss" and event.note.kind=="up":
			release()
		if i+1<events.size() and events[i+1].what==event.what:
			continue
		match event.what:
			"hit": strike(event.note,event.why=="exact")
			"miss": effect("miss")
			"extra": effect("oops")

func ending(name: String):
	last = name
	jingle.stream = JINGLES[name]
	jingle.play()
