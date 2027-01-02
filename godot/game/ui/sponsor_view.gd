extends RefCounted

# 광고 앞뒤, 광고 없애기, 앙코르 이어하기 화면. 방송 선택과 같은 TV, 큰 단추 하나를 쓴다.
const Palette = preload("res://game/palette.gd")
const I18n = preload("res://game/i18n.gd")
const Catalog = preload("res://game/show_catalog.gd")
const TestCard = preload("res://game/test_card.gd")
const AirButton = preload("res://game/air_button.gd")
const INK := Palette.INK
const PAPER := Palette.PAPER
const GOLD := Palette.GOLD
const RED := Palette.RED
const NIGHT := Palette.NIGHT
const SOFT := Palette.SOFT
const LIGHT := Palette.LIGHT
const BROWN := Color("7a5a48")
const EDGE := 36.0
const GUARD := 0.6   # 박자를 치던 손가락이 새 단추를 누르지 않게 기다리는 시간

class TicketMeter extends Control:
	const COMPACT_FROM := 10
	var filled := 0
	var slots := 0
	var multiplier := ""

	func setup(total: int, capacity: int) -> void:
		multiplier = "× %d"%total if total>=COMPACT_FROM else ""
		filled = 1 if multiplier else total
		slots = 1 if multiplier else maxi(capacity,total)
		custom_minimum_size = Vector2(144,26)
		queue_redraw()

	func _draw() -> void:
		var gap := 6.0 if slots<=5 else 3.0
		var w := minf(24.0,(size.x-gap*(slots-1))/slots)
		var h := 16.0
		var y := (size.y-h)*0.5
		var x := 0.0
		if multiplier:
			var width := Palette.FONT.get_string_size(multiplier,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x
			x = size.x-width-w-8
			draw_string(Palette.FONT,Vector2(x+w+8,size.y-5),multiplier,HORIZONTAL_ALIGNMENT_LEFT,-1,22,Palette.INK)
		for i in slots:
			var rect := Rect2(x+i*(w+gap),y,w,h)
			var box := StyleBoxFlat.new()
			var active := i<filled
			box.bg_color = Palette.GOLD if active else Palette.SOFT
			box.set_corner_radius_all(5)
			box.set_border_width_all(2 if active else 1)
			box.border_color = Palette.INK if active else Color(Palette.INK,0.22)
			draw_style_box(box,rect)
			if active:
				# 작은 티켓 눈금선
				var notch := rect.position.x+w*0.3
				draw_line(Vector2(notch,rect.position.y+4),Vector2(notch,rect.end.y-4),Color(Palette.INK,0.28),1.5)

var game: BroadcastGame

func _init(owner: BroadcastGame) -> void:
	game = owner

# TV 아래 글판과 큰 단추의 자리. 방송 선택, 결과와 같다.
func tv(id := -1) -> Dictionary:
	var at := game.kit.tv_place()
	var k: float = 420.0/game.marks.tv[0]
	if game.screen==game.Mode.SHOP:
		pass_screen()
	elif id>=0 and not (game.menu_view.downloads and game.menu_view.downloads.missing(id)):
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
		line(tr("AD_BREAK"),spot.middle-18,42)
		line(tr("AD_BREAK_NEXT").format({"name":subject(sponsor.upcoming_name())}),spot.middle+34,20)
		return
	var spot := tv(sponsor.next_id)
	line(tr("AD_DONE"),spot.middle-56,16,BROWN)
	line(sponsor.upcoming_name(),spot.middle-18,42)
	if sponsor.suggests():
		game.hud.shop = game.result_view.line_link(tr("AD_REMOVE_PRICE").format({"price":sponsor.link.price()}),spot.middle+34,sponsor.shop)
	else:
		line(tr("AD_THANKS"),spot.middle+34,20)
	game.hud.go = game.tickets.attach(game.kit.button(tr("MENU_START"),Rect2(EDGE,spot.row,420-2*EDGE,64),Callable(),RED,24),sponsor.resume,AirButton.Icon.PLAY)
	var items := [[tr("UI_CHANNELS"),game.menu_view.home.bind(game.picked()),"home"]]
	if not sponsor.owned and sponsor.link.sells() and not sponsor.suggests():
		items.push_front([tr("AD_REMOVE"),sponsor.shop,"shop"])
	links(items,spot.row+68)

# 받침이 있으면 앞의 조사, 없으면 뒤의 조사를 붙인다. 조사가 없는 언어는 둘 다 비어 있다.
func subject(name: String) -> String:
	var code := name.unicode_at(name.length()-1)-0xAC00
	return name+I18n.chunks("JOSA_SUBJECT",2)[0 if code>=0 and code<11172 and code%28>0 else 1]

func pass_sticker(index: int, rect: Rect2) -> TextureRect:
	var art := game.kit.picture(index,rect)
	if index==Catalog.GROUP_PHOTO:
		# 이 스티커의 왼쪽 날개는 시트의 512칸 경계보다 조금 더 나온다.
		(art.texture as AtlasTexture).region = Rect2(1012,519,520,492)
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	elif index==Catalog.Track.PENGUIN:
		# 작게 그릴 때 오른쪽 칸의 김밥 테두리가 섞이지 않게 한다.
		(art.texture as AtlasTexture).region = Rect2(8,524,490,490)
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.pivot_offset = art.size/2
	return art

# 무제한 구매 전후에 같은 출연진이 반긴다. 플레이 중인 무대는 그대로 둔다.
func pass_screen() -> void:
	var kit := game.kit
	var screen: Rect2 = game.hud.screen
	var backdrop := GradientTexture2D.new()
	backdrop.gradient = Gradient.new()
	backdrop.gradient.colors = PackedColorArray([Palette.DUSK.lightened(0.28),NIGHT])
	backdrop.fill = GradientTexture2D.FILL_RADIAL
	backdrop.fill_from = Vector2(0.5,0.72)
	backdrop.fill_to = Vector2(1.15,0.72)
	var sky := kit.put(TextureRect.new(),screen.grow(6)) as TextureRect
	sky.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sky.texture = backdrop
	var logo := kit.put(TextureRect.new(),Rect2(screen.position+Vector2(105,12),Vector2(138,46))) as TextureRect
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.texture = load(preload("res://game/ui/title_logo.gd").ART)
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for item in [
		[Catalog.GROUP_PHOTO,96,62,156,-6],
		[Catalog.Track.PENGUIN,10,96,116,-12],
		[Catalog.Track.OFFICE,220,94,116,12],
	]:
		var art := pass_sticker(item[0],Rect2(screen.position+Vector2(item[1],item[2]),Vector2.ONE*item[3]))
		art.rotation_degrees = item[4]

func shop_ui() -> void:
	var sponsor = game.sponsor
	var spot := tv()
	line(tr("SHOP_THANKS") if sponsor.owned else tr("TICKET_PASS"),spot.middle-36,38)
	line(tr("SHOP_PITCH"),spot.middle+7,20)
	var encore := tr("SHOP_ENCORE").format({"n":int(sponsor.WORTH)})
	game.hud.note = line(sponsor.note if sponsor.note!="" else encore,spot.middle+39,16,RED.darkened(0.28) if sponsor.note!="" else BROWN)
	var place := Rect2(EDGE,spot.row,420-2*EDGE,64)
	if sponsor.owned:
		game.hud.done = game.kit.button_icon(game.kit.button(tr("UI_NICE"),place,sponsor.close_shop,RED,24),AirButton.Icon.HEART)
		return
	var price: String = sponsor.link.price()
	var caption := tr("STORE_BUSY") if sponsor.busy else tr("STORE_RETRY") if price=="" else tr("SHOP_BUY").format({"price":price})
	game.hud.buy = game.kit.button(caption,place,sponsor.buy.bind(price),Palette.DUSK if sponsor.busy else RED,23)
	if not sponsor.busy and price=="":
		game.kit.button_icon(game.hud.buy,AirButton.Icon.RETRY)
	links([[tr("SHOP_RESTORE"),sponsor.restore,"restore"],[tr("UI_LATER"),sponsor.close_shop,"close"]],spot.row+68)
	for key in ["buy","restore","close"]:
		game.hud[key].disabled = sponsor.busy

# 코인이 있거나 살 수 있으면 코인이 큰 단추다. 앙코르에서는 광고나 무제한 혜택도 그 아래에 그대로 둔다.
func offer_ui() -> void:
	var sponsor = game.sponsor
	var spot: Dictionary = sponsor.fall
	var encore := spot.has("passed")
	var coin: bool = game.coins.can_offer()
	var free: bool = encore and sponsor.can_revive(spot.passed)
	game.kit.panel(Rect2(Vector2.ZERO,game.board.size),Color("191b2ea8"),0,0)
	var card = game.kit.panel(Rect2(22,0,376,10),PAPER,24,0)
	game.kit.words(tr("OFFER_TITLE") if encore else tr("OFFER_RETAKE"),24,40,27,NIGHT)
	var tip: String = spot.get("tip","")
	if encore:
		var short: int = int(game.records.best(Catalog.ENCORE,"bars"))-int(spot.passed)
		tip = tr_n("OFFER_SHORT","OFFER_SHORT",int(short)).format({"n":int(short)}) if short>0 else tr("OFFER_BEST") if short<0 else tr("OFFER_ONE")
	game.kit.words(tr("UNIT_BARS").format({"n":int(spot.passed)}) if encore else spot.label,70,60,42)
	game.kit.words(tip,134,30,20)
	var y := 184.0
	var guarded: Array[Button] = []
	if coin:
		var held: int = game.coins.count()
		game.hud.coin = game.kit.button(tr("OFFER_COIN").format({"n":game.coins.COST}),Rect2(46,y,328,76),game.coins.use,RED,24)
		game.hud.coin_note = game.kit.button_note(game.hud.coin,tr("OFFER_COIN_NOTE").format({"n":held}) if held>=game.coins.COST else tr("OFFER_COIN_EMPTY"))
		guarded.append(game.hud.coin)
		game.hud.coin_left = game.kit.words(tr("OFFER_COIN_LEFT").format({"max":game.coins.LIMIT, "n":game.coins.left()}),y+82,26,16)
		y += 120
	if free:
		game.hud.accept = game.kit.button_icon(game.kit.button(tr("OFFER_GO") if sponsor.owned else tr("OFFER_AD"),Rect2(46,y,328,54 if coin else 64),sponsor.accept,LIGHT if coin else RED,20 if coin else 24),AirButton.Icon.HEART)
		guarded.append(game.hud.accept)
		y += 60 if coin else 70
	if free or sponsor.note!="":
		game.hud.note = game.kit.words(sponsor.note if sponsor.note!="" else tr("OFFER_NOTE"),y,26,16,RED.darkened(0.16) if sponsor.note!="" else INK)
		y += 38
	game.hud.decline = game.kit.button(tr("OFFER_END"),Rect2(46,y,328,54),sponsor.decline,SOFT,20)
	guarded.append(game.hud.decline)
	game.kit.settle(card,y+54)
	for b in guarded:
		b.disabled = true
	card.create_tween().tween_callback(func():
		for b in guarded:
			b.disabled = false).set_delay(GUARD)

# 보던 화면 위에 띄우는 카드 창. 바깥을 누르면 닫히고, 결제 중에는 닫히지 않는다.
func sheet(close: Callable, locked: bool) -> Dictionary:
	var kit := game.kit
	var root := kit.put(Control.new(),Rect2(Vector2.ZERO,game.board.size))
	root.mouse_filter = Control.MOUSE_FILTER_STOP

	# 현재 화면 전체 영역(넓은 비율의 좌우 여백 포함)을 정확히 덮는다.
	var viewport_rect := Rect2(Vector2.ZERO,game.board.size)
	if game.board.scale.x>0 and game.board.scale.y>0:
		viewport_rect = Rect2(-game.board.position/game.board.scale,game.size/game.board.scale).grow(4)
	var scrim := ColorRect.new()
	scrim.color = Color(Palette.NEWS_NIGHT,0.78)
	scrim.position = viewport_rect.position
	scrim.size = viewport_rect.size
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(scrim)

	var cover := Button.new()
	cover.position = viewport_rect.position
	cover.size = viewport_rect.size
	cover.focus_mode = Control.FOCUS_NONE
	cover.accessibility_name = tr("UI_CLOSE")
	for state in ["normal","hover","pressed","disabled"]:
		cover.add_theme_stylebox_override(state,kit.empty)
	cover.pressed.connect(close)
	cover.disabled = locked
	root.add_child(cover)

	var center := CenterContainer.new()
	center.size = game.board.size
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size.x = 384
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.add_theme_stylebox_override("panel",kit.card_box(26,0))
	center.add_child(card)

	var margin := MarginContainer.new()
	for side in ["top","bottom","left","right"]:
		margin.add_theme_constant_override("margin_"+side,int(kit.PAD))
	card.add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",12)
	margin.add_child(column)
	return {"root":root,"card":card,"column":column}

# 시청권 충전·관리 모달. 결과·홈·설정 어느 화면 위에도 같은 카드 디자인으로 띄운다.
func ticket_modal(reason: String, animate := true) -> void:
	var kit := game.kit
	var sponsor = game.sponsor
	var tickets = game.tickets
	var locked: bool = sponsor.busy or sponsor.showing!=""
	var made := sheet(tickets.close_modal,locked)
	var card: PanelContainer = made.card
	var column: VBoxContainer = made.column
	game.hud.ticket_modal = made.root
	game.hud.ticket_card = card

	var header := kit.row_pair(column)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation",0)
	header.add_child(titles)
	var goal := retry_goal() if reason=="empty" else ""
	var title := tr("TICKET_ASK") if reason=="empty" else tr("TICKET_MANAGE")
	if goal:
		title = tr("TICKET_ASK_SHOW").format({"name":game.shows[game.channel].short})
	var heading := kit.row_text(titles,title,28,34 if goal else 48)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	if goal:
		var hint := kit.row_text(titles,goal,15,22)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		hint.add_theme_color_override("font_color",BROWN)
	var dismiss := kit.row_button(header,tr("UI_CLOSE"),tickets.close_modal,SOFT,18,48)
	dismiss.size_flags_horizontal = Control.SIZE_FILL
	dismiss.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dismiss.custom_minimum_size.x = 72
	dismiss.disabled = locked
	game.hud.ticket_close = dismiss

	if tickets.unlimited():
		pass_panel(column,true,false,animate)
		var ok := kit.row_button(column,tr("UI_NICE"),tickets.close_modal,RED,22,58)
		kit.button_icon(ok,AirButton.Icon.HEART)
	else:
		balance_panel(column)
		game.notices.row(column)
		if sponsor.ticket_note!="":
			var feedback := kit.row_text(column,sponsor.ticket_note,15,24)
			feedback.add_theme_color_override("font_color",NIGHT if sponsor.ticket_note_ok else RED.darkened(0.28))
			game.hud.ticket_note = feedback
		if sponsor.link.sells():
			pass_panel(column,false,locked,animate)
			pack_button(column,locked)
		if sponsor.can_refill_ad():
			var ad := kit.row_button(column,tr("TICKET_AD").format({"n":int(tickets.AD_REWARD)}),sponsor.watch_ticket_ad,LIGHT,20,58)
			kit.button_icon(ad,AirButton.Icon.PLAY)
			ad.disabled = locked
			game.hud.ticket_ad = ad
		refresh_ticket_modal()
	if animate:
		card.size = card.get_combined_minimum_size()
		kit.arrive(card)

# 1인 정규 방송 결과에서만 홈에 나온 다음 목표를 다시 보여 준다.
func retry_goal() -> String:
	if game.screen!=game.Mode.RESULT or game.session.kind!=Catalog.Kind.STANDARD:
		return ""
	if game.coop_mode or game.scores.size()!=1 or game.play.watch or game.records.save_error or game.offbeat:
		return ""
	if game.records.best(game.channel)>=game.Records.ENDING:
		return ""
	return game.menu_view.goal(game.channel)

# 0장에서 충전하면 보던 화면을 다시 누를 수 있도록, 안내는 입력을 받지 않는다.
func notice(message: String) -> void:
	var kit := game.kit
	var y := 74.0
	if game.hud.get("screen") is Rect2:
		y = game.hud.screen.position.y+12
	if game.hud.has("photo_toast") and game.hud.photo_toast.visible:
		y = maxf(y,game.hud.photo_toast.get_rect().end.y+10)
	var toast := kit.words(message,y,48,19,INK,68,284)
	var style := kit.box(GOLD,16,2)
	style.shadow_color = Color(NIGHT,0.28)
	style.shadow_size = 6
	style.shadow_offset = Vector2(0,4)
	toast.add_theme_stylebox_override("normal",style)
	var tween := toast.create_tween()
	if not game.stage.reduced:
		tween.tween_property(toast,"position:y",y,0.24).from(y-14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(1.8)
	if not game.stage.reduced:
		tween.tween_property(toast,"modulate:a",0.0,0.18)
	tween.tween_callback(toast.queue_free)

func balance_panel(column: VBoxContainer) -> void:
	var kit := game.kit
	var plate := PanelContainer.new()
	var style := kit.box(LIGHT,18,0)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	plate.add_theme_stylebox_override("panel",style)
	column.add_child(plate)
	var status := VBoxContainer.new()
	plate.add_child(status)
	var top := kit.row_pair(status)
	var count_label := kit.row_text(top,"",24,30)
	count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	game.hud.ticket_count = count_label
	var meter := TicketMeter.new()
	meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(meter)
	game.hud.ticket_meter = meter
	var timer_label := kit.row_text(status,"",16,22)
	timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	timer_label.add_theme_color_override("font_color",BROWN)
	game.hud.ticket_timer = timer_label

# 판매 중일 때는 아래 절취선에 가격과 상세 단추를 놓는다.
func pass_panel(column: VBoxContainer, owned: bool, locked: bool, animate: bool) -> void:
	var kit := game.kit
	var panel := PanelContainer.new()
	var style := kit.box(NIGHT,20,0)
	style.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel",style)
	column.add_child(panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation",12)
	panel.add_child(content)
	var top := kit.row_pair(content)
	top.add_theme_constant_override("separation",0)
	var copy := VBoxContainer.new()
	copy.alignment = BoxContainer.ALIGNMENT_CENTER
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.add_theme_constant_override("separation",0)
	top.add_child(copy)
	var tag := kit.row_text(copy,tr("PASS_ACTIVE") if owned else tr("TICKET_PASS"),16,26)
	tag.add_theme_stylebox_override("normal",kit.box(GOLD,13,0))
	tag.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	tag.custom_minimum_size.x = 116
	var first := kit.row_text(copy,tr("PASS_NO_ADS"),30,44)
	first.add_theme_color_override("font_color",LIGHT)
	first.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var second := kit.row_text(copy,tr("PASS_ENDLESS"),35,35)
	second.add_theme_color_override("font_color",Palette.NEWS_GOLD)
	second.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	pass_art(top,animate)
	if owned:
		return
	var seam := Control.new()
	seam.custom_minimum_size.y = 2
	content.add_child(seam)
	seam.draw.connect(func():
		seam.draw_dashed_line(Vector2(0,1),Vector2(seam.size.x,1),Color(LIGHT,0.42),1.5,5.0)
		for x in [-16,seam.size.x+16]:
			seam.draw_circle(Vector2(x,1),8,PAPER,true,-1,true))
	var bottom := kit.row_pair(content)
	var price: String = game.sponsor.link.price()
	var terms := VBoxContainer.new()
	terms.size_flags_horizontal = Control.SIZE_EXPAND_FILL   # 없으면 자동 줄바꿈 글이 한 글자 폭으로 줄어든다
	terms.add_theme_constant_override("separation",0)
	terms.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_child(terms)
	var once := kit.row_text(terms,tr("PASS_ONCE"),16,21)
	once.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	once.add_theme_color_override("font_color",GOLD)
	if price!="":
		var amount := kit.row_text(terms,price,25,30)
		amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		amount.add_theme_color_override("font_color",LIGHT)
	var more := kit.row_button(bottom,tr("PASS_MORE"),game.sponsor.shop,RED,21,56)
	more.accessibility_name = tr("PASS_A11Y").format({"price":price})
	more.disabled = locked
	game.hud.ticket_remove_ads = more

func pass_art(parent: Container, animate: bool) -> void:
	var emblem := Control.new()
	emblem.custom_minimum_size = Vector2(164,132)
	parent.add_child(emblem)
	var wings := pass_sticker(Catalog.GROUP_PHOTO,Rect2(6,-2,132,132))
	wings.reparent(emblem,false)
	wings.rotation_degrees = -10
	var guest := pass_sticker(Catalog.Track.PENGUIN,Rect2(84,51,84,84))
	guest.reparent(emblem,false)
	guest.rotation_degrees = 10
	if animate and not game.stage.reduced:
		var flight := wings.create_tween()
		flight.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		flight.tween_property(wings,"rotation_degrees",-10.0,0.38).from(12.0)
		flight.parallel().tween_property(wings,"scale",Vector2.ONE,0.38).from(Vector2.ONE*0.72)
		guest.create_tween().tween_property(guest,"position:y",51.0,0.32).from(70.0).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func pack_button(column: VBoxContainer, locked: bool) -> void:
	var sponsor = game.sponsor
	var price: String = sponsor.link.pack_price()
	var pack := price_button(column,tr("TICKET_PACK").format({"n":int(game.tickets.PACK_COUNT)}),price,sponsor.buy_ticket_pack.bind(price),locked)
	game.hud.ticket_pack = pack
	if pack.has_meta("preview"):
		game.hud.ticket_preview = pack.get_meta("preview")

# 소모성 상품 한 줄. 절취선 오른쪽은 스토어 가격, 왼쪽은 구매 수량과 구매 후 잔액이다.
func price_button(column: VBoxContainer, caption: String, price: String, action: Callable, locked: bool) -> Button:
	var kit := game.kit
	var busy: bool = game.sponsor.busy
	if busy or price=="":
		caption = tr("STORE_BUSY") if busy else tr("STORE_RETRY")
	var pack := kit.row_button(column,caption,action,Palette.DUSK if busy else GOLD,22,72)
	pack.disabled = locked
	if busy or price=="":
		return pack
	var price_tag := kit.words(price,0,0,22,INK)
	price_tag.reparent(pack,false)
	pack.accessibility_description = price
	var stub := maxf(128,price_tag.get_combined_minimum_size().x+32)
	price_tag.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	price_tag.offset_left = -stub
	price_tag.offset_bottom = -4
	var preview := kit.button_note(pack,"")
	preview.offset_right = -stub
	pack.set_meta("preview",preview)
	for state in ["normal","hover","pressed","disabled"]:
		var style := pack.get_theme_stylebox(state)
		style.content_margin_right = stub
	pack.draw.connect(func():
		var x := pack.size.x-stub
		pack.draw_dashed_line(Vector2(x,10),Vector2(x,pack.size.y-10),Color(INK,0.36),1.5,4.0)
		for y in [0,pack.size.y]:
			pack.draw_circle(Vector2(x,y),6,PAPER,true,-1,true))
	return pack

func refresh_ticket_modal(now := int(Time.get_unix_time_from_system())) -> void:
	if not game.hud.has("ticket_count") or not is_instance_valid(game.hud.ticket_count):
		return
	var tickets = game.tickets
	var total: int = tickets.left(now)
	var wait: int = tickets.next_in(now)
	game.hud.ticket_meter.setup(total,tickets.CAPACITY)
	game.hud.ticket_count.text = tr("TICKET_OWNED").format({"n":total})
	var minutes := int(tickets.INTERVAL/60.0)
	if wait>0:
		game.hud.ticket_timer.text = tr("TICKET_FREE_IN").format({"time":tickets.clock_text(wait), "min":minutes, "max":int(tickets.CAPACITY)})
	else:
		game.hud.ticket_timer.text = tr("TICKET_FREE_RULE").format({"max":int(tickets.CAPACITY), "min":minutes})
	if game.hud.has("ticket_preview"):
		var preview := tr("TICKET_AFTER").format({"n":int(total+tickets.PACK_COUNT)})
		game.hud.ticket_preview.text = preview
		game.hud.ticket_pack.accessibility_name = game.hud.ticket_pack.text+" · "+preview
