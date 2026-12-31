extends RefCounted

# 본방 무대의 조명과 바닥 출렁임. 판정 결과를 읽기만 하고 박자와 점수에는 관여하지 않는다.
# 평소 → 차례 조명 → 15콤보에 밤 무대 → 25콤보에 황금 미러볼로 무대가 깨어난다.
# cast.gd의 표시색으로 그린 벽과 바닥에만 셰이더가 빛을 비추므로 출연자의 예고 동작은 늘 또렷하다.
const Track = preload("res://game/show_catalog.gd").Track
const IMPACT := [Vector2.ZERO,Vector2(210,551),Vector2(316,430),Vector2(210,430),Vector2(186,420)]
const FAR := 3000.0
const FADE := 260.0     # 콤보가 끊기면 평소 무대로 돌아오는 시간
const Cast = preload("res://game/cast.gd")
const Kitchen = preload("res://game/kitchen.gd")
var material := ShaderMaterial.new()
var night := 0.0
var gold := 0.0
var turn := 0.0
var late := 0.0         # 심야 편성이면 effects가 켠다
var night_from := -10000
var last_t := -10000
var broke_at := -10000   # 콤보가 끊긴 시각과 떨어뜨릴 소품 수
var broke_many := 0
var combo := 0
var shown := -1       # 지금 비추는 방송과 바뀐 시각
var swap_at := -10000

func _init() -> void:
	material.shader = preload("res://game/lighting.gdshader")

# 빛이 퍼져 화면 가장자리까지 어두워진 뒤에 참이다. 무대 위 글자를 밝게 바꿀 때 쓴다.
func dark() -> bool:
	return night>0.5 and last_t-night_from>260

func reset() -> void:
	night = 0.0
	gold = 0.0
	turn = 0.0
	night_from = -10000
	last_t = -10000
	broke_at = -10000
	combo = 0
	shown = -1
	swap_at = -10000

# 최근 타격의 경과 시간(ms)과 강도. 시범도 약하게 출렁인다.
static func last_hit(play, t: int) -> Vector2:
	var found := Vector2(9000,0)
	for i in range(play.window_start(t),play.notes.size()):
		var n: Dictionary = play.notes[i]
		if n.at>t+play.window_ms:
			break
		if n.hit>=0 and n.hit<=t:
			found = Vector2(t-n.hit,0.45 if n.demo else (1.0 if n.get("exact",play.watch) else 0.65))
	return found

