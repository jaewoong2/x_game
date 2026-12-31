extends RefCounted

# 1초마다 나는 소리에 맞춘 탭을 모아 얼마나 늦거나 빠른지 구한다. 화면과 소리는 모른다.
const FIRST := 1000   # 첫 소리의 시각
const GAP := 1000
const WARM := 2       # 박자를 익히는 처음 두 번은 세지 않는다.
const NEED := 8
const SLOTS := 12     # 두 번까지 놓쳐도 여덟 번을 채울 수 있다.
const AHEAD := 300    # 소리보다 이만큼 먼저 누른 것까지 그 소리에 맞춘 것으로 본다.
const LOW := -100
const HIGH := 400
const STEADY := 55
var errors: Array[int] = []
var extras := 0       # 본 측정에서 한 소리에 두 번 이상 누른 횟수
var last := -1        # 마지막으로 누른 소리의 순서

func add(ms: int) -> bool:
	var slot := floori(float(ms-FIRST+AHEAD)/GAP)
	if slot < 0 or slot >= SLOTS or ready():
		return false
	if slot == last:
		extras += int(slot >= WARM)
		return false
	last = slot
	if slot >= WARM:
		errors.append(ms-FIRST-slot*GAP)
	return true

func count() -> int:
	return errors.size()

func ready() -> bool:
	return count() >= NEED

func over(ms: int) -> bool:
	return ms >= FIRST+SLOTS*GAP-AHEAD

static func middle(values: Array) -> float:
	if values.is_empty():
		return 0.0
	var sorted := values.duplicate()
	sorted.sort()
	return (sorted[sorted.size()/2]+sorted[(sorted.size()-1)/2])/2.0

func offset() -> int:
	return roundi(middle(errors))

# 가운데 값에서 보통 얼마나 떨어졌는지(ms) 구한다. 한두 번 크게 빗나가도 흔들리지 않는다.
func spread() -> float:
	var center := middle(errors)
	return middle(errors.map(func(e): return absf(e-center)))

func steady() -> bool:
	return ready() and spread() <= STEADY and extras <= 2

func fits() -> bool:
	return offset() >= LOW and offset() <= HIGH
