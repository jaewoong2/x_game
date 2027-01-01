extends RefCounted

# 예고할 입력에서 거꾸로 센다. 시범과 앞쉼표도 실제 채보를 읽고, 판정에는 손대지 않는다.
const Round = preload("res://game/round.gd")
const Judge = preload("res://game/arcade/judge.gd")
const Claw = preload("res://game/arcade/claw_judge.gd")
const SAMPLES := {
	"press":preload("res://sound/calls/press.wav"), "lift":preload("res://sound/calls/lift.wav"),
	"rim":preload("res://sound/calls/rim.wav"),
	"one":preload("res://sound/calls/one.wav"), "two":preload("res://sound/calls/two.wav"),
	"ho":preload("res://sound/calls/ho.wav"), "ee":preload("res://sound/calls/ee.wav"),
	"ding":preload("res://sound/calls/ding.wav"), "ring":preload("res://sound/calls/ring.wav"),
	"whistle":preload("res://sound/calls/whistle.wav")}
const COUNT := ["one","two"]
const REPLY := ["ho","ee"]
const EVEN := ["ring","ding"]
const SYNCOPATED := ["ding","ring"]
const SWITCH := ["whistle"]
const BURST := ["rim","rim"]
const PRESS := ["press"]
const LIFT := ["lift"]
# 곡 기준 ms. 124% 속도에서 30fps 한 프레임은 약 41ms다.
const MAX_LATE := 50
const FINAL_SILENCE := 300

var events: Array[Dictionary] = []
var next := 0
var beat := 500.0
var last_end := -10000

func reset(interval: float) -> void:
	events.clear()
	next = 0
	beat = interval
	last_end = -10000

func broadcast(play: Round, start: int, preroll := 0) -> void:
	reset(play.beat_ms)
	if play.watch:
		return
	var previous := start-preroll-1
	var channel := -1
	for i in play.phrases.size():
		var phrase: Array = play.phrases[i]
		if phrase.is_empty() or phrase[0].at<maxi(start,play.start) or phrase[0].at>=play.end:
			continue
		var first: Dictionary = phrase[0]
		var group := i/2
		var scene := int(first.get("ch",-1))
		var call := []
		if not play.continuous:
			# 1P와 2P는 HUD와 같은 구간 번호로 구분한다. 시범에는 절대 부르지 않는다.
			if not first.demo:
				call = COUNT if group%2==0 else REPLY
		elif previous<start:
			call = COUNT
		elif scene!=channel or (i%2==0 and group>0 and play.bar_steps[group]!=play.bar_steps[group-1]):
			call = SWITCH
		elif i%2==0 and group>0 and (play.patterns[group]!=play.patterns[group-1] or play.kinds[group]!=play.kinds[group-1]):
			call = SYNCOPATED if phrase.any(func(n): return n.offbeat) else EVEN
		for j in phrase.size():
			var n: Dictionary = phrase[j]
			var cue := call if j==0 else []
			if play.continuous:
				cue = action(phrase,j,previous,cue)
			if not cue.is_empty():
				add(cue,n.at,previous,n.at==play.finish_ms)
			previous = n.at
		channel = scene

# 마디 안쪽도 실제 타점으로 읽는다. 한 타에는 한 가지 신호만 붙인다.
func action(notes: Array, index: int, previous: int, planned: Array) -> Array:
	var n: Dictionary = notes[index]
	if planned==COUNT or planned==SWITCH:
		return planned
	if n.kind in ["down","hold"]:
		return PRESS
	if n.kind=="up":
		return LIFT
	var gap: int = n.at-previous
	var since: int = n.at-events[-1].target if not events.is_empty() else 0
	# 붙어 있는 탭 둘 이상은 첫 타 앞에서만 예고한다. 키캡 화음은 연타가 아니다.
	if gap>=beat-1 and since>=beat*2-1 and n.kind=="tap" and index+1<notes.size():
		var following: Dictionary = notes[index+1]
		var interval: int = following.at-n.at
		if following.kind=="tap" and interval>0 and interval<=beat*0.5+1:
			return BURST
	if not planned.is_empty():
		return planned
	# 매 두 박마다 쉬는 쉬운 곡도 같은 구령을 연달아 외치지 않는다.
	if gap>=beat*2-1 and since>=beat*8-1:
		return REPLY
	return []

