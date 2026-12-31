extends SceneTree

const Tempo = preload("res://game/tempo.gd")
const FIRST := 3000  # 준비음 두 번이 지난 첫 측정 시각
const TRIALS := 500
var checks := 0
var failed := 0

func check(ok: bool, title: String):
	checks += 1
	if not ok:
		failed += 1
		printerr("실패  ",title)

func measure(errors: Array):
	var tempo = Tempo.new()
	for i in errors.size():
		tempo.add(FIRST + 1000*i + errors[i])
	return tempo

func slot_checks():
	var tempo = Tempo.new()
	for ms in [1000,1100,1200,2200,2250]:
		tempo.add(ms)
	check(tempo.count()==0 and not tempo.ready() and not tempo.steady() and tempo.extras==0,"준비음에 누른 탭은 제외")
	tempo = Tempo.new()
	tempo.add(2699)
	check(tempo.count()==0 and tempo.add(2700),"첫 측정 박의 300 ms 전부터 접수")
	check(not tempo.add(3699) and tempo.extras==1,"오른쪽 경계 직전까지 같은 박")
	check(tempo.add(3700),"박의 오른쪽 경계는 다음 박으로 처리")
	check(tempo.count()==2 and tempo.offset()==-300,"같은 박의 중복 입력은 첫 탭을 덮어쓰지 않음")
	check(not tempo.over(12699) and tempo.add(12699),"마지막 박은 699 ms 뒤까지 접수")
	check(tempo.over(12700) and not tempo.add(12700) and not tempo.ready(),"시간 종료와 충분한 표본을 구분")
	tempo = Tempo.new()
	tempo.add(FIRST+180)
	tempo.add(FIRST+225)
	check(tempo.count()==1,"한 박에 두 번 눌러도 표본은 하나")
	for i in range(2,8):
		tempo.add(FIRST+1000*i+180)
	check(tempo.count()==7 and not tempo.ready(),"한 박을 빠뜨리면 아직 측정 중")
	tempo.add(FIRST+8000+180)
	check(tempo.ready() and tempo.count()==8 and tempo.offset()==180,"건너뛴 뒤에도 실제 소리 기준으로 계산")
	check(not tempo.add(12400) and tempo.count()==8 and tempo.extras==1,"완료 후 더 누르면 무시")
	for extras in [2,3]:
		tempo = Tempo.new()
		for i in 8:
			tempo.add(FIRST+1000*i)
			if i<extras:
				tempo.add(FIRST+1000*i+500)
		check(tempo.extras==extras and tempo.steady()==(extras<=2),"추가 입력 %d회 경계"%extras)

func estimate_checks():
	for ms in [-100,-40,0,40,180,220,300,340,400]:
		var fixed = measure([ms,ms,ms,ms,ms,ms,ms,ms])
		check(fixed.steady() and fixed.fits() and fixed.offset()==ms and fixed.spread()==0,"일정한 지연 %d ms의 부호와 크기"%ms)
	var half = measure([0,1,2,3,4,5,6,7])
	check(half.offset()==4 and half.spread()==2.0,"짝수 표본에서 중앙 두 값의 평균을 반올림")
	var stray = measure([-200,175,180,185,185,180,175,620])
	check(stray.steady() and stray.offset()==180,"양쪽에 튀는 탭이 있어도 중앙값을 사용")
	var mixed = measure([-90,270,-90,270,-90,270,-90,270])
	check(mixed.ready() and not mixed.steady(),"서로 다른 두 박자를 번갈아 누르면 재측정")
	for delta in [55,56]:
		var edge = measure([0,2*delta,0,2*delta,0,2*delta,0,2*delta])
		check(edge.spread()==delta and edge.steady()==(delta==55),"흩어짐 %d ms 경계"%delta)
	for ms in [-101,401]:
		var outside = measure([ms,ms,ms,ms,ms,ms,ms,ms])
		check(outside.steady() and not outside.fits() and outside.offset()==ms,"범위 밖의 %d ms는 잘라내지 않고 거절"%ms)

# 게임이 이미 반영한 출력 지연을 뺀 잔여 지연과 손의 흔들림을 따로 가정한다.
# 같은 흔들림에는 같은 난수열을 써서 기기 조건별 채택률과 오차 분포를 비교한다.
func simulate(audio: int, touch: int, jitter: int):
	var rng := RandomNumberGenerator.new()
	rng.seed = 120000+jitter
	var target := audio+touch
	var errors: Array[int] = []
	for trial in TRIALS:
		var tempo = Tempo.new()
		for i in 8:
			var noise := roundi(rng.randfn(0,jitter))
			tempo.add(FIRST+1000*i+target+noise)
		if tempo.steady() and tempo.fits():
			errors.append(absi(tempo.offset()-target))
	errors.sort()
	var p95 := errors[ceili(errors.size()*0.95)-1] if not errors.is_empty() else -1
	var label := "출력 %d + 터치 %d ms, 흔들림 %d ms"%[audio,touch,jitter]
	print("가상 측정  %s  채택 %d/%d  절대 오차 95백분위 %d ms"%[label,errors.size(),TRIALS,p95])
	check(errors.size()>=TRIALS*(0.60 if jitter==70 else 0.85),label+" 채택률")
	check(p95>=0 and p95<=jitter,label+" 추정 오차")

func _initialize():
	slot_checks()
	estimate_checks()
	for audio in [0,180,300]:
		for touch in [0,40]:
			for jitter in [25,40,55,70]:
				simulate(audio,touch,jitter)
	print("박자 보정 검사 %d개 중 %d개 실패"%[checks,failed])
	quit(1 if failed else 0)
