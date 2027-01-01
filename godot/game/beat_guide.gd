extends RefCounted

# 앞 두 마디의 실수도 검사한다. 되감기와 일시정지 후에도 같은 시각이면 같은 양이다.
static func cover(play, t: int) -> float:
	if not play.continuous or play.practice >= 0 or play.is_remix or play.cherry:
		return 0.0
	var g: int = play.group_of(t)
	if g not in [1,3,9,14] or play.patterns[g] != play.patterns[g-1]:
		return 0.0
	# 토끼 귀가 꾹과 떼기를 알리는 동안에는 항상 보인다.
	if "down" in play.kinds[g] or play.kinds[g] != play.kinds[g-1]:
		return 0.0
	var beat: float = play.beat_ms
	var local: float = (t-play.bar_times[g])/beat
	var length: float = play.bar_spans[g]/beat
	var rise := smoothstep(0,1.3,local)*0.25 + smoothstep(3.2,4,local)*0.75
	if g == 9:
		rise = smoothstep(3.2,4,local)
	elif g == 14:
		rise = smoothstep(0,0.8,local)
	# 다음 구간 첫 박에 바로 치면 한 박 앞의 준비 동작까지 비운다.
	var clear_at := length-0.05
	if g+1 < play.patterns.size() and play.patterns[g+1].begins_with("0"):
		clear_at = length-1.0
	var amount := rise*(1.0-smoothstep(clear_at-0.79,clear_at,local))
	# 프로 PD는 정해진 가림을 유지한다. 연습·동작 줄이기·항상 보기는 우선한다.
	if not play.adaptive_cover:
		return amount
	var since: int = play.bar_times[g-1]
	# 첫 실수부터 줄여야 뒤이은 실수로 김이 다시 생기지 않는다.
	var mistake := t+1
	var first: int = play.penalties.bsearch(since)
	if first < play.penalties.size():
		mistake = play.penalties[first]
	for i in range(play.note_times.bsearch(since),play.notes.size()):
		var n: Dictionary = play.notes[i]
		if n.at+n.window_ms >= t:
			break
		if n.hit<0:
			mistake = mini(mistake,n.at+n.window_ms)
			break
	if mistake > t:
		return amount
	return amount*(1.0-smoothstep(0,beat*0.5,t-mistake))