func update(stage: Control) -> void:
	var play = stage.play
	var t: int = stage.t
	var still: bool = stage.reduced
	var level: int = 2 if stage.finale else stage.light_level()
	var beats := -1.0   # 방송이 끝나는 네 음의 박자
	if not stage.finale and stage.closing() and stage.normal_ending():
		# 피버였다면 조명을 이어 가고, 마지막 음에는 누구에게나 황금 조명을 켠다.
		beats = stage.end_beats()
		var held: int = 0 if play.watch or stage.stats.combo<15 else (2 if stage.stats.combo>=25 else 1)
		level = 2 if beats>=Kitchen.TADA else held
	var own: bool = stage.live and not play.watch and t<play.ending_ms
	var step := t-last_t
	var jump := step<0 or step>400   # 이어하기나 되감기에서는 바로 맞춘다
	last_t = t
	# 콤보가 끊긴 순간을 기억한다. 되감거나 이어 하면 잊는다.
	if jump:
		broke_at = -10000
	elif own and combo>=5 and stage.stats.combo==0:
		broke_at = t
		broke_many = clampi(combo/3,3,9)
	combo = stage.stats.combo
	if level>0 and night==0.0:
		night_from = t-9000 if jump or still else t
	var fade := 1.0 if jump else step/FADE
	# 켜질 때는 주인공에게서 빛이 퍼지므로 어둠은 바로 준비한다. 동작 줄이기에서는 천천히 어두워진다.
	night = move_toward(night,float(level>0),1.0 if level>0 and not still else fade)
	gold = move_toward(gold,float(level>1),fade)
	turn = move_toward(turn,float(own and play.is_responding(t) or beats>=Kitchen.TADA),1.0 if jump else step/140.0)
	var channel: int = stage.active_channel()
	var edge: float = stage.size.y*0.32
	var frame := Cast.stage_frame(stage.size,channel,stage.live)
	var ledge: float = 43*minf(1,edge/145)
	var star := Vector2(210,edge+ledge+(stage.size.y-edge-ledge-98)*0.5)
	var lead := Vector2(94 if channel==Track.PUDDING else 210,edge-52)
	var hit := last_hit(play,t)
	var at := Vector2(210,star.y+70)
	if play.is_studio:
		# 부조정실은 모니터 뒤 벽과 콘솔이 놓인 책상을 비춘다.
		var plan: Dictionary = stage.studio_cast.layout(stage.size,play,stage.live)
		edge = plan.line
		ledge = 14.0
		star = plan.center
		lead = plan.mon.get_center()
		at = star+Vector2(0,60)
	elif channel!=Track.PUDDING:
		at = frame*IMPACT[channel]
	var fever: int = t-stage.stats.get("fever",-10000) if level>0 and not still else 9000
	var ring := fever*1.7 if fever>=0 and fever<800 else FAR
	if shown!=channel:
		swap_at = -10000 if jump or shown<0 else t
		shown = channel
	if own and not still and t-swap_at<600:
		ring = (t-swap_at)*2.0
	if own and not still and play.finish_ms>=0 and play.notes.back().hit>=0:
		# 마지막 한 방은 가장 멀리 퍼진다.
		var last: int = t-play.notes.back().hit
		if last>=0 and last<700:
			ring = last*2.2
	var dip := 0.0 if still or combo>0 or night==0.0 else 1.0-smoothstep(90,240,t-broke_at)
	if beats>=0 and not still:
		# 짠! 앞의 한 박은 숨을 죽이고, 부딪힐 때마다 식탁보가 출렁인다.
		dip = 0.9*smoothstep(1.15,1.6,beats)*float(beats<Kitchen.TADA)
		if beats>=Kitchen.TADA:
			ring = (beats-Kitchen.TADA)*play.beat_ms*2.0
		for knock in Kitchen.KNOCKS:
			if beats>=knock:
				hit = Vector2((beats-knock)*play.beat_ms,1.0 if knock==Kitchen.TADA else 0.75)
	var pulse: float = 0.0 if still else stage.beat_pulse()
	var power := 0.0 if still or hit.x>1100 or not stage.live else hit.y
	material.set_shader_parameter(&"area",stage.size)
	material.set_shader_parameter(&"edge",edge)
	material.set_shader_parameter(&"table",edge+ledge)
	material.set_shader_parameter(&"star",star)
	material.set_shader_parameter(&"lead",lead)
	material.set_shader_parameter(&"show",float(own))
	material.set_shader_parameter(&"turn",turn)
	material.set_shader_parameter(&"night",night)
	material.set_shader_parameter(&"gold",gold)
	material.set_shader_parameter(&"late",late if stage.live else 0.0)
	material.set_shader_parameter(&"spread",FAR if still else minf(FAR,(t-night_from)*1.7))
	material.set_shader_parameter(&"ring",ring)
	material.set_shader_parameter(&"dip",dip)
	material.set_shader_parameter(&"studio",float(play.is_studio))
	material.set_shader_parameter(&"beat",0.0 if still else (t-play.intro_ms)/play.beat_ms)
	material.set_shader_parameter(&"pulse",pulse)
	material.set_shader_parameter(&"bounce",0.0 if not own or stage.stats.combo<5 else pulse*(0.010+0.008*level))
	material.set_shader_parameter(&"ripple",Vector4(at.x,at.y,hit.x/1000.0,power))
