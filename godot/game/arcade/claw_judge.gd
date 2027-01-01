extends "res://game/arcade/bird_judge.gd"

# 네 박을 듣고 다음 네 박에 대답한다. 마지막 박은 미끄러진 인형 전용이다.
const CALL := 2000
const ROUND_MS := 4000
const ROUNDS := 14
const RESCUE := 3500
const NAMES := ["CLAW_DOLL_CHICK","CLAW_DOLL_RABBIT","CLAW_DOLL_OCTOPUS","CLAW_DOLL_SEAL","CLAW_DOLL_PENGUIN"]
const EASY := ["024","04","024","024"]
const NORMAL := ["024","014","034","0234","0124"]
const HARD := ["0134","0124","01234","0234","014","034"]
const ROOTS := [72,69,65,67,72,69,65,67,69,64,65,67,65,72]
enum State { WAIT, SLIP, GOT, SAVED, LOST }
var rounds: Array[Dictionary] = []
var pending := 0

static func chart() -> Dictionary:
	var groups := []
	for g in ROUNDS:
		var at := CALL+g*ROUND_MS
		groups.append([at,at+ROUND_MS])
	return {"bpm":120,"start":CALL,"ending":groups[-1][1],"end":groups[-1][1]+CALL,
		"base":72,"groups":groups}

static func arrange(data: Dictionary, level: int, rng: RandomNumberGenerator, choices: Array[int], recent: Array) -> void:
	data.notes = []
	data.dolls = []
	data.spots = []
	for g in ROUNDS:
		var options := range(12)
		for run in recent:
			if run.size()==ROUNDS:
				options.erase(run[g])
		var pick: int = options[rng.randi_range(0,options.size()-1)]
		choices.append(pick)
		var last := g==ROUNDS-1
		var doll := 4 if last else 0 if g==0 else 3 if g==5 else pick%4
		var duet := last and level>0
		var pool: Array = EASY if level==0 or g<3 else NORMAL if level==1 else HARD
		var pattern: String = pool[pick%pool.size()]
		if g==0 or last:
			pattern = "01234" if last and level==2 else "024"
		elif doll==3 and level>0 and g>=3:
			pattern = "H4"
		data.dolls.append(doll)
		data.spots.append(1 if last or g==0 else pick/4)
		for i in pattern.length():
			var hold := pattern[i]=="H"
			var at: int = data.groups[g][0]+CALL+(0 if hold else int(pattern[i])*250)
			var pitch: int = ROOTS[g]+[0,7,12,7,12][i]
			data.notes.append({"t":at,"g":g,"l":i%2 if duet else 0,"p":pitch,
				"k":"hold" if hold else "tap","e":at+500 if hold else at,"smash":i==pattern.length()-1})
	data.duet = level>0

func _init(data: Dictionary, automatic := false) -> void:
	# 리믹스에서는 비행과 집게가 같은 판정, 목숨, 콤보를 쓴다.
	var relay := data.has("games")
	super(data,automatic,relay)
	for g in groups.size():
		if relay and games[g]!="claw":
			rounds.append({})
			continue
		rounds.append({"doll":0 if relay else data.dolls[g],"spot":1 if relay else data.spots[g],
			"duet":not relay and data.duet and g==ROUNDS-1,
			"notes":[],"state":State.WAIT,"at":-1,"rescue":groups[g][0]+RESCUE})
	for n in notes:
		var r := rounds[n.group]
		if r.is_empty():
			continue
		r.notes.append(n)
		if relay and n.lane==1:
			r.duet = true
			r.doll = 4

func fever_combo(note: Dictionary) -> int:
	return super(note) if rounds[note.group].is_empty() else 12

# 한 번 놓친 인형에는 한 번만 구출 기회를 준다. 하트는 실제로 떨어질 때 깎는다.
func drop(note: Dictionary, why: String, ms: int) -> Dictionary:
	if rounds[note.group].is_empty():
		return super(note,why,ms)
	note.missed = true
	note.held = -100
	combo = 0
	say(why,ms)
	return {"what":"miss","why":why,"note":note}

func resolve(r: Dictionary, state: State, ms: int) -> Dictionary:
	r.state = state
	r.at = ms
	pending += 1
	if state==State.LOST:
		hurt(ms,r.notes.back().group)
	elif state==State.SAVED:
		say("saved",ms)
	return {"what":"lost" if state==State.LOST else "prize","note":r.notes.back(),"why":""}

func advance(ms: int) -> Array[Dictionary]:
	var events := super(ms)
	while pending<rounds.size() and (not lesson or pending==0) and (watch or lives>0):
		var r := rounds[pending]
		if r.is_empty():
			pending += 1
			continue
		var last: Dictionary = r.notes.back()
		if ms<last.at or (last.hit<0 and not last.missed):
			break
		if r.state==State.WAIT:
			var mistakes := 0
			for n in r.notes:
				mistakes += int(n.missed or n.hit<0 or (n.kind=="hold" and n.tail<0))
			if mistakes!=1:
				events.append(resolve(r,State.GOT if mistakes==0 else State.LOST,ms))
				continue
			r.state = State.SLIP
			events.append({"what":"slip","note":last,"why":""})
		if ms<=r.rescue+window_ms:
			break
		events.append(resolve(r,State.LOST,ms))
	return events

func press(ms: int, lane: int, id: int) -> Array[Dictionary]:
	var r := rounds[group_of(ms)]
	if r.is_empty():
		return super(ms,lane,id)
	var events := advance(ms)
	if watch or ms>=ending or lives==0:
		return events
	if r.state==State.SLIP and absi(r.rescue-ms)<=window_ms:
		events.append(resolve(r,State.SAVED,ms))
		return events
	if r.duet:
		for n in r.notes:
			if n.hit<0 and not n.missed and absi(n.at-ms)<=window_ms and n.lane!=lane:
				events.append(drop(n,"wrong",ms))
				return events
	events.append_array(super(ms,lane if r.duet else 0,id))
	# 마지막 타를 누른 프레임에 인형을 잡거나 구출 고리를 띄운다.
	if r.notes.back().hit==ms:
		events.append_array(advance(ms))
	return events

func rewind(ms: int) -> void:
	super(ms)
	pending = 0
	for g in rounds.size():
		if groups[g][0]<ms:
			pending += 1
		elif not rounds[g].is_empty():
			rounds[g].state = State.WAIT
			rounds[g].at = -1

func double_catch() -> bool:
	return rounds.any(func(r): return not r.is_empty() and r.doll==4 and r.state==State.GOT)

func prizes() -> Array[int]:
	var result: Array[int] = []
	for r in rounds:
		if not r.is_empty() and r.state in [State.GOT,State.SAVED]:
			result.append(r.doll)
	if double_catch():
		result.append(0)
	return result
