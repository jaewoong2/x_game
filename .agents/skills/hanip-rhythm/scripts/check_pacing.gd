extends SceneTree

# 음원을 만들기 전에도 본방 판정과 같은 시각을 읽는다. 저장 파일은 열지 않는다.
const Round = preload("res://game/round.gd")
const Catalog = preload("res://game/show_catalog.gd")
const Content = preload("res://game/show_content.gd")
var checked := 0
var failures := 0

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		registered()
	elif args.size()==2 and args[0].is_valid_int() and args[0].to_int()>0 and valid_chart(args[1]):
		measure("시안",Round.new({"bpm":args[0].to_int(),"patterns":args[1]},false,-1,false,true))
	else:
		printerr('시안은 양의 정수 BPM과 오름차순 반 박 위치로 입력하세요. 예) -- 120 "246 26 046 26"')
		quit(2)
		return
	print("방송 채보 %d개 · 긴 공백이 있는 채보 %d개"%[checked,failures])
	quit(int(failures>0))

func valid_chart(chart: String) -> bool:
	var group := RegEx.create_from_string("^!?([0-7]|\\([0-7][0-7]\\))+$")
	for raw in chart.split(" "):
		if not group.search(raw):
			return false
		var previous := -1
		for token in raw:
			if token.is_valid_int():
				var slot := token.to_int()
				if slot<=previous or slot>=(4 if raw.begins_with("!") else 8):
					return false
				previous = slot
	return true

func registered() -> void:
	var shows: Array = JSON.parse_string(FileAccess.get_file_as_string(Content.chart(0)))
	var editions: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/editions.json"))
	for i in Catalog.CHANNELS+Catalog.DESKS:
		var show: Dictionary = shows[i] if i<Catalog.REGULAR else JSON.parse_string(FileAccess.get_file_as_string(Content.chart(i)))
		measure(show.short+" 일반",Round.new(show,false,-1,false,true))
		measure(show.short+" 교대",Round.new(show))
		if show.has("cherry"):
			measure("체리",Round.new(show,false,-1,true,true))
		var hard := show.duplicate()
		hard["solo_patterns" if i<Catalog.REGULAR else "patterns"] = editions.hard[i].patterns
		measure(show.short+" 하드",Round.new(hard,false,-1,false,true))
	for special in editions.specials:
		measure(special.title+" 일반",Round.new(special,false,-1,false,true))
		measure(special.title+" 하드",Round.new(special.merged({"patterns":special.hard},true),false,-1,false,true))

func measure(label: String, play: Round) -> void:
	checked += 1
	var largest := 0
	var rests := 0
	var run_start: int = play.notes[0].at
	var longest := 0
	var since := run_start
	for i in range(1,play.notes.size()):
		var prev := play.notes[i-1]
		var current := play.notes[i]
		if prev.kind=="down":
			continue  # 누르고 있는 시간은 손이 쉬는 시간이 아니다.
		var gap: int = current.at-prev.at
		largest = maxi(largest,gap)
		if gap>1501:
			printerr("%s  %d구간 → %d구간  %dms~%dms 공백 %dms"%[label,play.group_of(prev.at)+1,play.group_of(current.at)+1,prev.at,current.at,gap])
		if gap>=1000:
			if prev.at-run_start>longest:
				longest = prev.at-run_start
				since = run_start
			run_start = current.at
			rests += int(gap<=1501)
	if play.notes[-1].at-run_start>longest:
		longest = play.notes[-1].at-run_start
		since = run_start
	failures += int(largest>1501)
	print("%s  최대 공백 %dms · 1~1.5초 %d회 · 최장 연속 %.2f초 (%d구간부터)"%[label,largest,rests,longest/1000.0,play.group_of(since)+1])
