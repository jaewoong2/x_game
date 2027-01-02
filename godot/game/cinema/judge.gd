extends RefCounted

# All positions are logical board pixels. Only the original pointer owns a gesture.
const WINDOW := 155
const EXACT := 78
const DISTANCE := 34.0
const FREE := -100
const DEMO_SWIPE := 90
const AXES := {"L":Vector2.LEFT,"U":Vector2.UP,"R":Vector2.RIGHT}

var notes: Array
var phrases: Array
var beat: float
var end: int
var watch: bool
var index := 0
var finger := FREE
var ready := FREE
var forgive_until := 0
var contact := -1
var origin := Vector2.ZERO
var offset := Vector2.ZERO
var start_error := 0
var combo := 0
var longest := 0
var exact := 0
var hits := 0
var extras := 0
var last_ms := -9999
var last_index := -1
var message := ""
var success := false
var grades: Array[int] = []

func _init(chart: Dictionary, demo: bool) -> void:
	notes = chart.notes
	phrases = chart.get("phrases",[])
	beat = 60000.0/chart.bpm
	end = int(chart.end)
	watch = demo

func rating() -> float:
	return maxf(0.0,(hits*0.7+exact*0.3-extras*0.25)*100/notes.size())

func crown() -> bool:
	return exact==notes.size() and extras==0

func current() -> Dictionary:
	return notes[index] if index<notes.size() else {}

func clear_hand() -> void:
	finger = FREE
	ready = FREE
	offset = Vector2.ZERO

func settle(ms: int, grade: int, reason := "") -> void:
	last_index = index
	last_ms = ms
	success = grade>0
	message = reason
	if success:
		combo += 1
		longest = maxi(longest,combo)
		hits += 1
		exact += int(grade==2)
		if not reason:
			message = "ARCADE_SAY_EXACT" if grade==2 else "ARCADE_SAY_FAST" if start_error<0 else "ARCADE_SAY_SLOW"
	else:
		combo = 0
	grades.append(grade)
	index += 1
	clear_hand()

func demo_end(n: Dictionary) -> int:
	return int(n.at)+DEMO_SWIPE if n.kind in AXES else int(n.end)

func advance(ms: int) -> void:
	while index<notes.size():
		var n := current()
		var at := int(n.at)
		if watch:
			if ms<at:
				return
			var stop := demo_end(n)
			if ms<stop:
				finger = -2
				offset = AXES.get(n.kind,Vector2.ZERO)*DISTANCE*float(ms-at)/(stop-at)
				return
			settle(stop,2,"ARCADE_SAY_FULL" if n.kind=="H" else "")
		elif finger!=FREE:
			if n.kind=="H" and ms>=int(n.end):
				settle(int(n.end),2 if absi(start_error)<=EXACT else 1,"ARCADE_SAY_FULL")
				continue
			if ms<=int(n.end)+WINDOW:
				return
			settle(ms,0,"CINE_DRAG")
		elif ms>at+WINDOW:
			settle(ms,0,"ARCADE_SAY_MISS")
		else:
			return

func press(ms: int, id: int, pos: Vector2) -> void:
	if watch:
		return
	advance(ms)
	if finger!=FREE or ready!=FREE or index>=notes.size():
		return
	var n := current()
	# Overlapping half-beat windows always fill the earlier note first.
	if ms<int(n.at)-WINDOW:
		if n.kind in AXES:
			ready = id
			origin = pos
		elif ms>=maxi(forgive_until,int(notes[0].at)-WINDOW):
			extras += 1
			combo = 0
			success = false
			last_ms = ms
			message = "ARCADE_SAY_EXTRA"
		return
	start_error = ms-int(n.at)
	if n.kind=="P":
		settle(ms,2 if absi(start_error)<=EXACT else 1)
	else:
		finger = id
		contact = index
		origin = pos

func move(ms: int, id: int, pos: Vector2) -> void:
	if watch or (id!=finger and id!=ready):
		return
	advance(ms)
	# A resting finger can start a swipe on the beat. Ignore jitter before the window.
	if id==ready:
		if ms<int(current().at)-WINDOW:
			origin = pos
			return
		if origin.distance_to(pos)<8:
			return
		ready = FREE
		finger = id
		contact = index
		start_error = ms-int(current().at)
	if id!=finger:
		return
	offset = (pos-origin).limit_length(DISTANCE*1.4)
	var n := current()
	if n.kind=="H" or offset.length()<DISTANCE:
		return
	if offset.normalized().dot(AXES[n.kind])<0.72:
		settle(ms,0,"CINE_WRONG")
	else:
		settle(ms,2 if absi(start_error)<=EXACT and ms<=int(n.end)+EXACT else 1)

func release(ms: int, id: int, pos: Vector2, canceled := false) -> void:
	if watch or (id!=finger and id!=ready):
		return
	if canceled and id==ready:
		clear_hand()
		return
	if canceled:
		settle(ms,0,"ARCADE_SAY_MISS")
		return
	move(ms,id,pos)
	if id==ready:
		clear_hand()
	if id!=finger:
		return
	var n := current()
	if n.kind!="H":
		settle(ms,0,"CINE_DRAG")
		return
	var error := ms-int(n.end)
	if error < -mini(250,roundi(beat*0.4)):
		settle(ms,0,"ARCADE_SAY_EARLY")
	else:
		settle(ms,2 if absi(start_error)<=EXACT else 1,"ARCADE_SAY_FULL")

# Replay the lead-in only. Finished gestures and their grades stay committed.
func pause(ms: int) -> int:
	clear_hand()
	last_ms = -9999
	contact = -1
	if index>=notes.size():
		return ms
	forgive_until = int(current().at)-WINDOW
	var lead_in := maxi(0,mini(ms,int(current().at)-roundi(beat*2)))
	for phrase in phrases:
		if lead_in>phrase[0] and lead_in<phrase[1]:
			return int(phrase[0])
	return lead_in
