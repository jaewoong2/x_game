extends RefCounted

const Cherry = preload("res://game/cherry.gd")
var cherry: Cherry
var continuous := false  # 같은 패턴을 두 번 모두 직접 친다.
const EXACT := 55
const WINDOW := 120
# 떼기는 누르기보다 어렵다. 범위를 넓히되 꾹 길이의 일부와 다음 박까지의 절반은 넘지 않는다.
const RELEASE := 1.5
const RELEASE_PART := 0.4
const NEAR := 180      # 판정을 살짝 벗어난 탭은 그 박을 치려던 것으로 본다
const LIVES := 5
const FEVER := 15
var short_take := false
var hearts := false    # 목숨이 다 되면 끝나는 판인지. 연습, 자동 보기, 앙코르는 끈다.
var photo_options: Array[String] = []
var healed_before_pause := false
var fell_at := -1      # 목숨이 다 된 시각
var continued := false # 코인으로 이어 한 판인지
var exact_ms := EXACT
var window_ms := WINDOW
var near_ms := NEAR
var soft_release := true   # 떼기를 너그럽게 본다. 프로 PD만 끈다.
var allow_guide := true
var adaptive_cover := true

const INTRO := 2000
const GROUP := 4000
const BEAT := 500
const STEP := 250
const ENDING := 58000   # 마지막 묶음이 끝나고 결말이 시작하는 시각
var patterns := PackedStringArray()
var kinds: Array[PackedStringArray] = []
var bpm := 120
var beat_ms := 500.0
var step_ms := 250.0
var group_ms := 4000.0
var intro_ms := 2000
var ending_ms := 58000
var bar_channels := PackedInt32Array()
var answer_channels := PackedInt32Array()
var bar_starts := PackedFloat64Array()
var bar_spans := PackedFloat64Array()
var bar_steps := PackedInt32Array()   # 한 차례(시범 또는 응답)의 반 박 수: 기본 8(4박), 앙코르 핑퐁 4(2박)
var is_remix := false
var is_studio := false
var practice := -1
var after_lessons := false
var lessons: Array[int] = []   # 시작 전 연습에만 채운다. 구간 연습과 시범은 별개다.
var start := 0
var end := 60000
var notes: Array[Dictionary] = []
var penalties: Array[int] = []
var watch: bool
var active := -1
var finger := -1
var feedback := ""      # 마지막 입력의 판정: exact, fast, slow, extra, early, timeout
var feedback_at := -1000
var finish_ms := -1     # 정규 방송·특집의 마지막 응답. 앞 300ms는 반주와 대사를 비운다.
var total := 0
# 판정 커서와 별개로 미리보기, 자동 보기의 출력 지연, 과거 시각 조회도 지원한다.
var bar_times := PackedInt32Array()
var note_times := PackedInt32Array()
var phrases: Array[Array] = []
# 화면과 무대가 같은 시각의 값을 공유한다. 다음 frame_at 호출까지 읽기 전용이다.
class Frame:
	var ms := -2147483648
	var group := -1
	var local := 0
	var responding := false
	var channel := 0
	var phrase: Array = []

var frame := Frame.new()
const EMPTY_PHRASE := []
var frame_first := 0
var summary := RoundResult.new()
var rewinds := 0
var first_hold := -1    # 직접 치는 첫 꾹의 시각
var next := 0           # 아직 결과를 알리지 않은 첫 동작

