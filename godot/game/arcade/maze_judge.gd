extends "res://game/arcade/judge.gd"

# 한 박에 전진 또는 90도 회전. 출구에서 거꾸로 잰 거리를 시범과 진행률에 같이 쓴다.
const DIRS := [Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT]
enum { FORWARD, LEFT, RIGHT }
const TRAIL_COMBO := 4
const ROOMS := [
	["#########",
	 "#...T.###",
	 "#.###.###",
	 "#...#..E#",
	 "#.#.#####",
	 "#S#.....#",
	 "#########"],
	["###########",
	 "#E..#.....#",
	 "###.#.###.#",
	 "#.......#.#",
	 "#.#.###T#.#",
	 "#.#.....#.#",
	 "#.###.###.#",
	 "#...#....S#",
	 "###########"],
	["#############",
	 "#.....#....E#",
	 "#.###.#.#####",
	 "#...#.#.....#",
	 "#.#.#.#.#.#.#",
	 "#.#...#...#.#",
	 "#.#####.#.#.#",
	 "#.......#...#",
	 "#.###.#.###.#",
	 "#S..#.T.#...#",
	 "#############"]
]
var rooms: Array = ROOMS
var facing := 0
var steps := 0
var turns := 0
var room := 0
var cell := Vector2i.ZERO
var door := Vector2i.ZERO
var distance := {}
var trail := {}
var length := 0
var closest := 0
var lane_used := -1
var moved_at := -9999
var breaths := PackedInt32Array()
var door_beat := -9999
var passed_at := -1
var escaped := false
var tape := Vector2i.ZERO
var tape_distance := {}
var tapes: Array[int] = []
var picked_at := -9999

func _init(data: Dictionary, automatic := false) -> void:
	rooms = data.get("rooms",ROOMS)
	breaths = PackedInt32Array(data.get("breaths",[]))
	var chart := data.duplicate()
	chart.lanes = 3
	chart.notes = []
	var interval: float = 60000.0/chart.bpm
	for i in roundi((chart.ending-chart.start)/interval):
		chart.notes.append({"t":roundi(chart.start+i*interval),"g":0,"p":62})
	super(chart,automatic)
	enter(0)

func enter(index: int) -> void:
	room = index
	lane_used = -1
	moved_at = -9999
	passed_at = -1
	var grid: Array = rooms[room]
	for y in grid.size():
		for x in grid[y].length():
			match grid[y][x]:
				"S": cell = Vector2i(x,y)
				"E": door = Vector2i(x,y)
				"T": tape = Vector2i(x,y)
	trail = {cell:true}
	distance = distances(door)
	tape_distance = distances(tape)
	facing = next_side(cell,distance)
	length = distance[cell]
	closest = length

func distances(target: Vector2i) -> Dictionary:
	var grid: Array = rooms[room]
	var costs := {target:0}
	var queue := [target]
	while not queue.is_empty():
		var here: Vector2i = queue.pop_front()
		for dir in DIRS:
			var dest: Vector2i = here+dir
			if grid[dest.y][dest.x]!="#" and not costs.has(dest):
				queue.append(dest)
				costs[dest] = costs[here]+1
	return costs

func next_side(at: Vector2i, costs: Dictionary) -> int:
	for i in DIRS.size():
		if costs.get(at+DIRS[i],INF)<costs[at]:
			return i
	return -1

func direction(to_tape := false) -> int:
	var side := next_side(cell,tape_distance if to_tape else distance)
	return [FORWARD,RIGHT,RIGHT,LEFT][posmod(side-facing,4)] if side>=0 else -1

func together() -> bool:
	return escaped and tapes.size()==rooms.size()

func waiting(ms: int) -> bool:
	return passed_at>=0 or ms<door_beat+2*beat-WINDOW

func advance(ms: int) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	while next<notes.size() and not escaped:
		if passed_at>=0 and ms>=passed_at+beat*0.55:
			enter(room+1)
		var n := notes[next]
		if ms<n.at+(0 if watch else WINDOW+1):
			break
		next += 1
		if watch and n.at>=door_beat+2*beat and (n.at not in breaths or n.at==door_beat+2*beat):
			events.append(move_one(n,direction(),n.at))
	return events

func press(ms: int, lane: int, _id: int) -> Array[Dictionary]:
	var events := advance(ms)
	if watch or escaped or waiting(ms) or lives==0 or lane<0 or lane>=lanes:
		return events
	if next>=notes.size() or ms<start-WINDOW:
		return events
	var n := notes[next]
	if n.hit>=0 or n.missed:
		return events
	if ms>=n.at-WINDOW:
		events.append(move_one(n,lane,ms))
	return events

func error_step(n: Dictionary, why: String, ms: int) -> Dictionary:
	extras.append(ms)
	combo = 0
	hurt(ms,n.group)
	say(why,ms)
	return {"what":"extra","why":why,"note":n}

func move_one(n: Dictionary, lane: int, ms: int) -> Dictionary:
	if lane==FORWARD:
		var dest: Vector2i = cell+DIRS[facing]
		if not distance.has(dest):
			n.missed = true
			return error_step(n,"wall",ms)
		cell = dest
		trail[cell] = true
		steps += 1
		if cell==tape and room not in tapes:
			tapes.append(room)
			picked_at = ms
			n.item = "tape"
	else:
		facing = posmod(facing+(-1 if lane==LEFT else 1),4)
		turns += 1
	lane_used = lane
	moved_at = ms
	closest = mini(closest,distance[cell])
	if cell==door:
		passed_at = ms
		door_beat = n.at
		escaped = room==rooms.size()-1
		if escaped:
			end = mini(end,ms+1200)
	n.lane = lane
	n.pitch = 74 if cell==door else [62,65,69][lane]
	if n.item=="tape":
		n.pitch = [77,81,86][room]
	return land(n,ms)

func rating() -> float:
	# 돌아다니며 점수를 쌓지 못하게 방마다 가장 가까이 간 곳만 센다.
	var progress := (room+1.0-float(closest)/length)/rooms.size()
	var bonus := 10.0+10.0*exact/maxi(1,hits+extras.size()) if escaped else 0.0
	return snappedf(80.0*progress+bonus,0.1)

func crown() -> bool:
	return escaped and exact==hits and extras.is_empty()
