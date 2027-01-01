extends RefCounted

const I18n = preload("res://game/i18n.gd")
const P = preload("res://game/palette.gd")
const EditionArt = preload("res://game/ui/edition_art.gd")
const Goals = preload("res://game/goals.gd")
const Book = preload("res://game/shorts_book.gd")
const AirButton = preload("res://game/air_button.gd")

static func render(game: BroadcastGame, show) -> void:
	var kit := game.kit
	var y := floorf((game.board.size.y-734)/2)
	var id: int = show.episode
	var total: int = show.stars()
	var lineup: Array = show.SHOWS[id]
	var done: bool = show.finished
	var mark: bool = Book.read(game.records,Book.DAY)==show.date
	var top := y-40 if done else y
	if not done:
		kit.words(I18n.t("SHORTS_TITLE"),y,49,36,P.LIGHT)
	var selected_today: bool = id==show.today
	var title := I18n.t("SHORTS_TODAY").format({"n":int(show.today+1)})+(I18n.t("SHORTS_STAMP_GOT") if mark else I18n.t("SHORTS_STAMP_GOAL"))
	if not selected_today and not done:
		title = I18n.t("SHORTS_START_1") if id==0 and total==0 else (I18n.t("SHORTS_BONUS") if id==show.BONUS else I18n.t("SHORTS_PICKED").format({"n":id+1}))
	if done:
		game.result_view.back_link(I18n.t("SHORTS_TITLE"))
		var stamp := kit.words(title,kit.header_y(),50,16,P.GOLD,150,246)
		stamp.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	else:
		kit.words(title,top+46,27,18,P.GOLD)
	var tabs := []
	for i in 7:
		var current: bool = i==id
		var won: int = Goals.earned(show.best(i)/10.0)
		var x := 30+i*52
		var caption := I18n.t("SHORTS_TAB").format({"n":i+1})
		var rect := Rect2(x,top+95,48,48)
		var tab := kit.menu_link(caption,rect,show.select.bind(i)) if done and not current else kit.button(caption,rect,show.select.bind(i),P.GOLD if current else P.DUSK,18)
		tab.accessibility_name = I18n.t("SHORTS_TAB_A11Y").format({"n":i+1, "name":I18n.t(show.TITLES[i]), "stars":int(won)})
		if i==show.today:
			tab.accessibility_name = I18n.t("SHORTS_TAB_TODAY").format({"name":tab.accessibility_name})
		if current:
			tab.accessibility_name = I18n.t("UI_ROW_SELECTED").format({"name":tab.accessibility_name})
		tabs.append(tab)
		if i==show.today:
			var tag := kit.words(I18n.t("SHORTS_TODAY_TAG"),top+74,20,14,P.NIGHT,x+3,42)
			tag.add_theme_stylebox_override("normal",kit.box(P.MINT,8,0))
		var progress := Goals.new(won,false)
		progress.crownless = true
		if won==0:
			progress.modulate.a = 0.62
		kit.put(progress,Rect2(x+2,top+151,45,18))
	game.hud.episodes = tabs
	var hint: String
	if done:
		kit.panel(Rect2(18,top+184,384,368),P.PAPER,26,0)
		game.hud.heading = kit.words(show.TITLES[id],top+196,36,25)
		var intro: String = show.CHERRY[show.landing] if id==0 else (show.GOOD[id] if show.score>=700 else show.OOPS[id])
		kit.words(intro,top+232,26,17)
		var lowest := recap(game,show,lineup,top+268)
		hint = show.TIPS[lineup[lowest]]
		if show.score==1000:
			hint = I18n.t("SHORTS_ALL_HIT")
		elif id==0:
			hint = I18n.t("SHORTS_LAND_2") if show.landing==2 else I18n.t("SHORTS_LAND_1") if show.landing==1 else I18n.t("SHORTS_LAND_3")
		if show.stamped:
			hint = I18n.t("SHORTS_STAMPED")
		if show.unlocked:
			hint = I18n.t("SHORTS_UNLOCKED")
		if game.records.save_error:
			hint = I18n.t("NEWS_SAVE_FAIL_RECORD")
	else:
		kit.panel(Rect2(25,y+184,370,328),P.PAPER,27,0)
		kit.words(show.TITLES[id],y+202,41,27)
		var intro: String = show.HOOKS[id] if id!=1 else show.ARRIVALS[Book.read(game.records,Book.LANDING)]
		kit.words(intro,y+244,27,18)
		var step := minf(108,333.0/lineup.size())
		var side := minf(step-4,100) if lineup.size()>1 else 114.0
		var seconds := 0.0
		for i in lineup.size():
			var actor: int = lineup[i]
			seconds += 24.0*60.0/game.shows[actor].bpm
			var mid := 210.0+step*(i-(lineup.size()-1)*0.5)
			var photo := kit.picture(actor,Rect2(mid-side/2,y+329-side/2,side,side))
			photo.pivot_offset = photo.size/2
			photo.rotation_degrees = (-5 if i%2==0 else 5) if lineup.size()>1 else 0
			kit.words(game.shows[actor].short,y+386,26,17,P.INK,mid-step/2,step)
		kit.panel(Rect2(51,y+422,318,2),P.SOFT,1,0)
		var top_score: int = show.best(id)
		var rec := I18n.t("SHORTS_BEST").format({"pct":"%.1f"%(top_score/10.0)}) if top_score>0 else I18n.t("SHORTS_UNTRIED")
		kit.words(I18n.t("SHORTS_FACTS").format({"n":lineup.size(), "sec":roundi(seconds), "rec":rec}),y+435,30,20)
		hint = I18n.t("SHORT_TIP_PUDDING") if id==0 else I18n.t("SHORTS_TIP_RELAY")
	kit.words(hint,y+468,28,17)
	var bonus: bool = total>=show.UNLOCK
	if bonus:
		game.hud.bonus = kit.button(I18n.t("SHORTS_BONUS_BUTTON").format({"pct":"%.1f"%(show.best(show.BONUS)/10.0)}),Rect2(36,y+529,348,48),show.select.bind(show.BONUS),P.DUSK,18)
	else:
		kit.words(I18n.tn("SHORTS_MORE_STARS",int(show.UNLOCK-total)).format({"n":int(show.UNLOCK-total)}),y+526,30,17,P.LIGHT)
		kit.panel(Rect2(60,y+561,236,9),P.DUSK,5,0)
		kit.words("%d / %d"%[total,show.UNLOCK],y+552,24,16,P.GOLD,298,70)
		if total>0:
			kit.panel(Rect2(60,y+561,236.0*total/show.UNLOCK,9),P.GOLD,5,0)
	var box := Rect2(36,y+593,348,64)
	var absent: int = show.missing(id)
	var action := I18n.t("SHORTS_BONUS_START") if id==show.BONUS else I18n.t("SHORTS_START").format({"n":id+1})
	if absent>=0:
		action = I18n.t("SHORTS_GET").format({"name":game.shows[absent].short})
	if done:
		action = I18n.t("SHORTS_RETAKE")
		var next: int = show.BONUS if show.unlocked else ((id+1)%7 if id<7 else 0)
		var label := I18n.t("SHORTS_ALL_HANDS") if next==show.BONUS else I18n.t("SHORTS_SEE").format({"n":next+1})
		game.hud.shoot = game.tickets.attach(kit.button(action,box,Callable(),P.RED,24),show.start)
		game.hud.home = game.result_view.footer_link(box.position.y,0,2,I18n.t("UI_CHANNELS"),show.close)
		game.hud.next_show = game.result_view.footer_link(box.position.y,1,2,label,show.select.bind(next))
		return
	elif absent>=0:
		game.hud.shoot = kit.button_icon(kit.button(action,box,show.start.bind(true),P.RED,22),AirButton.Icon.PLAY)
	else:
		game.hud.shoot = game.tickets.attach(kit.button(action,box,Callable(),P.RED,22),show.start.bind(true),AirButton.Icon.PLAY)
	if not selected_today:
		game.hud.home = kit.button(I18n.t("UI_CHANNELS"),Rect2(36,y+669,116,48),show.close,P.DUSK,17)
		var daily := I18n.t("SHORTS_DAILY").format({"n":int(show.today+1)}) if mark else I18n.t("SHORTS_DAILY_STAMP").format({"n":int(show.today+1)})
		game.hud.daily = kit.button(daily,Rect2(160,y+669,224,48),show.select.bind(show.today),P.DUSK,17)
		game.hud.daily.add_theme_color_override("font_color",P.MINT)
	else:
		game.hud.home = kit.button(I18n.t("SHORTS_HOME"),Rect2(125,y+669,170,48),show.close,P.DUSK,17)