func _init(show: Dictionary, automatic := false, rehearsal := -1, cherry_mode := false, solo := false, profile := {}) -> void:
	# 혼자 할 때는 채널이나 도구가 바뀌어도 두 마디를 모두 직접 친다.
	is_studio = bool(show.get("studio", false))
	continuous = solo
	if cherry_mode:
		cherry = Cherry.new()
		show = show.get("cherry",show)
	watch = automatic
	bpm = int(show.get("bpm", 120))
	beat_ms = 60000.0 / bpm
	step_ms = beat_ms / 2.0
	group_ms = 16.0 * step_ms
	intro_ms = roundi(4.0 * beat_ms)
	if show.has("channels"):
		is_remix = true
		var answers: Dictionary = show.get("answers",{})
		for i in show.channels.size():
			bar_channels.append(int(show.channels[i]))
			answer_channels.append(int(answers.get(str(i),show.channels[i])))
	# 숫자는 반 박, 괄호 안의 두 숫자는 누르기와 떼기다. 앞의 '!'는 2박 핑퐁 앙코르 구간이다.
	var cursor := float(intro_ms)
	var chart: String = show.get("solo_patterns",show.patterns) if continuous else show.patterns
	for raw_group in chart.split(" "):
		var pingpong: bool = raw_group.begins_with("!")
		var group: String = raw_group.substr(1) if pingpong else raw_group
		var half_steps := 4 if pingpong else 8
		var span := 2.0 * half_steps * step_ms
		bar_starts.append(cursor)
		bar_times.append(roundi(cursor))
		bar_spans.append(span)
		bar_steps.append(half_steps)
		cursor += span
		var slots := ""
		var actions := PackedStringArray()
		var kind := "tap"
		for token in group:
			match token:
				"(":
					kind = "down"
				")":
					kind = "tap"
				_:
					slots += token
					actions.append(kind)
					if kind=="down":
						kind = "up"
		if cherry:
			var moves: String = Cherry.MOVES[patterns.size()]
			assert(moves.length()==slots.length())
			for i in slots.length():
				actions[i] = Cherry.KIND[moves[i]]
		patterns.append(slots)
		kinds.append(actions)
	ending_ms = roundi(cursor)
	end = roundi(ending_ms + 4.0 * beat_ms)
	# 연습도 원곡과 같은 절대 시각을 쓴다. 다른 구간은 판정과 통계에서 제외한다.
	if not watch and rehearsal >= 0 and rehearsal < patterns.size():
		practice = rehearsal
		start = roundi(bar_starts[practice])
		end = roundi(bar_starts[practice] + bar_spans[practice])
	var spec := Note.new()
	var played := 0
	for bar in patterns.size():
		phrases.append([])
		phrases.append([])
		var first := played
		played += group_total(bar)
		if practice >= 0 and bar != practice:
			continue
		var bar_ch := bar_channels[bar] if is_remix and bar < bar_channels.size() else -1
		var b_start: float = bar_starts[bar]
		var b_span: float = bar_spans[bar]
		for demo in [true, false]:
			for j in patterns[bar].length():
				var at: int = roundi(b_start + (0.0 if demo else b_span * 0.5) + int(patterns[bar][j]) * step_ms)
				spec.at = at
				spec.demo = demo and not continuous
				spec.kind = kinds[bar][j]
				spec.order = first+j + (patterns[bar].length() if continuous and not demo else 0)
				spec.side = spec.order%2 if continuous else j%2
				spec.offbeat = int(patterns[bar][j])%2==1
				spec.phrase_end = j+1==patterns[bar].length()
				var note := spec.snapshot(watch,bpm)
				if bar_ch >= 0:
					note.ch = bar_ch if demo else answer_channels[bar]
				notes.append(note)
				note_times.append(at)
				phrases[2*bar + int(not demo)].append(note)
				if not spec.demo:
					total += 1
					if first_hold<0 and spec.kind=="down":
						first_hold = at
	# 앞 구간을 따로 연습할 때는 그 구간의 마지막 박을 피니시로 만들지 않는다.
	if not notes.is_empty() and bar_steps[-1] == 4 and practice in [-1,patterns.size()-1]:
		finish_ms = notes[-1].at
		notes[-1].finish = true
	apply_profile(profile)

# 실제로 고른 채보에서 첫 박과 다른 리듬 하나를 고른다. 꾹이 새로 나오면 먼저 익힌다.
func opening_lessons() -> Array[int]:
	if short_take:
		return [practice]
	if cherry:
		return [0,1,2]
	var change := -1
	for i in range(1,patterns.size()):
		if "down" in kinds[i] and "down" not in kinds[0]:
			return [0,i]
		if change<0 and (patterns[i]!=patterns[0] or kinds[i]!=kinds[0]):
			change = i
	if change>=0:
		return [0,change]
	return [0]

