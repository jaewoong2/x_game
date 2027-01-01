extends RefCounted

const A = preload("res://game/achievements.gd")
const Book = A.Book
const P = preload("res://game/palette.gd")
const Card = preload("res://game/ui/photo_card.gd")
const Toast = preload("res://game/ui/achievement_toast.gd")
const PAGE := 9
var game: BroadcastGame
var active := false
var selected := 0
var group := 0
var page := 0
var spins := 0

func _init(owner: BroadcastGame) -> void:
	game = owner

func evaluate() -> Array[int]:
	return A.evaluate(game.records,game.arcade,spins)

func notify(ids: Array[int]) -> void:
	Toast.show_photos(game,ids)

func turned() -> void:
	spins += 1
	if spins==20:
		notify(evaluate())
		badge()

func badge() -> void:
	var new_count := A.count(game.records,true)
	if game.hud.has("photo_badge"):
		game.hud.photo_badge.text = str(new_count)
	elif new_count>0:
		var marker := game.words(str(new_count),game.hud.album.position.y,19,14,P.INK,278,23)
		marker.add_theme_stylebox_override("normal",game.kit.box(P.BEAT_GOLD,10,0))
		game.hud.photo_badge = marker
		game.hud.album.accessibility_name = tr_n("PHOTO_NEW_A11Y","PHOTO_NEW_A11Y",new_count).format({"name":game.hud.album.accessibility_name, "n":new_count})

func open(id := 0, focus_id := 1) -> void:
	if game.screen!=game.Mode.ALBUM:
		game.album_return = game.screen
	game.screen = game.Mode.ALBUM
	game.selected = -1
	active = true
	group = 0
	page = A.photos.keys().find(id if id>0 else focus_id)/PAGE
	detail(id)

func detail(id: int) -> void:
	selected = id
	if id>0:
		Book.seen(game.records,id)
	game.refresh_ui()

func show_list() -> void:
	detail(0)

func filter(index: int) -> void:
	group = index
	change_page(0)

func change_page(index: int) -> void:
	page = index
	show_list()

func tabs() -> void:
	var records := game.records
	var title := tr("PHOTO_TAB").format({"n":A.count(records), "total":A.photos.size()})
	game.button(tr("PHOTO_STICKER_TAB").format({"n":records.count()}) if active else tr("ALBUM_STICKER"),Rect2(36,24,112,48),game.album.bind(-1),P.SOFT if active else P.GOLD,18)
	game.hud.photo_tab = game.button(title,Rect2(156,24,148,48),open,P.GOLD if active else P.SOFT,17)
	if not active and A.count(records,true)>0:
		var count := A.count(records,true)
		var badge_label := game.words(str(count),15,22,14,P.LIGHT,286,25)
		badge_label.add_theme_stylebox_override("normal",game.kit.box(P.NIGHT,11,0))
		game.hud.photo_tab.accessibility_name = tr_n("PHOTO_NEW_A11Y","PHOTO_NEW_A11Y",count).format({"name":title, "n":count})
	game.button(tr("UI_CLOSE"),Rect2(312,24,72,48),game.close_album)

