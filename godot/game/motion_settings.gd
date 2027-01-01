extends RefCounted

const Tempo = preload("res://game/tempo.gd")
const PATH := "user://motion.cfg"

static func read(path: String) -> ConfigFile:
	var settings := ConfigFile.new()
	if FileAccess.file_exists(path) and settings.load(path)!=OK:
		settings.clear()
	return settings

static func mode(settings: ConfigFile) -> int:
	return clampi(int(settings.get_value("screen","reduce",0)),0,2)

static func shift(settings: ConfigFile) -> int:
	return clampi(int(settings.get_value("sound","shift",0)),Tempo.LOW,Tempo.HIGH)

# 빈 문자열은 기기 언어를 따른다는 뜻이다.
static func locale(settings: ConfigFile) -> String:
	return str(settings.get_value("general","locale",""))

static func reduced(value: int) -> bool:
	return value==1 or (value==0 and DisplayServer.accessibility_should_reduce_animation()==1)