func apply_profile(profile: Dictionary) -> void:
	exact_ms = profile.get("exact",EXACT)
	window_ms = profile.get("window",WINDOW)
	near_ms = profile.get("near",NEAR)
	soft_release = profile.get("soft_release",true)
	allow_guide = profile.get("allow_guide",true)
	adaptive_cover = profile.get("adaptive_cover",true)
	summary.change_at = -1
	# 앙코르는 음높이 번호와 구간 번호를 보존하고 이번에 칠 응답만 집계한다.
	if profile.has("start_bar"):
		start = bar_times[profile.start_bar]
		total = 0
		for group in range(profile.start_bar,patterns.size()):
			total += group_total(group)
		penalties.clear()
	# 시범은 제외한다. 두 이웃 중 더 좁은 간격을 쓰며 128 BPM의 겹침은 그대로 둔다.
	var previous := -1
	for i in notes.size():
		var note := notes[i]
		note.window_ms = window_ms
		note.exact_ms = exact_ms
		if note.demo or note.at<start:
			continue
		if previous>=0:
			var gap_ms: int = note.at-notes[previous].at
			if gap_ms<220 or window_ms>WINDOW and gap_ms<2*window_ms:
				# 넉넉히 받아 주는 범위는 이웃 박의 가운데까지만 쓴다.
				var cap := mini(window_ms,int(gap_ms*0.48) if gap_ms<220 else maxi(WINDOW,gap_ms/2))
				notes[previous].window_ms = mini(notes[previous].window_ms,cap)
				note.window_ms = cap
		previous = i
	if not soft_release:
		return
	for i in range(1,notes.size()):
		var note := notes[i]
		if note.kind!="up" or note.demo or note.at<start:
			continue
		var wide := minf(window_ms*RELEASE,(note.at-notes[i-1].at)*RELEASE_PART)
		if i+1<notes.size():
			wide = minf(wide,(notes[i+1].at-note.at)/2.0)
		note.window_ms = maxi(note.window_ms,roundi(wide))
		note.exact_ms = maxi(exact_ms,exact_ms*note.window_ms/window_ms)

func group_total(group: int) -> int:
	return patterns[group].length() * (2 if continuous else 1)

# 채보를 읽을 때만 쓰는 형식이다. 판정 중에는 같은 사전 한 개를 무대·소리·검사와 공유한다.
class Note:
	var at: int
	var demo: bool
	var kind := "tap"
	var order: int
	var side: int
	var offbeat: bool
	var phrase_end: bool

	func snapshot(watch: bool, bpm: int) -> Dictionary[String, Variant]:
		var note: Dictionary[String, Variant] = {
			"at":at, "demo":demo, "kind":kind, "side":side, "order":order,
			"offbeat":offbeat, "phrase_end":phrase_end, "hit":at if demo or watch else -1}
		if kind=="down":
			note.bpm = bpm
		return note

# 지금 몇 번째 묶음인지 구한다. 준비와 결말에서는 -1이다.
static func group_at(ms: int) -> int:
	return (ms-INTRO)/GROUP if ms>=INTRO and ms<ENDING else -1

static func responding(ms: int) -> bool:
	return group_at(ms)>=0 and (ms-INTRO)%GROUP>=GROUP/2

# 멈췄다가 이어 할 때 돌아갈 시범의 시작이다.
static func resume_point(ms: int) -> int:
	return 0 if ms<INTRO else INTRO+(mini(ms,ENDING)-INTRO)/GROUP*GROUP

