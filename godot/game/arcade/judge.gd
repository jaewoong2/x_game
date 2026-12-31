extends RefCounted

# 오락실 리듬게임 세 편의 판정. 정규 방송의 round.gd와 같은 범위를 쓰되 레일이 여럿이고 '치면 안 되는 것'이 있다.
# 시각은 모두 음원 처음부터의 ms이고 clock_controller의 시계 하나만 받는다.
const EXACT := 55
const WINDOW := 120
const NEAR := 180   # 이 안에서 빗나간 탭은 그 박을 치려던 것으로 보고 따로 빼지 않는다.

var notes: Array[Dictionary] = []
var groups: Array = []
var lanes := 1
var watch := false
var strict := true    # 빈자리를 누르면 실수로 셀지. 키캡은 헛눌러도 봐준다.
var start := 0
var ending := 0
var end := 0
var beat := 500.0
var next := 0         # 아직 판정하지 않은 첫 음
var combo := 0
var longest := 0
var hits := 0
var exact := 0
var total := 0
var extras: Array[int] = []
var says := ""
var said_at := -9999

func _init(chart: Dictionary, automatic := false, level := -1) -> void:
	watch = automatic
	beat = 60000.0/chart.bpm
	start = int(chart.start)
	ending = int(chart.ending)
	end = int(chart.end)
	var set_: Dictionary = chart.levels[level] if level>=0 else chart
	lanes = int(set_.get("lanes",1))
	strict = lanes==1
	for raw in set_.notes:
		var kind: String = raw.get("k","tap")
		notes.append({"at":int(raw.t),"until":int(raw.get("e",raw.t)),"kind":kind,"lane":int(raw.get("l",0)),"group":int(raw.g),
			"pitch":int(raw.p),"sound":raw.get("s",""),"item":raw.get("i",""),"smash":raw.get("smash",false),
			"hit":-1,"tail":-1,"held":-100,"missed":false})
		if kind!="trap":
			total += 2 if kind=="hold" else 1
	if chart.has("groups"):
		groups = chart.groups
	else:
		# 네 마디를 한 묶음으로 본다. 멈췄다가 이어 할 때 돌아갈 자리다.
		var at := 0.0
		while at<ending:
			groups.append([roundi(at),roundi(at+16*beat)])
			at += 16*beat

func rating() -> float:
	return snappedf(100.0*hits/maxi(1,total+extras.size()),0.1)

func crown() -> bool:
	return exact==total and extras.is_empty()

func group_of(ms: int) -> int:
	for i in groups.size():
		if ms<groups[i][1]:
			return i
	return groups.size()-1

func say(code: String, ms: int) -> void:
	says = code
	said_at = ms

func land(note: Dictionary, ms: int) -> Dictionary:
	note.hit = ms
	hits += 1
	combo += 1
	longest = maxi(longest,combo)
	var off: int = ms-note.at
	var sharp := absi(off)<=EXACT
	exact += int(sharp)
	say("exact" if sharp else "fast" if off<0 else "slow",ms)
	return {"what":"hit","why":says,"note":note}

func land_tail(note: Dictionary, ms: int) -> Dictionary:
	note.tail = ms
	note.held = -100
	hits += 1
	exact += 1
	combo += 1
	longest = maxi(longest,combo)
	return {"what":"tail","why":"exact","note":note}

func drop(note: Dictionary, why: String, ms: int) -> Dictionary:
	note.missed = true
	note.held = -100
	combo = 0
	say(why,ms)
	return {"what":"miss","why":why,"note":note}

