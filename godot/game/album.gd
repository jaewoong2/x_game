extends RefCounted

const I18n = preload("res://game/i18n.gd")
const Catalog = preload("res://game/show_catalog.gd")
const AirButton = preload("res://game/air_button.gd")

static func render(game: BroadcastGame) -> void:
	var selected: int = game.selected
	var records = game.records
	var shows: Array = game.shows
	var card = game.panel(Rect2(12,0,396,10),game.PAPER,24,3)
	if game.photos.active:
		game.photos.render(card)
		return
	game.photos.tabs()
	if selected<0:
		game.words(I18n.t("ALBUM_TITLE").format({"n":records.count()}),82,44,26)
		for i in Catalog.GROUP_PHOTO+1:
			var x := 36+i%3*120
			var top := 140+floori(i/3.0)*164
			var has: bool = records.count()==Catalog.REGULAR if i==Catalog.GROUP_PHOTO else records.best(i)>=game.Records.STICKER
			var caption := I18n.t("ALBUM_GROUP") if i==Catalog.GROUP_PHOTO else str(shows[i].short)
			game.button("",Rect2(x,top,108,152),game.album.bind(i),game.LIGHT if has else game.SOFT)
			game.picture(i,Rect2(x+4,top+5,100,100),false,not has)
			game.words(caption,top+104,24,18,game.INK,x,108)
			var tag := I18n.t("ALBUM_SEE_ENDING") if records.best(i)>=game.Records.ENDING else I18n.t("ALBUM_STICKER")
			if has:
				game.words(I18n.t("ALBUM_DONE") if i==Catalog.GROUP_PHOTO else tag,top+127,18,15,game.NIGHT,x,108)
			elif i==Catalog.GROUP_PHOTO or records.unlocked(i):
				game.words(I18n.t("ALBUM_NEED_FIVE") if i==Catalog.GROUP_PHOTO else I18n.t("ALBUM_NEED_70"),top+127,18,15,game.NIGHT,x,108)
		game.words(I18n.t("ALBUM_TIP_FULL") if records.count()==Catalog.REGULAR else I18n.t("ALBUM_TIP"),472,48,16)
		# 리믹스 한 칸과 방 여섯 칸이 가장 짧은 화면에도 들어간다.
		var tracks: Array[int] = records.special_endings()
		for slot in tracks.size():
			var track := tracks[slot]
			var title: String = game.show_data(track).short
			var rect := Rect2(36+178*(slot%2),522+54*(slot/2),170,48)
			game.button(I18n.t("ALBUM_ENDING_OF").format({"name":title}),rect,game.album.bind(Catalog.album_slot(track)),game.GOLD,16)
		game.settle(card,520+54*((tracks.size()+1)/2))
	elif selected > Catalog.GROUP_PHOTO:
		var track := Catalog.album_track(selected)
		var id := Catalog.record(track)
		if records.best(id) >= game.Records.ENDING:
			game.words(game.show_data(track).ending,80,44,29)
			game.picture(Catalog.art(track,true),Rect2(50,136,320,320),true)
			game.words(I18n.t("ALBUM_BEST").format({"pct":"%.1f"%records.best(id)}),470,28,18,game.NIGHT)
		game.kit.button_icon(game.button(I18n.t("ALBUM_BACK"),Rect2(108,514,204,52),game.album.bind(-1),game.GOLD),AirButton.Icon.STICKER)
		game.settle(card,566)
	else:
		var has: bool = records.count()==Catalog.REGULAR if selected==Catalog.GROUP_PHOTO else records.best(selected)>=game.Records.STICKER
		var ending: bool = has and (selected==Catalog.GROUP_PHOTO or records.best(selected)>=game.Records.ENDING)
		var title := I18n.t("ALBUM_GROUP") if selected==Catalog.GROUP_PHOTO else str(shows[selected].title)
		game.words((game.FINALE if selected==Catalog.GROUP_PHOTO else str(shows[selected].ending)) if ending else title,80,44,29)
		game.picture(selected,Rect2(50,136,320,320),ending,not has)
		var hint := I18n.tn("ALBUM_MORE",Catalog.REGULAR-records.count()).format({"n":Catalog.REGULAR-records.count()})
		if selected<Catalog.REGULAR:
			hint = I18n.t("ALBUM_BEST").format({"pct":"%.1f"%records.best(selected)})
			if not ending:
				hint = I18n.t("ALBUM_NEXT_GOAL").format({"best":hint, "pct":90 if has else 70})
		elif has:
			hint = I18n.t("ALBUM_BYE")
		game.words(hint,470,28,18,game.NIGHT)
		game.kit.button_icon(game.button(I18n.t("ALBUM_BACK"),Rect2(108,514,204,52),game.album.bind(-1),game.GOLD),AirButton.Icon.STICKER)
		game.settle(card,566)
