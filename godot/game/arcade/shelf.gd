extends RefCounted

# 오락실의 최고 기록과 모은 말랑이. 정규 방송의 기록과 파일을 나눠 서로 영향을 주지 않는다.
const Claw = preload("res://game/arcade/claw_judge.gd")
const Records = preload("res://game/records.gd")
const Toys = preload("res://game/arcade/toys.gd")
var data := ConfigFile.new()
var path: String
var save_error := false

func _init(file := "user://arcade-v1.cfg") -> void:
	path = file
	if FileAccess.file_exists(path) and data.load(path)!=OK:
		# 읽지 못한 원본은 지우지 않고 옆에 남긴다.
		data.clear()
		DirAccess.copy_absolute(path,path+".broken-%d"%Time.get_unix_time_from_system())

func best(key: String, field := "rating") -> Variant:
	return data.get_value(key,field,0)

func record(key: String, judge) -> bool:
	var rating: float = judge.rating()
	var higher: bool = rating>float(best(key))
	if higher:
		data.set_value(key,"rating",rating)
	if judge.longest>int(best(key,"combo")):
		data.set_value(key,"combo",judge.longest)
	if judge.crown():
		data.set_value(key,"crown",1)
	if key.get_slice("/",0)=="remix" and rating>=Records.NEXT:
		data.set_value(key,"clears",mini(3,int(best(key,"clears"))+1))
	if judge is Claw:
		# 난이도별 점수와 공통 진열장을 한 번에 저장한다.
		var dolls: Array = setting("dolls",[]).duplicate()
		for doll in judge.prizes():
			if doll not in dolls:
				dolls.append(doll)
		data.set_value("setting","dolls",dolls)
	if key.get_slice("/",0)=="backrooms" and judge.escaped and judge.tapes.size()>int(best(key,"tapes")):
		data.set_value(key,"tapes",judge.tapes.size())
	save()
	return higher

func has_toy(index: int) -> bool:
	return index in Toys.GIFTS or index in data.get_value("toys","list",[])

func count() -> int:
	return range(Toys.LIST.size()).filter(has_toy).size()

# 처음 얻은 말랑이면 참.
func add_toy(index: int) -> bool:
	if has_toy(index):
		return false
	var list: Array = data.get_value("toys","list",[]).duplicate()
	list.append(index)
	data.set_value("toys","list",list)
	return true

func setting(key: String, fallback: Variant) -> Variant:
	return data.get_value("setting",key,fallback)

func choose(key: String, value: Variant) -> void:
	data.set_value("setting",key,value)
	save()

func save() -> void:
	var temp := path+".tmp"
	save_error = data.save(temp)!=OK or FileAccess.get_file_as_string(temp)!=data.encode_to_text() or DirAccess.rename_absolute(temp,path)!=OK