# 가장 마지막에 방송한 무대를 그대로 쓰고, 아래에는 방송 순서대로 장면별 기록을 붙인다.
static func recap(game: BroadcastGame, show, lineup: Array, y: float) -> int:
	var kit := game.kit
	var rating: float = show.score/10.0
	var art := EditionArt.new(game,lineup.back(),"",rating>=70,rating<50)
	var panel := kit.panel(Rect2(42,y,336,168 if lineup.size()==1 else 152),P.LIGHT,18,0)
	var caption := I18n.t("SHORTS_NEW_RECORD") if show.personal_best else I18n.t("UI_RATING")
	var score := kit.score_panel(panel,art,caption,"%.1f%%"%rating)
	game.hud.stars = kit.score_stars(score,rating)
	if lineup.size()==1:
		var r: Dictionary = show.results[0]
		kit.words(I18n.t("SHORTS_RECAP").format({"hits":int(r.hits), "total":int(r.total), "n":int(r.tries-r.total)}),y+185,32,18)
		return 0
	var lowest := 0
	var step := minf(108,336.0/lineup.size())
	var side := 48
	for i in lineup.size():
		var value: float = show.results[i].rating
		if value<show.results[lowest].rating:
			lowest = i
		var text := "100%" if value==100 else "%.1f%%"%value
		var mid := 210.0+step*(i-(lineup.size()-1)*0.5)
		var photo := kit.picture(lineup[i],Rect2(mid-side/2,y+160,side,side))
		photo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		if not game.stage.reduced:
			photo.pivot_offset = photo.size/2
			photo.scale = Vector2.ONE*0.82
			var pop := photo.create_tween()
			pop.tween_property(photo,"scale",Vector2.ONE,0.23).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(i*0.05)
		var label := kit.words(text,y+209,22,16,P.INK,mid-step/2,step)
		label.accessibility_name = game.shows[lineup[i]].short+" "+text
	return lowest