func arcade(judge: Judge, start: int, maze: bool) -> void:
	reset(judge.beat)
	if judge.watch or (maze and start>=judge.start):
		return
	var previous := start-1
	var group := -1
	var last_pattern: Array[int] = []
	for i in range(judge.next,judge.notes.size()):
		var n := judge.notes[i]
		if n.at<start or n.at>=judge.end:
			continue
		if n.kind=="trap":
			previous = maxi(previous,n.at)
			continue
		if judge is Claw and not judge.rounds[n.group].is_empty():
			# 단독과 리믹스 모두 노크 시범 뒤 응답 반 박 전에 한 번만 분다.
			if n.at==judge.groups[n.group][0]+Claw.CALL:
				add(SWITCH,n.at,maxi(previous,n.at-roundi(beat)),false)
			group = n.group
			previous = maxi(previous,n.until)
			continue
		var call := []
		if n.group!=group:
			if maze:
				add(COUNT,n.at,previous,false)
				break # 이후 발걸음은 선택이다.
			var pattern := rhythm(judge,i)
			if group<0:
				call = COUNT
			elif not judge.games.is_empty() and judge.games[n.group]!=judge.games[group]:
				call = SWITCH
			elif pattern!=last_pattern:
				call = SYNCOPATED if pattern.any(func(slot): return slot%4!=0) else EVEN
			last_pattern = pattern
			group = n.group
		if n.at>previous:
			call = action(judge.notes,i,previous,call)
			if not call.is_empty():
				add(call,n.at,previous,false)
		previous = maxi(previous,n.until)

# 키캡은 16분음표 단위다. 같은 시각의 화음은 한 타로 세고 홀드는 떼는 박까지 읽는다.
func rhythm(judge: Judge, index: int) -> Array[int]:
	var pattern: Array[int] = []
	var group: int = judge.notes[index].group
	var start := int(judge.groups[group][0])
	for j in range(index,judge.notes.size()):
		var n := judge.notes[j]
		if n.group!=group or n.at>=judge.end:
			break
		if n.kind=="trap":
			continue
		var slot := roundi((n.at-start)*4.0/beat)
		if pattern.is_empty() or pattern[-1]!=slot:
			pattern.append(slot)
		if n.kind=="hold":
			pattern.append(-roundi((n.until-start)*4.0/beat))
	return pattern

func add(call: Array, target: int, previous: int, finish: bool) -> void:
	var room := target-previous
	# 충분히 쉬면 한 박씩, 짧은 쉼이나 바뀐 리듬은 반 박씩 센다.
	var step := beat*0.5
	if finish or ((call==COUNT or call==REPLY) and room>=2.4*beat):
		step = beat
	elif call==BURST or room<beat*0.8:
		step = beat*0.25  # 마지막 반 박까지 차 있으면 한 번만 짧게 울린다.
	# 박 위치의 반올림과 표본 길이의 올림 뒤에도 피니시 직전 정적을 지킨다.
	var limit := floori(step)-MAX_LATE-(FINAL_SILENCE+2 if finish else 6)
	if limit<=0:
		return
	for i in call.size():
		var at := target-roundi((call.size()-i)*step)
		if at<=previous+minf(80,beat*0.18):
			continue
		var name: String = call[i]
		var length: float = SAMPLES[name].get_length()*1000.0
		var rate := maxf(1.0,length/limit)
		if rate>3.2:
			continue
		var until := at+ceili(length/rate)
		events.append({"at":at,"until":until,"target":target,"name":name,"rate":rate})

# 대사, 컷인, 준비 클릭이 구령과 겹치지 않는지 확인한다.
func free_at(at: int, duration: int) -> bool:
	return at>=last_end and (next>=events.size() or at+duration<=events[next].at)

func advance(heard: int, sound) -> void:
	while next<events.size() and events[next].at<=heard:
		var event := events[next]
		next += 1
		# 멈칫한 프레임의 지난 구령을 몰아서 내지 않는다.
		if heard-event.at>MAX_LATE:
			continue
		last_end = heard+event.until-event.at+36
		sound.turn_call(SAMPLES[event.name],event.rate)
