extends Control

const Catalog = preload("res://game/show_catalog.gd")
const Track = Catalog.Track

const Palette = preload("res://game/palette.gd")

# 저장하는 4:5 속보 화면. 성적과 구간 기록은 결과가 확정될 때의 값만 쓴다.
const Cutin = preload("res://game/cutin.gd")
const FONT = Cutin.FONT
const NIGHT := Palette.NEWS_NIGHT
const PAPER := Palette.LIGHT
const GOLD := Palette.NEWS_GOLD
const RED := Palette.NEWS_RED
const RESOLUTION := Vector2i(1080,1350)
const SCOOPS := [
	"숟가락 하나로 전국을 흔들다",
	"부장님도 박수 친 칼퇴의 기술",
	"떡 한 덩이, 달 궤도 진입",
	"남극 전역에 박수 주의보",
	"김밥 꼬다리까지 매진 행렬",
	"채널 돌릴 때마다 대박",
	"비밀 지킨 삐 소리, 몸값 껑충",
	"자막 한 줄에 온 가족 빵 터져",
	"해골 출연료, 주인공 추월",
	"마감 지킨 PD, 전설이 되다"]

var art: Texture2D
var title: String
var station: String
var headline: String
var figure: String
var sub: String
var tag := "속보"
var chart := "구간 성공률"
var points: Array[float] = []
var tint: Color
var flop: Control

static func duo_line(b: Dictionary) -> String:
	# 번갈아 맡은 구간의 박 수가 다르므로 성공률로 비교한다.
	var diff: int = b.p1_hits*b.p2_total-b.p2_hits*b.p1_total
	if b.p1_hits==b.p1_total and b.p2_hits==b.p2_total:
		return "환상의 호흡! PD 듀오 결성"
	if diff==0:
		return "사고도 반반… 공동 책임 선언"
	return "방송사고 주범은 %dP… “손이 미끄러져”"%(2 if diff>0 else 1)

func setup(game: BroadcastGame) -> void:
	size = RESOLUTION
	var r: Dictionary = game.scores.back()
	var id: int = game.picked()
	var rating: float = r.rating
	var ending: bool = rating>=game.Records.ENDING
	title = game.show_data().title
	tint = Color(game.show_data().base)
	station = "CH.%02d"%(id+1)
	figure = "시청률 %.1f%%"%rating
	headline = SCOOPS[id] if ending else "방송 연장 요청에 PD 식은땀"
	sub = "성공 %d / %d     최대 %d콤보"%[r.hits,r.total,r.longest]
	points = r.bar_stats.points
	if rating>=100:
		tag = "단독"
	elif rating<game.Records.NEXT:
		headline = "생방송 직후 PD 행방불명"
	elif rating<game.Records.STICKER:
		headline = "아슬아슬 생존… 다음 주도 방송"
	if game.encore_mode:
		title = "무한 앙코르"
		figure = "%d구간 돌파"%game.encore_bars
		headline = "전격 종영… 리모컨은 무사한가"
		sub = "웨이브 %d     누적 성공 %d회"%[game.encore_wave,game.encore_hits]
		chart = "마지막 웨이브"
		# 아직 치지 못한 구간은 실패로 세지 않는다.
		points = points.slice(game.encore.wave_start_bar,game.encore.wave_start_bar+game.encore.wave_passed)
		if points.is_empty():
			chart = "첫 구간에서 종영"
		ending = false
		tag = "속보"
	elif game.scores.size()>1:
		title = "다섯 편 연속 방송"
		station = "CH.01~05"
		figure = "평균 시청률 %.1f%%"%game.average("rating")
		headline = "다섯 탕 뛴 PD, 드디어 퇴근"
		sub = "다섯 편 통합     딱 맞춘 비율 %d%%"%game.accuracy()
		chart = "방송별 시청률"
		points = []
		for score in game.scores:
			points.append(score.rating)
		id = Track.REMIX
		ending = false
		tag = "특집"
	elif game.coop_mode:
		var b: Dictionary = r.bar_stats
		headline = duo_line(b)
		sub = "1P  %d / %d      2P  %d / %d"%[b.p1_hits,b.p1_total,b.p2_hits,b.p2_total]
	art = game.reward_art(Catalog.art(id,ending),ending)
	if game.flopped():
		flop = preload("res://game/ui/flop.gd").new()
		flop.setup(art)
		flop.position = Vector2(88,126)
		flop.size = Vector2(904,610)
		add_child(flop)

func line(text: String, rect: Rect2, px: int, color: Color) -> void:
	px = Cutin.fit(text,rect.size.x,px)
	draw_string(FONT,Vector2(rect.position.x,rect.get_center().y+px*0.35),text,HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,px,color)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),NIGHT)
	draw_rect(Rect2(0,112,1080,650),tint)
	var origin := Vector2(540,442)
	for i in 24:
		var a := i*TAU/24
		draw_colored_polygon([origin,origin+Vector2.from_angle(a)*700,origin+Vector2.from_angle(a+0.1)*700],Color(PAPER,0.44))
	if not flop:
		draw_texture_rect(art,Rect2(215,112,650,650),false)
	draw_rect(Rect2(0,0,1080,112),NIGHT)
	draw_rect(Rect2(32,24,208,66),RED)
	draw_circle(Vector2(68,57),12,PAPER,true,-1,true)
	line("LIVE",Rect2(88,24,132,66),50,PAPER)
	line("채널 쿵짝",Rect2(300,0,480,112),61,PAPER)
	line(station,Rect2(814,0,232,112),48,GOLD)
	draw_rect(Rect2(0,756,1080,514),NIGHT)
	draw_rect(Rect2(0,756,1080,104),PAPER)
	draw_rect(Rect2(0,756,218,104),RED)
	line(tag,Rect2(0,756,218,104),68,PAPER)
	line(title,Rect2(240,756,810,104),60,NIGHT)
	line(headline,Rect2(34,873,1012,112),85,PAPER)
	draw_line(Vector2(52,1006),Vector2(1028,1006),Color(PAPER,0.28),3)
	line(figure,Rect2(30,1024,622,178),98,GOLD)
	line(chart,Rect2(675,1016,355,60),41,PAPER)
	if not points.is_empty():
		plot()
	draw_rect(Rect2(0,1214,1080,136),Color("14131b"))
	line("현장 기록",Rect2(36,1214,214,136),50,GOLD)
	line(sub,Rect2(270,1214,774,136),57,PAPER)

func plot() -> void:
	var curve := PackedVector2Array()
	for i in points.size():
		var x := 698+310.0*i/maxi(1,points.size()-1)
		curve.append(Vector2(x,1170-clampf(points[i],0,100)*0.76))
	draw_line(Vector2(698,1170),Vector2(1008,1170),Color(PAPER,0.28),3)
	if curve.size()>1:
		draw_polyline(curve,GOLD,7,true)
	for pt in curve:
		draw_circle(pt,6,PAPER,true,-1,true)
