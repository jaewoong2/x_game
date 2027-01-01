extends RefCounted

# 푸딩 편 음원의 각 음에 동작 하나씩. 반 박 연타에는 짧은 탭을 쓴다.
const MOVES := ["LR","FF","SSF","LRF","RL","SLR","LRLF","TTTF",
	"SF","RLF","SLF","TTTRL","F","LR","TTF","SF"]
const KIND := {"L":"left","R":"right","F":"flick","S":"shake","T":"tap"}
const LABEL := {"left":"CHERRY_LEFT","right":"CHERRY_RIGHT","flick":"CHERRY_FLICK","shake":"CHERRY_SHAKE","tap":"CHERRY_TAP"}
const KEYS := {KEY_LEFT:"left",KEY_RIGHT:"right",KEY_UP:"flick",KEY_DOWN:"shake",KEY_SPACE:"tap"}
const DISTANCE := 56.0
const SWING := 34.0
const FLICK_MS := 150
const NONE := -1

var finger := NONE
var launch := Vector2.ZERO
var origin := Vector2.ZERO
var offset := Vector2.ZERO
var peak := 0.0
var swung_at := 0
var used := false
var slide := 0.0
var trail := PackedVector2Array() # 시각(ms), 높이
var gravity := Vector3.ZERO
var sampled := -1
var armed := false
var shaken := -1000

func reset() -> void:
	finger = NONE
	offset = Vector2.ZERO
	trail.clear()
	sampled = -1
	armed = false
	shaken = -1000

func pointer(ms: int, id: int, at: Vector2, phase: String, expected: String) -> String:
	if phase=="start" and finger==NONE:
		finger = id
		origin = at
		slide = 0.0
		peak = 0.0
		used = expected=="tap"
		trail.clear()
		trail.append(Vector2(ms,at.y))
		return "tap" if used else ""
	if finger!=id:
		return ""
	var action := ""
	# 화살표가 번갈아 나오면 같은 손을 떼지 않고 반대로 끌어도 된다.
	if slide!=0 and phase=="drag":
		if (at.x-origin.x)*slide>0:
			origin = at
		elif expected==("left" if slide>0 else "right"):
			used = false
			slide = 0.0
	if phase!="cancel" and not used:
		offset = at-origin
		# 정지 중에는 이동 이벤트가 오지 않는다. 첫 이동 직전 위치도 한 번 남긴다.
		if not trail.is_empty() and ms-trail[-1].x>FLICK_MS:
			var previous := trail[-1].y
			trail.clear()
			trail.append(Vector2(ms,previous))
		while not trail.is_empty() and ms-trail[0].x>FLICK_MS:
			trail.remove_at(0)
		trail.append(Vector2(ms,at.y))
		if absf(offset.x)>absf(offset.y) or absf(peak)>=SWING and absf(offset.y)<SWING:
			if expected=="shake":
				# 1회 왕복. 첫 방향은 어느 쪽이어도 된다.
				if absf(peak)<SWING or ms-swung_at>400:
					peak = offset.x
					swung_at = ms
				elif (peak-offset.x)*signf(peak)>=SWING:
					action = "shake"
				elif absf(offset.x)>absf(peak):
					peak = offset.x
			elif absf(offset.x)>=DISTANCE:
				action = "left" if offset.x<0 else "right"
				slide = signf(offset.x)
				origin = at
		if phase=="end" and -offset.y>=DISTANCE and -offset.y>absf(offset.x):
			# 오래 잡고 있다가 던져도 되지만 밀어 놓고 한참 뒤에 떼면 던지기가 아니다.
			for sample in trail:
				if sample.y-at.y>=DISTANCE*0.72:
					action = "flick"
					launch = offset.clamp(Vector2(-110,-104),Vector2(110,-52))
					break
		used = action!=""
	if used or phase in ["end","cancel"]:
		offset = Vector2.ZERO
	if phase in ["end","cancel"]:
		finger = NONE
	return action

# 기울기와 중력은 천천히 따라가고, 순간 가속이 잦아들어야 다시 받는다.
func shake(ms: int, acceleration: Vector3) -> bool:
	if acceleration.is_zero_approx():
		return false
	if sampled<0 or ms-sampled>250:
		gravity = acceleration
		sampled = ms
		armed = true
		return false
	var force := acceleration.distance_to(gravity)
	gravity = gravity.lerp(acceleration,1.0-exp(-(ms-sampled)/250.0))
	sampled = ms
	if force<2.0:
		armed = true
	elif armed and force>=5.0:
		armed = false
		if ms-shaken>=350:
			shaken = ms
			return true
	return false
