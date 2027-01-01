extends RefCounted

# 판을 시작할 때 한 번만 뽑는다. 저장하는 것은 원본 채보와 무관한 단계별 후보 번호다.
const PATH := "res://sound/arcade/courses.json"
const VERSION := 2
const HISTORY := 5
static var pools: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))

var rng := RandomNumberGenerator.new()
var choices: Array[int] = []
var data: Dictionary
var tastes: Array[int] = []

func _init(base: Dictionary, id: String, level: int, roll: int, recent: Array) -> void:
	rng.seed = roll
	data = base.duplicate()
	if id=="claw":
		preload("res://game/arcade/claw_judge.gd").arrange(data,level,rng,choices,recent)
		return
	var groups: Array = pools[id][level]
	if id=="backrooms":
		# 첫 판의 시작점을 뽑고 서로소인 17·19·23개 복도를 한 칸씩 돌린다.
		# 층마다 탈출 경로가 다르며 7,429판 동안 같은 조합이 나오지 않는다.
		data.rooms = []
		for g in groups.size():
			var size: int = groups[g].size()
			var index := rng.randi_range(0,size-1) if recent.is_empty() else (int(recent[0][g])+1)%size
			choices.append(index)
			data.rooms.append(groups[g][index])
		return
	var previous := ""
	data.notes = []
	for g in groups.size():
		var pool: Array = groups[g]
		var options := range(pool.size())
		# 작은 후보군은 가장 오래된 것부터 다시 허용한다.
		for run in recent:
			if options.size()==1:
				break
			if run.size()==groups.size():
				options.erase(run[g])
		if options.size()>1:
			options.erase(pool.find(previous))
		var index: int = options[rng.randi_range(0,options.size()-1)]
		choices.append(index)
		previous = pool[index]
		phrase(id,g,previous)
	if id=="wax":
		for g in groups.size():
			var taste := rng.randi_range(0,3 if g==0 else 2)
			if g>0 and taste>=tastes.back():
				taste += 1
			tastes.append(taste)

# 반 박 단위 패턴을 원래 곡의 마디와 화음에 맞춘다.
func phrase(id: String, g: int, pattern: String) -> void:
	var tokens := pattern.split(" ")
	var start := int(data.groups[g][0])
	var height := 2
	var last_item := ""
	for j in tokens.size():
		var token := tokens[j]
		var step := token.to_int()
		var at := start+roundi(step*30000.0/data.bpm)
		var last := j==tokens.size()-1
		var n := {"t":at,"g":g}
		if id=="bird":
			n.l = 0 if token.ends_with("u") else 1
			height += 1 if n.l==0 else -1
			n.p = pools.tones[height]
		elif id=="wax":
			var chord: Array = pools.wax_pitches[2*g+int(step>=8)]
			n.p = chord[chord.size()/2] if last else chord[(j*2+g)%5]
			if token.ends_with("h"):
				n.k = "hold"
				n.e = at+roundi(120000.0/data.bpm)
			if last:
				n.smash = true
		else:
			var bar := floori((at-data.start)*data.bpm/240000.0)
			var chord: Array = pools.burger_pitches[bar%pools.burger_pitches.size()]
			n.p = chord[mini(j,chord.size()-1)]
			if token.ends_with("x"):
				n.k = "trap"
				n.i = "xyz"[rng.randi_range(0,2)]
			elif last:
				n.i = "B"
			else:
				var items := "PCLTOEA".replace(last_item,"")
				n.i = items[rng.randi_range(0,items.length()-1)]
				last_item = n.i
		data.notes.append(n)
