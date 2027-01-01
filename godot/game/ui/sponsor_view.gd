extends RefCounted

# 광고 앞뒤, 광고 없애기, 앙코르 이어하기 화면. 방송 선택과 같은 TV, 큰 단추 하나를 쓴다.
const Palette = preload("res://game/palette.gd")
const Catalog = preload("res://game/show_catalog.gd")
const TestCard = preload("res://game/test_card.gd")
const AirButton = preload("res://game/air_button.gd")
const INK := Palette.INK
const PAPER := Palette.PAPER
const RED := Palette.RED
const NIGHT := Palette.NIGHT
const SOFT := Palette.SOFT
const BROWN := Color("7a5a48")
const EDGE := 36.0
const GUARD := 0.6   # 박자를 치던 손가락이 새 단추를 누르지 않게 기다리는 시간

var game: BroadcastGame

func _init(owner: BroadcastGame) -> void:
	game = owner

# TV 아래 글판과 큰 단추의 자리. 방송 선택, 결과와 같다.
func tv(id := -1) -> Dictionary:
	var at := game.kit.tv_place()
	var k: float = 420.0/game.marks.tv[0]
	if id>=0 and not (game.menu_view.downloads and game.menu_view.downloads.missing(id)):
		var spot: int = Catalog.Track.PUDDING if id==Catalog.Track.REMIX else id
		var show = game.menu_view.sample(spot)
		game.stage.setup(spot,show,false)
		game.stage.refresh(2900,show.live_result(2900))
	else:
		game.kit.put(TestCard.new(),game.hud.screen.grow(6))
	game.kit.tv_body(at)
	return {"middle":at.y+(game.marks.dial[1]-20)*k,"row":at.y+game.marks.tv[1]*k+24}

func line(value: String, y: float, px: int, color := INK) -> Label:
	var label = game.kit.side_words(value,y,px,color)
	label.size.x = 420-2*EDGE
	return label

func links(items: Array, y: float) -> void:
	for i in items.size():
		var link = game.kit.small_link(items[i][0],Rect2(210+(i-(items.size()-1)/2.0)*140-60,y,120,48),items[i][1])
		game.hud[items[i][2]] = link

func break_ui() -> void:
	var sponsor = game.sponsor
	if sponsor.step=="before":
		# 누를 것을 두지 않는다. 곧 뜰 광고를 잘못 누르는 일도 없다.
		var spot := tv()
		line("잠시 광고",spot.middle-18,42)
		line("끝나면 %s 이어져요"%subject(sponsor.upcoming_name()),spot.middle+34,20)
		return
	var spot := tv(sponsor.next_id)
	line("다음 방송",spot.middle-56,16,BROWN)
	line(sponsor.upcoming_name(),spot.middle-18,42)
	if sponsor.suggests():
		game.hud.shop = game.result_view.line_link("광고 없이 계속하기  %s  >"%sponsor.link.price(),spot.middle+34,sponsor.shop)
	else:
		line("기다려 줘서 고마워요!",spot.middle+34,20)
	game.hud.go = game.kit.button_icon(game.kit.button("방송 시작",Rect2(EDGE,spot.row,420-2*EDGE,64),sponsor.resume,RED,24),AirButton.Icon.PLAY)
	var items := [["방송 선택",game.menu_view.home.bind(game.picked()),"home"]]
	if not sponsor.owned and sponsor.link.sells() and not sponsor.suggests():
		items.push_front(["광고 없애기",sponsor.shop,"shop"])
	links(items,spot.row+68)

# 받침이 있으면 '이', 없으면 '가'.
func subject(name: String) -> String:
	var code := name.unicode_at(name.length()-1)-0xAC00
	return name+("이" if code>=0 and code<11172 and code%28>0 else "가")

func shop_ui() -> void:
	var sponsor = game.sponsor
	var spot := tv(Catalog.Track.PENGUIN if sponsor.owned else Catalog.Track.PUDDING)
	line("고마워요!" if sponsor.owned else "광고 없애기",spot.middle-28,42)
	line("이제 광고 없이 방송만 나와요" if sponsor.owned else "한 번만 결제하면 광고가 계속 없어요",spot.middle+12,20)
	game.hud.note = line(sponsor.note if sponsor.note!="" else "앙코르 이어하기도 기다리지 않아요",spot.middle+40,16,RED.darkened(0.16) if sponsor.note!="" else BROWN)
	var place := Rect2(EDGE,spot.row,420-2*EDGE,64)
	if sponsor.owned:
		game.hud.done = game.kit.button_icon(game.kit.button("좋아요",place,sponsor.close_shop,RED,24),AirButton.Icon.HEART)
		return
	var price: String = sponsor.link.price()
	var caption := "처리하고 있어요" if sponsor.busy else "스토어 다시 연결" if price=="" else "%s에 없애기"%price
	game.hud.buy = game.kit.button(caption,place,sponsor.buy,Palette.DUSK if sponsor.busy else RED,24)
	if not sponsor.busy and price=="":
		game.kit.button_icon(game.hud.buy,AirButton.Icon.RETRY)
	links([["구매 복원",sponsor.restore,"restore"],["다음에",sponsor.close_shop,"close"]],spot.row+68)
	for key in ["buy","restore","close"]:
		game.hud[key].disabled = sponsor.busy

func offer_ui() -> void:
	var sponsor = game.sponsor
	var passed: int = sponsor.fall.passed
	var short: int = int(game.records.best(Catalog.ENCORE,"bars"))-passed
	game.kit.panel(Rect2(Vector2.ZERO,game.board.size),Color("191b2ea8"),0,0)
	var card = game.kit.panel(Rect2(22,0,376,10),PAPER,24,0)
	game.kit.words("강제 종영 위기!",24,40,27,NIGHT)
	game.kit.words("%d구간"%passed,70,60,42)
	game.kit.words("최고 기록까지 %d구간 남았어요"%short if short>0 else "지금 끝내도 최고 기록이에요!" if short<0 else "한 구간만 더 넘기면 최고 기록!",134,30,20)
	game.hud.accept = game.kit.button_icon(game.kit.button("바로 이어하기" if sponsor.owned else "광고 보고 이어하기",Rect2(46,184,328,64),sponsor.accept,RED,24),AirButton.Icon.HEART)
	game.hud.note = game.kit.words(sponsor.note if sponsor.note!="" else "목숨 하나로, 틀린 구간부터 한 번만",254,26,16,RED.darkened(0.16) if sponsor.note!="" else INK)
	game.hud.decline = game.kit.button("여기서 끝내기",Rect2(46,292,328,54),sponsor.decline,SOFT,20)
	game.kit.settle(card,346)
	var guarded := [game.hud.accept,game.hud.decline]
	for b in guarded:
		b.disabled = true
	card.create_tween().tween_callback(func():
		for b in guarded:
			b.disabled = false).set_delay(GUARD)
