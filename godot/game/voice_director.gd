extends RefCounted


var game: BroadcastGame
var line := ""        # 조용한 틈을 기다리는 대사
var line_until := 0   # 이때까지 틈이 없으면 버린다
var talk_until := 0   # 앞 대사가 끝나는 시각
var go_pending := false
var last_turn_group := -1
var fever_tier := 0
var cheered := -10000

func _init(owner: BroadcastGame) -> void:
	game = owner

# 대사는 박자를 가리지 않게 틈이 날 때만 한다. 6박 안에 틈이 없으면 하지 않는다.
func say(name: String, ms: int, wait := 3000) -> void:
	line = name
	line_until = ms+wait

func voice_ms(name: String) -> int:
	return roundi((game.sound.FX.cheer if name=="cheer" else game.sound.VOICE[name]).get_length()*1000*game.encore.encore_speed)

# heard는 지금 낸 소리가 귀에 닿을 시각이다.
func speak(heard: int) -> void:
	# "간다!"는 내 차례가 오기 직전, 시범이 끝난 빈 박에서 끝난다.
	var group: int = game.play.group_of(heard)
	var turn: int = game.play.turn_at(group) if group >= 0 else 0
	var cross: bool = game.remix_mode and group>=0 and game.play.bar_channels[group]!=game.play.answer_channels[group]
	var gap := roundi(game.play.step_ms)+50 if cross else 100
	if not game.play.continuous and not game.play.watch and group>=0 and group!=last_turn_group and heard>=turn-voice_ms("go")-gap:
		last_turn_group = group
		var switched: bool = game.remix_mode and group>0 and game.play.bar_channels[group]!=game.play.answer_channels[group-1]
		# 축하 대사나 연타 때문에 자리가 없으면 다음 시범의 빈 끝박으로 넘긴다.
		# 리믹스 첫 두 구간은 같은 푸딩으로 교대 구호에 익숙해진다.
		go_pending = go_pending or group%4==0 or switched or (game.remix_mode and group==1)
		if go_pending and heard>=talk_until and game.play.quiet(heard,voice_ms("go")):
			talk("go",heard,-2.5)
			go_pending = false
	if line=="":
		return
	if heard>=talk_until and game.play.quiet(heard,voice_ms(line)):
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
