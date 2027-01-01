extends RefCounted

# 오락실 리듬게임과 리믹스의 판정. 정규 방송의 round.gd와 같은 범위를 쓰되 레일이 여럿이고 '치면 안 되는 것'이 있다.
# 시각은 모두 음원 처음부터의 ms이고 clock_controller의 시계 하나만 받는다.
const EXACT := 55
const WINDOW := 120
const LIVES := 5
const KEYS_FEVER := 30
const BURGER_FEVER := 15
# 꾹은 끝까지 누르고 있으면 성공이고, 끝나기 전 이만큼은 먼저 떼도 된다. 짧은 꾹은 길이의 일부까지만 봐준다.
const EASE := 250
const EASE_PART := 0.4
const NEAR := 180   # 이 안에서 빗나간 탭은 그 박을 치려던 것으로 보고 따로 빼지 않는다.

var exact_ms := EXACT
var window_ms := WINDOW
var near_ms := NEAR
var notes: Array[Dictionary] = []
var groups: Array = []
var lanes := 1
var watch := false
var games: Array = []    # 리믹스에서만 구간마다 게임이 바뀐다.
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
var lives := LIVES
var hurt_at := -9999
var fell_group := 0      # 마지막으로 목숨을 잃은 묶음
var healed_at := -9999
var lesson := false
var last_fever := -1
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
	games = chart.get("games",[])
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

func use_pro() -> void:
	var profile := Difficulty.profile(Difficulty.Tier.PRO)
	exact_ms = profile.exact
	window_ms = profile.window
	near_ms = profile.near
	for n in notes:
		if n.kind=="hold":
			n.release_ms = n.until-window_ms

# 다음 묶음의 음이나 재료가 연습 끝에 미리 보이지 않도록 한다.
func practice_until(stop: int) -> void:
	lesson = true
	end = stop
	notes = notes.filter(func(n): return n.at<stop)
	total = 0
	for note in notes:
		if note.kind!="trap":
			total += 2 if note.kind=="hold" else 1

func rating() -> float:
	return snappedf(100.0*hits/maxi(1,total+extras.size()),0.1)

func crown() -> bool:
	return exact==total and extras.is_empty()

func holding() -> bool:
	return range(maxi(0,next-24),next).any(func(i): return notes[i].held!=-100)

# 같은 게임이 이어질 때만 다음 볼이나 빵을 앞 구간에 미리 그린다.
func continues(group: int) -> bool:
	return not lesson and group+1<groups.size() and (games.is_empty() or games[group]==games[group+1])

func keys(group: int) -> bool:
	return lanes>1 if games.is_empty() else games[group]=="keys"

func hurt(ms: int, group: int) -> void:
	if watch or lesson or lives==0:
		return
	hurt_at = ms
	fell_group = group
	lives -= 1

# 리믹스에서는 현재 무대의 피버 기준을 따른다.
func fever_combo(note: Dictionary) -> int:
	if not games.is_empty():
		match games[note.group]:
			"keys": return KEYS_FEVER
			"burger": return BURGER_FEVER
		return 0
	if lanes>=4:
		return KEYS_FEVER
	return BURGER_FEVER if lanes==1 and note.item!="" else 0

func cheer(note: Dictionary, ms: int) -> void:
	if combo!=fever_combo(note) or note.at<=last_fever or watch or lesson:
		return
	last_fever = note.at
	if lives>0 and lives<LIVES:
		lives += 1
		healed_at = ms

func group_of(ms: int) -> int:
	for i in groups.size():
		if ms<groups[i][1]:
			return i
	return groups.size()-1

func say(code: String, ms: int) -> void:
	says = code
	said_at = ms

# 이때부터는 손을 떼도 된다.
static func free_at(note: Dictionary) -> int:
	if note.has("release_ms"):
		return note.release_ms
	return note.until-mini(EASE,roundi((note.until-note.at)*EASE_PART))

func land(note: Dictionary, ms: int) -> Dictionary:
	note.hit = ms
	hits += 1
	combo += 1
	longest = maxi(longest,combo)
	cheer(note,ms)
	var off: int = ms-note.at
	var sharp := absi(off)<=exact_ms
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
	cheer(note,ms)
	say("full",ms)
	return {"what":"tail","why":"exact","note":note}

func drop(note: Dictionary, why: String, ms: int) -> Dictionary:
	note.missed = true
	note.held = -100
	combo = 0
	hurt(ms,note.group)
	say(why,ms)
	return {"what":"miss","why":why,"note":note}

