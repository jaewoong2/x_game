extends RefCounted

# 편집실의 긋기와 카메라실의 따라가기. 손가락이 빠르게 지나간 순간만 골라 '쳤다·뗐다'로 넘긴다.
# 시각은 그대로 전하고 채점은 round.gd가 한다. 스페이스 키로는 예전처럼 누르고 떼서 칠 수 있다.
const I18n = preload("res://game/i18n.gd")
const Catalog = preload("res://game/show_catalog.gd")
const Round = preload("res://game/round.gd")
const Track = Catalog.Track
const REACH := 28.0      # 그은 것으로 보는 거리. 짧을수록 손이 움직인 순간에 가깝다.
const FAST := 0.8        # FLICK_MS 안에 REACH의 이만큼은 움직여야 한다. 천천히 밀린 손은 세지 않는다.
const FLICK_MS := 150
const NONE := -1
# 누르는 방송의 안내를 두 방의 손동작으로 바꾼 말. 번역 파일의 msgctxt에 적는다.
const CONTEXTS := {Track.EDIT:&"edit", Track.CAMERA:&"camera"}

var game
var play: Round
var rewinds := 0
var tool := -1
var finger := NONE
var at := Vector2.ZERO
var pivot := Vector2.ZERO   # 지금 방향으로 가장 멀리 간 자리. 여기서 되돌아온 거리를 잰다.
var way := 0.0              # 마지막으로 그은 방향. 0은 막 닿은 손이다.
var grabbed := false        # 통편집할 장면을 짚어서 잡고 있다.
var times := PackedInt32Array()
var spots := PackedVector2Array()

func _init(owner) -> void:
	game = owner

static func room(track: int) -> bool:
	return track in [Track.EDIT, Track.CAMERA]

func say(key: String, track := -1) -> String:
	return I18n.t(key, CONTEXTS.get(game.picked() if track<0 else track, &""))

# 첫 박에 긋기 전 손을 미리 올려놓을 수 있다. 직전 동작의 판정과 꾹은 끝까지 우선한다.
func handles(ms: int) -> bool:
	var current: Round = game.play
	var track: int = game.picked()
	if track == Track.STUDIO_REMIX:
		track = current.channel_of(ms, track)
		var i := current.note_times.bsearch(ms)
		if current.active >= 0:
			track = current.notes[current.active].ch
		elif i < current.notes.size():
			var n := current.notes[i]
			var ready: bool = i == 0 or ms > current.notes[i-1].at + current.notes[i-1].window_ms
			if ready and n.at-ms <= (current.beat_ms if room(n.ch) else n.window_ms):
				track = n.ch
	if tool != track:
		reset()
		tool = track
	return room(track)

# 출연자가 달아나는 쪽. 연속 플레이에서는 번갈아 나오므로 손을 떼지 않고 오갈 수 있다.
static func toward(note: Dictionary) -> float:
	return -1.0 if note.side else 1.0

# 그림이 손을 따라가도록 아직 세지 않은 움직임을 알려 준다.
func slide() -> Vector2:
	return at - pivot if finger != NONE and play == game.play else Vector2.ZERO

func reset() -> void:
	finger = NONE
	way = 0.0
	grabbed = false
	times.clear()
	spots.clear()

func handle(event: InputEvent, ms: int, pointer: bool) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if not pointer and not event is InputEventScreenDrag and not event is InputEventMouseMotion:
		return
	var id: int = event.index if event is InputEventScreenTouch or event is InputEventScreenDrag else -3
	var spot: Vector2 = game.board.get_global_transform().affine_inverse() * event.position
	var phase := "drag"
	if pointer:
		phase = "cancel" if event.canceled else ("start" if event.pressed else "end")
	touch(ms, id, spot, phase)

func touch(ms: int, id: int, spot: Vector2, phase: String) -> void:
	if play != game.play or rewinds != game.play.rewinds:
		play = game.play
		rewinds = play.rewinds
		reset()
	if phase == "start":
		# 두 손으로 번갈아 그어도 된다. 잡고 있는 동안에는 다른 손가락을 받지 않는다.
		if finger != NONE and play.active >= 0:
			return
		reset()
		finger = id
		at = spot
		pivot = spot
		keep(ms, spot)
		var n := wanted(ms)
		if tool == Track.EDIT and n.get("kind", "") == "down" and absi(n.at - ms) <= n.window_ms:
			game.play_hud.press(ms, id, false)
			grabbed = play.active >= 0
		else:
			game.stage.swing(ms)
		return
	if id != finger:
		return
	if phase == "cancel":
		game.sound.hear(play.cancel(ms, id))
		reset()
		return
	move(ms, spot)
	if phase == "end":
		# 잡은 채로 손을 떼면 그 자리에서 놓은 것이다.
		if play.active >= 0 and play.finger == id:
			game.play_hud.press(ms, id, true)
		reset()

func move(ms: int, spot: Vector2) -> void:
	# 멈춘 손에는 이동 이벤트가 오지 않는다. 움직이기 직전 자리를 남긴다.
	if not times.is_empty() and ms - times[-1] > FLICK_MS:
		var still := spots[-1]
		times.clear()
		spots.clear()
		keep(ms, still)
	while times.size() > 1 and ms - times[0] > FLICK_MS:
		times.remove_at(0)
		spots.remove_at(0)
	keep(ms, spot)
	at = spot
	if grabbed and play.active >= 0:
		# 잡은 장면은 어느 쪽으로 던져도 된다.
		if spot.distance_to(spots[0]) >= REACH:
			grabbed = false
			way = -1.0 if spot.y < spots[0].y else 1.0
			pivot = spot
			game.play_hud.press(ms, finger, true)
		return
	var axis := Vector2.RIGHT if tool == Track.CAMERA else Vector2.DOWN
	if way == 0.0:
		pivot = spots[0]
	var gone := (spot - pivot).dot(axis)
	if way * gone > 0.0:
		pivot = spot
		return
	if absf(gone) < REACH or absf((spot - spots[0]).dot(axis)) < REACH * FAST:
		return
	var back := way != 0.0
	way = signf(gone)
	pivot = spot
	times.clear()
	spots.clear()
	keep(ms, spot)
	stroke(ms, back)

func stroke(ms: int, back: bool) -> void:
	if play.active >= 0:
		game.play_hud.press(ms, finger, true)
		return
	var n := wanted(ms)
	var move := ("left" if way < 0 else "right") if tool == Track.CAMERA else "tap"
	# 다음 동작을 준비하느라 되돌아온 손은 헛친 것으로 세지 않는다.
	if n.is_empty() and back:
		game.stage.swing(ms, move)
		return
	if not n.is_empty() and tool == Track.CAMERA and way != toward(n):
		game.stage.swing(ms, move)
		if not back:
			play.judge("wrong", ms)
		return
	game.play_hud.press(ms, finger, false, move)

# 지금 치려는 동작. 가까운 박이 없으면 비어 있다.
func wanted(ms: int) -> Dictionary:
	for i in range(play.window_start(ms), play.notes.size()):
		var n: Dictionary = play.notes[i]
		if n.at > ms + play.near_ms:
			break
		if n.demo or n.kind == "up" or n.at < play.start or n.hit >= 0 or n.has("miss_at") or ms - n.at > n.window_ms:
			continue
		return n
	return {}

func keep(ms: int, spot: Vector2) -> void:
	times.append(ms)
	spots.append(spot)
