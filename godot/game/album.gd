extends RefCounted

const Catalog = preload("res://game/show_catalog.gd")
const AirButton = preload("res://game/air_button.gd")

static func render(game: BroadcastGame) -> void:
	var selected: int = game.selected
	var records = game.records
	var shows: Array = game.shows
	var card = game.panel(Rect2(12,0,396,10),game.PAPER,24,3)
	game.words("스티커 %d / 5장"%records.count(),game.PAD+4,40,18,game.NIGHT,36,120)
	game.button("닫기",Rect2(312,game.PAD,72,48),game.close_album)
	if selected<0:
		game.words("방송 기념 앨범",80,44,32)
		for i in Catalog.GROUP_PHOTO+1:
			var x := 36+i%3*120
			var top := 140+floori(i/3.0)*164
			var has: bool = records.count()==Catalog.REGULAR if i==Catalog.GROUP_PHOTO else records.best(i)>=game.Records.STICKER
			var caption := "단체 사진" if i==Catalog.GROUP_PHOTO else str(shows[i].short)
			game.button("",Rect2(x,top,108,152),game.album.bind(i),game.LIGHT if has else game.SOFT)
			game.picture(i,Rect2(x+4,top+5,100,100),false,not has)
			game.words(caption,top+104,24,18,game.INK,x,108)
			var tag := "엔딩 보기" if records.best(i)>=game.Records.ENDING else "스티커"
			if has:
				game.words("완성" if i==Catalog.GROUP_PHOTO else tag,top+127,18,15,game.NIGHT,x,108)
			elif i==Catalog.GROUP_PHOTO or records.unlocked(i):
				game.words("5장 모으기" if i==Catalog.GROUP_PHOTO else "시청률 70%",top+127,18,15,game.NIGHT,x,108)
		game.words("그림을 눌러 특별 엔딩과 단체 사진을 다시 보세요." if records.count()==Catalog.REGULAR else "시청률 70%에 스티커, 90%에 특별 엔딩이 열려요.\n다섯 장을 모으면 단체 사진을 볼 수 있어요.",472,48,16)
		# 리믹스 한 칸과 방 네 칸이 가장 짧은 화면에도 들어간다.
		var tracks: Array[int] = records.special_endings()
		for slot in tracks.size():
			var track := tracks[slot]
			var title: String = game.show_data(track).short
			var rect := Rect2(36+178*(slot%2),526+58*(slot/2),170,50)
			game.button(title+" 엔딩",rect,game.album.bind(Catalog.album_slot(track)),game.GOLD,16)
		game.settle(card,520+58*((tracks.size()+1)/2))
	elif selected > Catalog.GROUP_PHOTO:
		var track := Catalog.album_track(selected)
		var id := Catalog.record(track)
		if records.best(id) >= game.Records.ENDING:
			game.words(game.show_data(track).ending,80,44,29)
			game.picture(Catalog.art(track,true),Rect2(50,136,320,320),true)
			game.words("최고 시청률 %.1f%%"%records.best(id),470,28,18,game.NIGHT)
		game.kit.button_icon(game.button("앨범으로",Rect2(108,514,204,52),game.album.bind(-1),game.GOLD),AirButton.Icon.STICKER)
		game.settle(card,566)
	else:
		var has: bool = records.count()==Catalog.REGULAR if selected==Catalog.GROUP_PHOTO else records.best(selected)>=game.Records.STICKER
		var ending: bool = has and (selected==Catalog.GROUP_PHOTO or records.best(selected)>=game.Records.ENDING)
		var title := "단체 사진" if selected==Catalog.GROUP_PHOTO else str(shows[selected].title)
		game.words((game.FINALE if selected==Catalog.GROUP_PHOTO else str(shows[selected].ending)) if ending else title,80,44,29)
		game.picture(selected,Rect2(50,136,320,320),ending,not has)
		var hint := "스티커를 %d장 더 모아 보세요."%(Catalog.REGULAR-records.count())
		if selected<Catalog.REGULAR:
			hint = "최고 시청률 %.1f%%"%records.best(selected)
			if not ending:
				hint += "  ·  다음 목표 %d%%"%(90 if has else 70)
		elif has:
			hint = "신입 PD님, 내일도 잘 부탁해요!"
		game.words(hint,470,28,18,game.NIGHT)
		game.kit.button_icon(game.button("앨범으로",Rect2(108,514,204,52),game.album.bind(-1),game.GOLD),AirButton.Icon.STICKER)
		game.settle(card,566)