# 판정 시간이 지난 음을 정리하고 새로 정해진 결과만 순서대로 돌려준다.
func advance(ms: int) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	var first := next     # 화면이 오래 멈췄다가 한꺼번에 와도 그사이의 꾹을 빠뜨리지 않는다.
	while next<notes.size():
		var n := notes[next]
		if n.at+(0 if watch else window_ms+1)>ms:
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
	if watch or lives==0 or ms>=ending:
		return events
	var best := {}
	var wrong := {}
	for i in range(maxi(0,next-lanes),notes.size()):
		var n := notes[i]
		if n.at>ms+window_ms:
			break
		if n.hit>=0 or n.missed or absi(n.at-ms)>window_ms:
			continue
		# 화음과 겹치는 판정 창에서 맞는 칸을 먼저 찾는다. 오답은 한 음만 소비한다.
		if n.lane!=lane:
			if wrong.is_empty() and n.kind!="trap" and (keys(n.group) or not games.is_empty() and games[n.group]=="backrooms"):
				wrong = n
			continue
		# 창이 겹치면 먼저 온 음부터 채운다. 가까운 음을 고르면 늦게 치는 사람이 앞 음을 건너뛰고 뒤 음까지 잃는다.
		best = n
		break
	if not best.is_empty():
		if best.kind=="trap":
			best.hit = ms
			combo = 0
			extras.append(ms)
			hurt(ms,best.group)
			say("trap",ms)
			events.append({"what":"trap","why":"","note":best})
		else:
			events.append(land(best,ms))
			if best.kind=="hold":
				best.held = id
		return events
	# 늦게 눌렀거나 손이 미끄러진 꾹은 다시 잡으면 남은 길이를 이어 간다.
	for i in range(maxi(0,next-24),next):
		var n := notes[i]
		if n.kind=="hold" and n.lane==lane and n.missed and n.held==-100 and n.tail<0 and ms<free_at(n):
			n.held = id
			events.append({"what":"grab","why":"","note":n})
			return events
	if not wrong.is_empty():
		events.append(drop(wrong,"wrong",ms))
		return events
	# 빈 박은 틀린 입력이 아니다. 살짝 빗나간 경우에만 시점을 안내한다.
	if not keys(group_of(ms)) and holding():
		return events
	var off := stray(ms,lane)
	if off:
		say("late" if off>0 else "soon",ms)
	events.append({"what":"idle","why":"","note":{}})
	return events

# 헛친 탭이 같은 칸의 가장 가까운 음보다 얼마나 늦었는지(+) 빨랐는지(-). 가까운 음이 없으면 0이다.
func stray(ms: int, lane: int) -> int:
	var best := 0
	for i in range(maxi(0,next-8),notes.size()):
		var n := notes[i]
		if n.at>ms+near_ms:
			break
		if n.kind=="trap" or n.lane!=lane or n.hit>=0 or ms-n.at>near_ms:
			continue
		if best==0 or absi(ms-n.at)<absi(best):
			best = ms-n.at
	return best

func release(ms: int, id: int) -> Array[Dictionary]:
	var events := advance(ms)
	for i in range(maxi(0,next-24),mini(notes.size(),next+lanes+2)):
		var n := notes[i]
		if n.kind=="hold" and n.held==id:
			if ms>=free_at(n):
				events.append(land_tail(n,ms))
			elif n.missed:
				n.held = -100   # 다시 잡았다가 또 놓은 것은 이미 센 실수다.
			else:
				events.append(drop(n,"early",ms))
	return events

# 묶음의 처음으로 되돌린다. 앞 묶음의 결과는 남긴다.
func rewind(ms: int) -> void:
	combo = 0
	longest = 0
	hits = 0
	exact = 0
	next = 0
	extras = extras.filter(func(at): return at<ms)
	# 멈췄다가 되감아도 남은 목숨과 이미 받은 피버는 유지한다.
	hurt_at = -9999
	healed_at = -9999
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
			exact += int(absi(n.hit-n.at)<=exact_ms)
			combo += 1
			longest = maxi(longest,combo)
		if n.missed:
			combo = 0
		if n.tail>=0:
			hits += 1
			exact += 1
			combo += 1
		longest = maxi(longest,combo)

# 그 묶음의 음을 하나도 놓치지 않고 헛치지도 않았는지.
func clean(group: int) -> bool:
	for n in notes:
		if n.group==group and (n.kind=="trap" and n.hit>=0 or n.kind!="trap" and (n.hit<0 or n.missed or n.kind=="hold" and n.tail<0)):
			return false
	return not extras.any(func(at): return at>=groups[group][0] and at<groups[group][1])