# 가변 BPM·리믹스·2박 핑퐁 앙코르용 인스턴스 시계 도우미.
func frame_at(ms: int) -> Frame:
	if frame.ms == ms:
		return frame
	frame.ms = ms
	var g := frame.group
	if ms < intro_ms or ms >= ending_ms:
		frame.group = -1
		frame.responding = false
		frame.local = 0
		frame.phrase = EMPTY_PHRASE
		if not bar_channels.is_empty():
			frame.channel = bar_channels[0] if ms < intro_ms else answer_channels[-1]
		return frame
	if g < 0 or ms < bar_times[g] or (g+1 < bar_times.size() and ms >= bar_times[g+1]):
		g = bar_times.bsearch(ms, false)-1
		frame.group = g
	var turn := turn_at(g)
	frame.responding = continuous or ms >= turn
	frame.local = ms - (turn if ms >= turn else bar_times[g])
	# 마지막 반 박까지 직접 치면 그 타격 뒤에 다음 동작으로 바꾼다.
	var change: float = handoff_at(g) if continuous else turn-step_ms
	frame.phrase = phrases[2*g + int(ms >= change)]
	if not bar_channels.is_empty():
		frame.channel = answer_channels[g] if ms >= handoff_at(g) else bar_channels[g]
	return frame

func group_of(ms: int) -> int:
	return frame_at(ms).group

# 1초 이내의 반동, 실패, 김밥 조각만 남긴다. 긴 꾹의 시작도 함께 포함한다.
var cached_window_time := -99999

func window_start(ms: int) -> int:
	if ms != cached_window_time:
		cached_window_time = ms
		var cutoff := maxi(start,ms - 1000)
		frame_first = next
		if (next < notes.size() and note_times[next] < cutoff) or (next > 0 and note_times[next-1] > ms+1000):
			frame_first = note_times.bsearch(cutoff)
		else:
			while frame_first > 0 and note_times[frame_first-1] >= cutoff:
				frame_first -= 1
		if frame_first > 0 and frame_first < notes.size() and notes[frame_first].kind == "up":
			frame_first -= 1
	return frame_first

func turn_at(group: int) -> int:
	return roundi(bar_starts[group] + bar_spans[group] * 0.5)

func is_responding(ms: int) -> bool:
	return frame_at(ms).responding

func is_pingpong(ms: int) -> bool:
	var g := group_of(ms)
	return g >= 0 and bar_steps[g] == 4

func local_ms(ms: int) -> float:
	return frame_at(ms).local

# 마지막 반 박까지 시범이 있으면 그 타격을 보여 준 다음 두 타의 중간에 교대한다.
func handoff_at(g: int) -> int:
	var gap := step_ms*0.5 if int(patterns[g][-1])==bar_steps[g]-1 else step_ms
	return turn_at(g)-roundi(gap)

func channel_of(ms: int, fallback := 0) -> int:
	if not is_remix or bar_channels.is_empty():
		return fallback
	return frame_at(ms).channel

func resume_at(ms: int) -> int:
	if ms < intro_ms:
		return 0
	var g := group_of(mini(ms, ending_ms - 1))
	return roundi(bar_starts[maxi(0, g)])

# ms부터 length 동안 시범도 내 박자도 없으면 참이다. 다음 박 앞의 여유와, 내 박자라면 늦게 칠 시간까지 비운다.
func quiet(ms: int, length: int, skip_hits := false) -> bool:
	if continuous:
		length += roundi(beat_ms) - 60
	if active>=0 or ms+length>ending_ms:
		return false
	if is_remix and not is_studio:
		var g := group_of(ms)
		if g>=0 and bar_channels[g]!=answer_channels[g]:
			var change := handoff_at(g)
			if ms<change+160 and ms+length>change:
				return false
	if finish_ms >= 0 and ms < finish_ms and ms+length > finish_ms-300:
		return false
	for i in range(window_start(ms), notes.size()):
		var note := notes[i]
		if note.at >= ms+length+60:
			break
		if skip_hits and not note.demo and note.hit>=0 and note.hit<=ms:
			continue
		if note.at>ms-(40 if note.demo else note.window_ms) and note.at<ms+length+60:
			return false
	return true

