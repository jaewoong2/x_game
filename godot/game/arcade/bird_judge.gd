extends "res://game/arcade/judge.gd"

# 플라이 버드. 음마다 위(0) 아니면 아래(1)로 한 칸 움직인다. 높이는 채보가 정하고 그림은 읽기만 한다.
# 놓쳐도 기둥에 부딪힌 뒤 다음 높이로 밀려나므로 실수 하나가 다음 음까지 이어지지 않는다.
enum { UP, DOWN }
const LEVELS := 5
const MIDDLE := 2
const FEVER := 20
# 리믹스에서도 판정과 콤보는 하나로 두고 비행 경로만 구간별로 나눈다.
var paths := {}
var solo_flight := false

func _init(data: Dictionary, automatic := false, flight := true) -> void:
	super(data,automatic)
	if not flight:
		return
	solo_flight = games.is_empty()
	var level := MIDDLE
	for n in notes:
		if not games.is_empty():
			if games[n.group]!="bird":
				continue
			if not paths.has(n.group):
				var path: Array[Dictionary] = []
				paths[n.group] = path
				level = MIDDLE
			paths[n.group].append(n)
		n.from = level
		level += 1 if n.lane==UP else -1
		n.level = level
		n.gone = -1        # 놓치거나 반대로 눌러 부딪힌 시각
		n.flip = false

# 방향 둘은 키캡의 레인과 달라 반대 방향을 따로 안내한다.
func keys(group: int) -> bool:
	return not games.is_empty() and super(group)

func fever_combo(note: Dictionary) -> int:
	return FEVER if note.has("level") else super(note)

func drop(note: Dictionary, why: String, ms: int) -> Dictionary:
	if note.has("level"):
		note.gone = ms
	return super(note,why,ms)

func press(ms: int, lane: int, id: int) -> Array[Dictionary]:
	if not solo_flight and not paths.has(group_of(ms)):
		return super(ms,lane,id)
	var events := advance(ms)
	if watch or lives==0 or ms>=ending:
		return events
	for i in range(maxi(0,next-1),notes.size()):
		var n := notes[i]
		if n.at>ms+window_ms:
			break
		if absi(n.at-ms)>window_ms or n.hit>=0:
			continue
		if n.flip:
			return events      # 반대로 누른 뒤 급히 고쳐 누른 것은 또 벌하지 않는다.
		if n.missed:
			continue
		if n.lane!=lane:
			n.flip = true
			events.append(drop(n,"up" if n.lane==UP else "down",ms))
			return events
		break
	events.append_array(super(ms,lane,id))
	return events

func rewind(ms: int) -> void:
	super(ms)
	for n in notes:
		if n.at>=ms and n.has("level"):
			n.gone = -1
			n.flip = false