func render(card: Control) -> void:
	var values := A.progress(game.records,game.arcade,spins)
	if selected>0:
		viewer(card,values)
		return
	tabs()
	var x := 24
	# 칸은 글 길이에 맞춰 나누되 손가락으로 누를 폭은 지킨다.
	var wide: Array = A.FILTERS.map(func(key): return P.FONT.get_string_size(tr(key),HORIZONTAL_ALIGNMENT_LEFT,-1,16).x)
	var pad: float = (348-wide.reduce(func(sum,w): return sum+w,0.0))/wide.size()
	var thin := wide.filter(func(w): return w+pad<48).size()
	var rest: float = wide.reduce(func(sum,w): return sum+(w if w+pad>=48 else 0.0),0.0)
	for i in A.FILTERS.size():
		# 글이 짧은 칸을 48로 넓힌 만큼 긴 칸의 여백을 줄인다. 그래도 좁으면 모든 칸이 여백을 똑같이 나눈다.
		var roomy: float = (348-48*thin-rest)/maxi(1,wide.size()-thin)
		var width: float = floorf(wide[i]+pad if roomy<10 else 48.0 if wide[i]+pad<48 else wide[i]+roomy)
		game.button(A.FILTERS[i],Rect2(x,86,width,48),filter.bind(i),P.GOLD if group==i else P.SOFT,16)
		x += width+4
	var ids := A.photos.keys().filter(func(id): return not group or A.photos[id].group==group)
	var pages := ceili(ids.size()/float(PAGE))
	var slots := mini(PAGE,ids.size()-page*PAGE)
	game.hud.photo_cards = {}
	for slot in slots:
		var id: int = ids[page*PAGE+slot]
		var pos := Vector2(36+120*(slot%3),152+151*(slot/3))
		var featured := id==Book.BONUS and slots==1
		var tile := Card.new()
		tile.setup(game.records,id,values[id],featured)
		if featured:
			pos = Vector2(38,152)
			var text := tr("PHOTO_OPEN_TIP") if tile.art else tr("PHOTO_BASIC").format({"n":int(values[id])})
			if tile.unread:
				text = "NEW  ·  "+text
			game.words(text,566,34,17,P.DUSK)
		elif slots in [2,4]:
			pos = Vector2(36+186*(slot%2),158+224*(slot/2))
			tile.scale = Vector2.ONE*1.5
		var b := game.button("",Rect2(pos,tile.size*tile.scale),detail.bind(id),P.SOFT)
		b.add_child(tile)
		var info: Dictionary = A.photos[id]
		b.accessibility_name = A.number(id)+" "+tr(info.hint if not tile.art and info.hint else info.title)
		if tile.unread or not tile.art:
			b.accessibility_name = tr("PHOTO_NEW" if tile.unread else "UI_LOCKED_NAMED").format({"name":b.accessibility_name})
		game.hud.photo_cards[id] = b
	var unlocked := ids.filter(func(key): return Book.date(game.records,key)>0).size()
	game.panel(Rect2(36,606,348,6),P.SOFT,3,0)
	if unlocked>0:
		game.panel(Rect2(36,606,348.0*unlocked/ids.size(),6),P.GOLD,3,0)
	if pages>1:
		if page>0:
			game.button(tr("PHOTO_PREV"),Rect2(36,624,94,48),change_page.bind(page-1))
		game.words(tr("PHOTO_PAGE").format({"n":page+1, "total":pages}),624,48,19)
		if page+1<pages:
			game.hud.next_photos = game.button(tr("PHOTO_NEXT"),Rect2(290,624,94,48),change_page.bind(page+1))
	else:
		game.words(tr("PHOTO_GROUP_COUNT").format({"group":tr(A.FILTERS[group]), "n":unlocked, "total":ids.size()}),624,48,18,P.DUSK)
	game.settle(card,672)

func viewer(card: Control, values: Dictionary) -> void:
	var info: Dictionary = A.photos[selected]
	var photo := Card.new()
	photo.setup(game.records,selected,values[selected],true)
	game.words(tr("PHOTO_TITLE"),24,48,28,P.NIGHT,36,126)
	game.button(tr("UI_CLOSE"),Rect2(312,24,72,48),game.close_album)
	game.panel(Rect2(36,88,348,416),P.SOFT,5,0)
	if photo.art:
		# 화면과 내보내기가 같은 폴라로이드 원본을 쓴다.
		var preview: TextureRect = game.put(TextureRect.new(),Rect2(Vector2(38,90),Card.LARGE))
		preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		var viewport := SubViewport.new()
		viewport.size = Vector2i(Card.LARGE*2)
		viewport.disable_3d = true
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		preview.add_child(viewport)
		photo.scale = Vector2.ONE*2
		viewport.add_child(photo)
		preview.texture = viewport.get_texture()
		game.hud.preview = preview
		game.kit.arrive(preview)
		game.words("“"+tr(info.memo)+"”",514,34,19)
		game.words(info.goal,548,30,17,P.DUSK)
		game.hud.transfer = game.words(tr("PHOTO_MEMO").format({"group":tr(A.FILTERS[info.group])}),580,26,16,P.DUSK)
		game.button(tr("PHOTO_LIST"),Rect2(36,622,168,52),show_list)
		game.button(tr("PHOTO_SAVE"),Rect2(216,622,168,52),game.Extras.pick.bind(game,"photo"),P.GOLD)
	else:
		game.put(photo,Rect2(Vector2(38,90),Card.LARGE))
		var hint: String = {11:tr("PHOTO_SECRET_11"),12:tr("PHOTO_SECRET_12"),22:tr("PHOTO_SECRET_22"),23:tr("PHOTO_SECRET_23"),24:tr("PHOTO_SECRET_24")}.get(selected,info.goal)
		game.words(hint,515,40,18)
		if info.group==6:
			game.words(tr("PHOTO_TIP_SETUP"),555,32,16,P.DUSK)
		elif selected in [8,26,28]:
			game.words(tr("PHOTO_TIP_SLOWEST" if selected==26 else "PHOTO_TIP_FASTEST"),555,32,16,P.DUSK)
		var target: int = info.target
		if target>1:
			var text := "%d / %d"%[values[selected],target]
			if selected==5:
				text = tr("PHOTO_ARCADE_GOAL").format({"n":int(values.played), "squishy":text})
			game.words(text,555,32,18,P.DUSK)
			game.panel(Rect2(60,594,300,9),P.SOFT,4,0)
			if values[selected]>0:
				game.panel(Rect2(60,594,300.0*values[selected]/target,9),P.GOLD,4,0)
		game.button(tr("PHOTO_LIST"),Rect2(108,622,204,52),show_list,P.GOLD)
	game.settle(card,674)