# 잃은 원점수가 큰 구간부터 연습한다. 동점이면 먼저 나온 구간을 고른다.
func practice_target() -> int:
	var lost := PackedInt32Array()
	lost.resize(patterns.size())
	for n in notes:
		if fell_at>=0 and n.at>fell_at:
			break   # 목숨이 다 돼 치지 못한 구간은 추천하지 않는다.
		if not n.demo and n.at>=start:
			var g := clampi(group_of(n.at), 0, patterns.size() - 1)
			lost[g] += 5 if n.hit < 0 else (2 if absi(n.hit-n.at)>n.exact_ms else 0)
	for ms in penalties:
		var g := clampi(group_of(ms), 0, patterns.size() - 1)
		lost[g] += 2
	var target := -1
	for i in lost.size():
		if lost[i]>0 and (target<0 or lost[i]>lost[target]):
			target = i
	return target

# 아래 세 함수는 이번 호출에서 새로 정해진 판정만 순서대로 돌려준다. 소리는 이 목록만 읽는다.
# 노트 한 개에 실패 이벤트도 한 번만 보낸다. 빈 박의 탭은 시청률 집계와 타이밍 안내에만 쓴다.
func event(what: String, why := "", note: Variant = null) -> Dictionary[String, Variant]:
	return {"what":what,"why":why,"note":note}

func judge(code: String, t: int) -> void:
	summary.change_at = -1
	feedback = code
	feedback_at = t

# 판정 시간이 지난 동작을 정리한다. 같은 시각에 여러 번 불러도 한 번만 알린다.
func advance(t: int) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	if fell_at>=0:
		return events
	while next < notes.size() and t >= notes[next].at+(0 if watch else notes[next].window_ms+1):
		var note := notes[next]
		next += 1
		if note.demo:
			continue
		if watch:
			events.append(event("hit","exact",note))
		elif active == next-2 and active >= 0:
			active = -1
			if soft_release:
				# 오래 눌러도 실패가 아니다. 범위의 끝에서 저절로 떨어진 것으로 세고 '딱'만 주지 않는다.
				note.hit = note.at+note.window_ms
				note.exact = false
				judge("slow",note.hit)
				events.append(event("hit","slow",note))
				continue
			note.release_miss = "late"
			judge("timeout",t)
			events.append(event("miss","timeout",note))
		elif note.hit < 0 and not note.has("miss_at") and not (note.kind == "up" and notes[next-2].hit < 0):
			# 꾹을 처음부터 놓치면 떼는 박은 따로 알리지 않는다.
			events.append(event("miss","none",note))
	return events

# 지금 준비할 동작. 판정 창보다 미리 손을 댈 수 있다.
func upcoming(t: int) -> Dictionary:
	for i in range(note_times.bsearch(t-window_ms),notes.size()):
		var n := notes[i]
		if n.get("miss_at",t+1)>t and n.at+n.window_ms>=t and (n.hit<0 or n.hit>t or n.demo and n.hit==t):
			return n
	return {}

# 헛친 탭이 가장 가까운 박보다 얼마나 늦었는지(+) 빨랐는지(-). 가까운 박이 없으면 0이다.
func stray(t: int) -> int:
	var best := 0
	for i in range(note_times.bsearch(t-near_ms),notes.size()):
		var n := notes[i]
		if n.at>t+near_ms:
			break
		if n.demo or n.kind=="up" or n.has("miss_at") or n.hit>=0 and n.hit<t:
			continue
		if best==0 or absi(t-n.at)<absi(best):
			best = t-n.at
	return best

# 연속 플레이에서는 마디가 바뀌기 전에도 다음 동작을 예고한다.
func cherry_cue(t: int) -> Dictionary:
	var n := upcoming(t)
	if n.is_empty() or n.at-t>beat_ms*1.35 or (not continuous and n not in frame_at(t).phrase):
		return {}
	return n

