extends RefCounted

const NEXT := 50
const STICKER := 70
const ENDING := 90
var data := ConfigFile.new()
var path: String
var save_error := false

func _init(file := "user://broadcast-v1.cfg"):
	path = file
	if FileAccess.file_exists(path):
		save_error = data.load(path) != OK

func best(channel: int, key := "rating"):
	return data.get_value(str(channel),key,0)

func unlocked(channel: int) -> bool:
	return channel == 0 or best(channel - 1) >= NEXT

func count() -> int:
	var n := 0
	for i in 5:
		if best(i) >= STICKER:
			n += 1
	return n

func record(channel: int, play):
	if play.watch or play.practice >= 0:
		return
	var r = play.result()
	for key in ["score","longest","rating"]:
		if r[key] > best(channel,key):
			data.set_value(str(channel),key,r[key])
	if not save_error:
		save_error = data.save(path) != OK