# 판정 시간이 지난 음을 정리하고 새로 정해진 결과만 순서대로 돌려준다.
func advance(ms: int) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	var first := next     # 화면이 오래 멈췄다가 한꺼번에 와도 그사이의 꾹을 빠뜨리지 않는다.
	while next<notes.size():
		var n := notes[next]
		if n.at+(0 if watch else WINDOW+1)>ms:
			break
		next += 1
		if n.kind=="trap":
			if n.hit<0:
				events.append({"what":"pass","why":"","note":n})
		elif watch and n.hit<0:
			var event := land(n,n.at)
			n.held = -9 if n.kind=="hold" else -100
			events.append(event)
		elif n.hit<0 and not n.missed:
			events.append(drop(n,"miss",ms))
	# 끝까지 누르고 있으면 떼는 때를 기다리지 않고 성공으로 센다.
	for i in range(maxi(0,first-24),mini(notes.size(),next+lanes)):
		var n := notes[i]
		if n.kind=="hold" and n.held!=-100 and ms>=n.until:
			events.append(land_tail(n,n.until))
	return events

func press(ms: int, lane: int, id: int) -> Array[Dictionary]:
	var events := advance(ms)
	if watch or ms>=ending:
		return events
	var best := {}
	for i in range(maxi(0,next-lanes),notes.size()):
		var n := notes[i]
		if n.at>ms+WINDOW:
			break
		if n.lane!=lane or n.hit>=0 or n.missed or absi(n.at-ms)>WINDOW:
			continue
		if best.is_empty() or absi(n.at-ms)<absi(best.at-ms):
			best = n
	if not best.is_empty():
		if best.kind=="trap":
			best.hit = ms
			combo = 0
			extras.append(ms)
			say("trap",ms)
			events.append({"what":"trap","why":"","note":best})
		else:
			events.append(land(best,ms))
			if best.kind=="hold":
				best.held = id
		return events
	if not strict or ms<start-beat:
		events.append({"what":"idle","why":"","note":{}})
		return events
	# 누르고 있는 동안 다른 손가락이 닿은 것은 세지 않는다.
	var close := false
	for i in range(maxi(0,next-2),notes.size()):
		var n := notes[i]
		if n.held!=-100:
			return events
		if n.at>ms+NEAR:
			break
		close = close or n.kind!="trap" and n.hit<0 and absi(n.at-ms)<=NEAR
	combo = 0
	if not close:
		extras.append(ms)
	say("fast" if close else "extra",ms)
	events.append({"what":"extra","why":says,"note":{}})
	return events

func release(ms: int, id: int) -> Array[Dictionary]:
	var events := advance(ms)
	for i in range(maxi(0,next-24),mini(notes.size(),next+lanes+2)):
		var n := notes[i]
		if n.kind=="hold" and n.held==id:
			events.append(land_tail(n,ms) if ms>=n.until-WINDOW else drop(n,"early",ms))
	return events

# 묶음의 처음으로 되돌린다. 앞 묶음의 결과는 남긴다.
func rewind(ms: int) -> void:
	combo = 0
	longest = 0
	hits = 0
	exact = 0
	next = 0
	extras = extras.filter(func(at): return at<ms)
	for n in notes:
		if n.at>=ms:
			n.hit = -1
			n.tail = -1
			n.held = -100
			n.missed = false
			continue
		next += 1
		if n.kind=="trap":
			combo = 0 if n.hit>=0 else combo
			continue
		if n.kind=="hold" and n.held!=-100:
			n.held = -100
			n.missed = true
		if n.hit>=0:
			hits += 1
			exact += int(absi(n.hit-n.at)<=EXACT)
			combo += 1
		if n.tail>=0:
			hits += 1
			exact += 1
			combo += 1
		if n.missed:
			combo = 0
		longest = maxi(longest,combo)

# 그 묶음의 음을 하나도 놓치지 않고 헛치지도 않았는지.
func clean(group: int) -> bool:
	for n in notes:
		if n.group==group and (n.kind=="trap" and n.hit>=0 or n.kind!="trap" and (n.hit<0 or n.missed or n.kind=="hold" and n.tail<0)):
			return false
	return not extras.any(func(at): return at>=groups[group][0] and at<groups[group][1])