func tap(t: int, id: int, up := false, move := "tap") -> Array[Dictionary]:
	var early := continuous and t>=start-window_ms and t<start and next<note_times.size() and note_times[next]==start
	if watch or fell_at>=0 or (t<start and not early) or t>=mini(end,ending_ms):
		return []
	var events := advance(t)
	# 한 입력으로 시간 초과와 새 타격이 한꺼번에 들어와도 마지막 목숨 뒤의 점수는 없다.
	if hearts and not events.is_empty() and live_result(t).lives==0:
		return events
	var index := -1
	if up:
		if active < 0 or finger != id:
			return events
		index = active + 1
		active = -1
	elif active < 0:
		# 응답 첫 박은 시범이 끝나기 전에 눌러도 맞을 수 있다. 판정 창이 겹치면 먼저 온 박부터 채운다.
		# 더 가까운 박을 고르면 계속 늦게 치는 사람이 박을 건너뛰어 두 번 틀린다.
		for i in range(window_start(t),notes.size()):
			var n := notes[i]
			if n.at > t+window_ms:
				break
			if n.at<start or n.demo or n.kind=="up" or n.hit>=0 or n.has("miss_at"):
				continue
			if absi(t-n.at)<=n.window_ms:
				if cherry and n.kind!=move:
					n.miss_at = t
					judge("wrong",t)
					events.append(event("miss","wrong",n))
					return events
				index = i
				break
		if index < 0 and t>=start and is_responding(t):
			penalties.append(t)
			if stray(t)!=0:
				judge("extra",t)
	if index < 0:
		return events
	var note := notes[index]
	var offset: int = t - note.at
	if absi(offset) > note.window_ms:
		note.miss_at = t
		note.release_miss = "early"
		judge("early",t)
		events.append(event("miss","early",note))
		return events
	note.hit = t
	if cherry and move=="flick" and id!=-2:
		note.launch = cherry.launch
	if note.kind == "down":
		active = index
		finger = id
	judge("exact" if absi(offset) <= note.exact_ms else ("fast" if offset < 0 else "slow"),t)
	note.exact = feedback=="exact"
	events.append(event("hit",feedback,note))
	return events

# 전화가 오는 등 기기가 터치를 끊으면 꾹 누르기를 놓는다.
func cancel(t: int, id: int) -> Array[Dictionary]:
	var events := advance(t)
	if active >= 0 and finger == id:
		active = -1
		events.append(event("cancel"))
	return events

# 구간을 다시 칠 때 점수만 되감는다. 이미 지급한 피버까지 다시 세지 않는다.
func pause_at(start_ms: int, now: int) -> void:
	if hearts:
		var current := live_result(now)
		healed_before_pause = healed_before_pause or current.healed>=0
		summary.saved_lives = current.lives
		summary.saved_hurt = current.hurt if current.hurt<start_ms else -10000
		summary.resume_ms = start_ms
		summary.reward_after = maxi(summary.reward_after,summary.reward_note)
	rewind(start_ms)

# 마지막 목숨을 잃은 음의 구간. 판정은 음보다 늦게 정해지므로 fell_at만 보면 다음 구간일 수 있다.
func fell_group() -> int:
	var at: int = live_result(fell_at).hurt
	for n in notes:
		if not n.demo and n.hit<0 and n.get("miss_at",n.at+n.window_ms+1)==at:
			return maxi(0,group_of(n.at))
	return maxi(0,group_of(mini(fell_at,ending_ms-1)))

# 목숨을 모두 채우고 그 구간부터 다시 친다. 앞 구간의 점수와 이미 받은 피버는 그대로 둔다.
func revive(start_ms: int) -> void:
	continued = true
	summary.saved_lives = LIVES
	summary.saved_hurt = -10000
	summary.resume_ms = start_ms
	summary.reward_after = maxi(summary.reward_after,summary.reward_note)
	rewind(start_ms)

