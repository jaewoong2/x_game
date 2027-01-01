extends RefCounted

const Catalog = preload("res://game/show_catalog.gd")
const TicketBalance = preload("res://game/ticket_balance.gd")
const Track = Catalog.Track

const RATES := [92,100,108,116,124]
const NEXT := 50
const STICKER := 70
const ENDING := 90
var data := ConfigFile.new()
var path: String
var save_error := false
var load_error := OK

func _init(file := "user://broadcast-v1.cfg") -> void:
	path = file
	if FileAccess.file_exists(path):
		load_error = data.load(path)
		save_error = load_error != OK
		if save_error:
			data.clear()
		elif TicketBalance.migrate(data,int(Time.get_unix_time_from_system())):
			save()

func best(channel: int, key := "rating") -> Variant:
	return data.get_value(str(channel),key,0)

func unlocked(channel: int) -> bool:
	if channel == Track.PUDDING:
		return true
	if channel >= Catalog.REGULAR and best(channel,"bars" if channel == Catalog.ENCORE else "rating") > 0:
		return true
	return best(Catalog.prerequisite(channel)) >= NEXT

func special_endings() -> Array[int]:
	var tracks: Array[int] = []
	for track in Catalog.SPECIAL_TRACKS:
		if best(Catalog.record(track)) >= ENDING:
			tracks.append(track)
	return tracks

func count() -> int:
	var n := 0
	for i in Catalog.REGULAR:
		if best(i) >= STICKER:
			n += 1
	return n

func pro_unlocked() -> bool:
	for id in Catalog.ROWS:
		if id!=Catalog.ENCORE and best(id)>=ENDING:
			return true
	return false

func record(channel: int, play, pro := false) -> void:
	if play.watch or play.practice >= 0:
		return
	var r = play.result()
	if r.rating>=NEXT:
		count_clear(str(Catalog.source_track(channel)),"100")
	for key in ["score","longest","rating","exact"]:
		# 해금 기준과 기존 보상은 이어 가되, 타수가 다른 두 채보의 기록은 나눈다.
		var field: String = "solo_"+key if play.continuous and key!="rating" else key
		if r[key] > best(channel,field):
			data.set_value(str(channel),field,r[key])
	if pro:
		for key in ["rating","exact"]:
			var field: String = "pro_"+key
			if r[key]>best(channel,field):
				data.set_value(str(channel),field,r[key])
	# 박자표가 바뀌어도 받은 왕관은 남도록 따로 적는다.
	if r.exact == r.total and r.rating >= 100:
		data.set_value(str(channel),"crown",true)
		if pro:
			data.set_value(str(channel),"pro_crown",true)
	save()

func edition_best(id: String, field: String) -> float:
	return float(data.get_value("edition_"+id,field,0))

func count_clear(id: String, speed: String) -> void:
	var count := "clears"+speed
	data.set_value("edition_"+id,count,mini(3,int(edition_best(id,count))+1))

func record_edition(id: String, field: String, rating: float, won: bool) -> void:
	if rating>edition_best(id,field):
		data.set_value("edition_"+id,field,rating)
	if rating>=NEXT and field in ["live100","live108","live116","hard108","hard116"]:
		count_clear(id,field.right(3))
	if won:
		data.set_value("edition_"+id,field+"_win",1)
	save()

func record_encore(bars: int, wave: int) -> void:
	if bars > int(best(Catalog.ENCORE,"bars")):
		data.set_value(str(Catalog.ENCORE),"bars",bars)
		data.set_value(str(Catalog.ENCORE),"wave",wave)
		save()
	elif save_error:
		save()

# 일시적인 쓰기 오류는 다음 기록에서 재시도한다. 읽지 못한 원본은 보존한다.
func save() -> void:
	save_error = true
	if load_error != OK and FileAccess.file_exists(path):
		var disk := ConfigFile.new()
		load_error = disk.load(path)
		if load_error == OK:
			# 읽기 권한이 돌아왔으면 그 사이에 얻은 최고 기록과 합친다.
			var transfer = preload("res://game/backup.gd")
			var pending: String = transfer.encode(self)
			data = disk
			TicketBalance.migrate(data,int(Time.get_unix_time_from_system()))
			transfer.merge(self,pending)
		elif load_error == ERR_PARSE_ERROR:
			var backup := path + ".broken-%d" % Time.get_unix_time_from_system()
			if FileAccess.file_exists(backup) or DirAccess.copy_absolute(path,backup) != OK:
				return
		else:
			return
	load_error = OK
	var temp := path + ".tmp"
	if data.save(temp) != OK:
		return
	if FileAccess.get_file_as_string(temp) != data.encode_to_text():
		return
	save_error = DirAccess.rename_absolute(temp,path) != OK
