extends RefCounted


var game: BroadcastGame
var line := ""        # 조용한 틈을 기다리는 대사
var line_until := 0   # 이때까지 틈이 없으면 버린다
var talk_until := 0   # 앞 대사가 끝나는 시각
var calls := preload("res://game/turn_calls.gd").new()
var fever_tier := 0
var cheered := -10000

func _init(owner: BroadcastGame) -> void:
	game = owner

# 대사는 박자를 가리지 않게 틈이 날 때만 한다. 6박 안에 틈이 없으면 하지 않는다.
func say(name: String, ms: int, wait := 3000) -> void:
	line = name
	line_until = ms+wait

func voice_ms(name: String) -> int:
	return roundi((game.sound.FX.cheer if name=="cheer" else game.sound.voice_streams[name]).get_length()*1000*game.encore.encore_speed)

# heard는 지금 낸 소리가 귀에 닿을 시각이다.
func speak(heard: int) -> void:
	calls.advance(heard,game.sound)
	if line=="":
		return
	if heard>=talk_until and calls.free_at(heard,voice_ms(line)+80) and game.play.quiet(heard,voice_ms(line)):
		talk(line,heard)
		line = ""
	elif heard>line_until+game.clock.lead:
		line = ""

func talk(name: String, heard: int, db := 0.0) -> void:
	talk_until = heard+voice_ms(name)+80
	if name=="cheer":
		game.sound.effect(name)
	else:
		game.sound.cue(name,db)