func rewind(start: int) -> void:
	rewinds += 1
	fell_at = -1
	cached_window_time = -99999
	if cherry:
		cherry.reset()
	summary.change_at = -1
	next = 0
	while next < notes.size() and notes[next].at < start:
		next += 1
	if watch:
		return
	for note in notes:
		if not note.demo and note.at >= start:
			note.hit = -1
			note.erase("miss_at")
			note.erase("release_miss")
			note.erase("exact")
			note.erase("launch")
	while not penalties.is_empty() and penalties.back() >= start:
		penalties.pop_back()
	feedback_at = -1000
	active = -1

# 종료한 방송의 최종 판정만 읽는다. 놓친 박은 그래프에 자리를 남긴다.
func timing_report() -> Dictionary[String, Variant]:
	if watch:
		return {}
	var offsets: Array[Variant] = []
	var hits: Array[int] = []
	var presses: Array[int] = []
	var releases: Array[int] = []
	var early := 0
	var late := 0
	for note in notes:
		if note.demo or note.at<start:
			continue
		if fell_at>=0 and note.at>fell_at:
			break
		if note.hit < 0:
			offsets.append(null)
			continue
		var delta: int = note.hit - note.at
		offsets.append(delta)
		hits.append(delta)
		if note.kind == "up":
			releases.append(delta)
		else:
			presses.append(delta)
		if delta < -note.exact_ms:
			early += 1
		elif delta > note.exact_ms:
			late += 1
	return {"offsets":offsets, "median":median_ms(hits), "early":early, "late":late,
		"press":median_ms(presses), "release":median_ms(releases), "extras":penalties.size()}

func median_ms(values: Array[int]) -> Variant:
	if values.is_empty():
		return null
	values.sort()
	var mid := values.size() / 2
	return (values[mid] + values[(values.size()-1) / 2]) / 2.0

# 푸딩의 결말은 마지막 두 타와 그 구간의 헛탭만 본다. 되감아 지운 실수는 남지 않는다.
func cherry_landing() -> int:
	if notes[-1].hit<0 or notes[-2].hit<0:
		return 1
	return 2 if not penalties.is_empty() and penalties[-1]>=bar_times[-1] else 3

# 화면과 결과에서 같은 시각의 입력만 센다. 시범과 아직 오지 않은 자동 입력은 제외한다.
# 결과 화면과 외부 호출자는 값을 덧붙일 수 있는 독립된 사본을 받는다.
func result(t := -1) -> Dictionary[String, Variant]:
	return live_result(t).duplicate()

# 화면에서는 읽기만 한다. 자동 히트, 놓침 경계와 미래 입력도 다음 변경 시각에 포함한다.
func live_result(t: int) -> Dictionary[String, Variant]:
	if t < 0:
		t = end
	return summary.at(t,self)

# 매 프레임 같은 객체를 사용하고, 다음 판정 또는 되감기에서만 결과 사전을 교체한다.
class RoundResult:
	var cached: Dictionary[String, Variant] = {}
	var cached_from := -1
	var change_at := -1
	var penalty_count := 0
	var hits: int
	var exact: int
	var combo: int
	var longest: int
	var last: int
	var cheer: int
	var burst: int
	var fever: int
	var errors: int
	var broken: int
	var released: bool
	var tries: int
	var score: int
	var rating: float
	var saved_lives := LIVES
	var saved_hurt := -10000
	var resume_ms := 0
	var reward_after := -1
	var reward_note := -1
	var lives: int
	var hurt_at: int
	var healed_at: int

	func hurt(at: int) -> void:
		if lives>0:
			lives -= 1
			hurt_at = at

	func at(t: int, play) -> Dictionary[String, Variant]:
		var penalties: Array[int] = play.penalties
		if t >= cached_from and t < change_at and penalty_count == penalties.size():
			return cached
		cached_from = t
		change_at = play.end + 1
		var total: int = play.total
		var near_ms: int = play.near_ms
		penalty_count = penalties.size()
		hits = 0
		exact = 0
		combo = 0
		longest = 0
		last = -10000
		cheer = -10000
		burst = -10000
		fever = -10000
		broken = -10000
		released = false
		lives = saved_lives
		hurt_at = saved_hurt
		healed_at = -10000
		reward_note = -1
		# 일시정지 전 구간은 저장된 목숨에 이미 반영됐다.
		var safe: int = play.end if play.practice>=0 else resume_ms
		var held := true   # 떼는 박 앞의 누르기를 맞혔는지
		errors = penalties.bsearch(t, false)
		var stray := errors
		if stray < penalties.size():
			change_at = mini(change_at, penalties[stray])
		var unmatched := 0
		for n in play.notes:
			if n.demo or n.at<play.start:
				continue
			var landed: bool = n.hit >= 0 and n.hit <= t
			# 오답과 조기 떼기는 입력 순간, 무입력은 허용 범위를 지난 첫 ms에 확정한다.
			var settled: int = n.hit if n.hit>=0 else n.get("miss_at",n.at+n.window_ms+1)
			if t < settled:
				change_at = mini(change_at, settled)
				continue
			var skipped: bool = n.kind=="up" and not held
			held = landed
			if not landed:
				if n.at>=safe and not skipped:
					hurt(settled)
				if combo>0:
					broken = settled
				combo = 0
				# 놓친 박 가까이에서 헛친 탭 하나는 그 박과 같은 실수로 센다.
				while unmatched < penalties.size() and penalties[unmatched] < n.at-near_ms:
					unmatched += 1
				if unmatched < penalties.size() and penalties[unmatched] <= mini(t, n.at+near_ms):
					unmatched += 1
					stray -= 1
				continue
			last = n.hit
			released = n.kind=="up"
			hits += 1
			if absi(last - n.at) <= n.exact_ms:
				exact += 1
			combo += 1
			longest = maxi(longest, combo)
			if combo % 5 == 0:
				cheer = last
			if combo % 10 == 0:
				burst = last
			if combo==FEVER and n.at>reward_after:
				# 하트가 가득 찬 채 지나간 피버도 되감은 뒤 다시 지급하지 않는다.
				reward_note = n.at
				if lives>0 and lives<LIVES:
					lives += 1
					healed_at = last
			if combo==FEVER or combo==25:
				fever = last
		# 시청률은 맞힌 비율이다. 어디서 틀려도 같은 만큼 깎이고, 콤보는 관객과 피버만 움직인다.
		# 헛친 만큼 나눌 수가 늘어 마구 누르면 낮아진다.
		tries = total + stray
		score = maxi(0, roundi((3 * hits + 2 * exact - 2 * errors) * 20.0 / total))
		rating = roundi(1000.0 * hits / tries) / 10.0
		cached = {"hits":hits, "exact":exact, "combo":combo, "longest":longest, "last":last,"released":released,
			"cheer":cheer,"burst":burst,"fever":fever,"broken":broken,"total":total,"tries":tries,
			"score":score,"rating":rating,"lives":lives,"hurt":hurt_at,"healed":healed_at}
		return cached

# 앞 구간에서 얻은 점수를 빼고 각 구간에서 실제로 맞힌 비율만 그린다.
func bar_stats() -> Dictionary[String, Variant]:
	var pts: Array[float] = []
	var peak_bar := -1
	var peak_combo := 0
	var combo := 0
	var hits := [0,0]
	var counts := [0,0]
	var landed := PackedInt32Array()
	landed.resize(patterns.size())
	for n in notes:
		if n.demo or n.at<start:
			continue
		var g := group_of(n.at)
		counts[g%2] += 1
		if n.hit < 0:
			combo = 0
			continue
		hits[g%2] += 1
		landed[g] += 1
		combo += 1
		# 구간 도중에 끊긴 최고 콤보도 기록한다.
		if combo > peak_combo:
			peak_combo = combo
			peak_bar = g
	for bar in patterns.size():
		pts.append(100.0 * landed[bar] / maxi(1,group_total(bar)))
	return {
		"points": pts,
		"peak_bar": peak_bar,
		"worst_bar": practice_target(),
		"p1_hits": hits[0],
		"p1_total": counts[0],
		"p2_hits": hits[1],
		"p2_total": counts[1]}
