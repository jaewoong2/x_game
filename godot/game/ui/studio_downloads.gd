extends Node

# 내장 목록이 있는 분리 빌드에서만 만든다. 설치와 방송 해금은 서로 독립이다.
const Pack = preload("res://game/studio_pack.gd")
const Content = preload("res://game/show_content.gd")
const Palette = preload("res://game/palette.gd")
const TestCard = preload("res://game/test_card.gd")
var game: BroadcastGame
var origin: String
var cache: String
var rooms: Dictionary
var pack: Pack
var remaining := 0
var failed := false
var requests := 0
var checked_cache := false

func _init(owner_game: BroadcastGame, base: String, folder: String, catalog: Dictionary) -> void:
	game = owner_game
	origin = base
	cache = folder
	rooms = catalog
	set_process(false)

func missing(track: int, audio := "") -> bool:
	if rooms.has("lite"):
		if audio:
			return not game.sound.installed_songs.has("res://sound/show%s.ogg"%audio)
		return track>0 and not game.sound.installed_songs.has(Content.song(track))
	return track>=Content.Catalog.CHANNELS and not game.sound.installed_songs.has(Content.song(track))

func series_missing() -> bool:
	for id in range(1,Content.Catalog.REGULAR):
		if missing(id):
			return true
	return false

func missing_arcade(id: String) -> bool:
	return rooms.has("lite") and rooms.lite.files.has(id+".ogg") and not game.arcade.installed.has("res://sound/arcade/%s.ogg"%id)

func select_arcade(id: String) -> void:
	if not missing_arcade(id):
		return
	pack = Pack.new()
	pack.configure_arcade(rooms.lite,id)
	prepare()

func leave() -> void:
	if pack:
		var old := pack
		pack = null
		old.cancel()
		old.queue_free()
	set_process(false)

func select(track: int, audio := "", chart := {}) -> void:
	leave()
	var series := audio.is_empty() and game.series and track<Content.Catalog.REGULAR and game.records.unlocked(Content.Track.GIMBAP) and series_missing()
	if not series and not missing(track,audio):
		return
	game.stage.release_art()
	pack = Pack.new(track)
	if audio or track<Content.Catalog.CHANNELS:
		pack.configure_lite(rooms.lite,audio,chart,series)
	prepare()

func prepare() -> void:
	if not checked_cache:
		Pack.maintain_cache(cache,rooms)
		checked_cache = true
	add_child(pack)
	failed = false
	inspect()

func inspect() -> void:
	var state := pack.inspect_cache(cache,rooms[pack.room_id()])
	remaining = state.bytes
	if not state.paths.is_empty() and pack.attach(game,state.paths):
		leave()

func toggle() -> void:
	if not pack:
		return
	if pack.busy:
		pack.cancel()
		return
	var task := pack
	var room: Dictionary = rooms[task.room_id()]
	failed = false
	set_process(true)
	show_progress.call_deferred(task)
	var challenge := not task.edition.is_empty()
	var files := await task.install(origin,cache,room.get("pin",""))
	requests += task.requests
	if pack!=task:
		return
	set_process(false)
	if not files.is_empty() and task.attach(game,files):
		leave()
	else:
		failed = not task.canceled
		inspect()
	if not pack and task.arcade_id:
		game.arcade.open()
	elif not pack and not challenge:
		game.home(task.track)
	else:
		game.refresh_ui()

func show_progress(task: Pack) -> void:
	if pack==task and task.busy:
		game.refresh_ui()

func _process(_delta: float) -> void:
	if not pack or not pack.busy:
		return
	var fraction := clampf(float(pack.progress())/maxi(1,remaining),0.0,0.99)
	if pack.edition and game.hud.has("launch"):
		game.hud.launch.text = "받는 중 %d%%  ·  취소" % roundi(100*fraction)
	elif game.hud.has("transfer"):
		game.hud.transfer.text = "받는 중  %d%%" % roundi(100*fraction)
		game.hud.progress.size.x = 222*fraction

func screen(unlocked: bool) -> void:
	game.stage.hide()
	var center: Vector2 = game.hud.screen.get_center()
	var x := center.x-140
	var top := center.y-66
	game.kit.put(TestCard.new(),game.hud.screen.grow(5))
	game.kit.panel(Rect2(x,top,280,132),Palette.NIGHT,18,0)
	var label := "제작실  ·  %02d" % (game.session.desk+1) if game.studio_mode else "정규 방송  ·  %02d" % (pack.track+1)
	var title: String = "5편 이어서" if pack.series else game.show_data().short
	if pack.arcade_id:
		label = "오락실  ·  %02d"%(game.arcade.pick+1)
		title = " ".join(game.arcade.GAMES[game.arcade.pick].title)
	game.kit.words(label,top+14,22,16,Palette.GOLD,x,280)
	var note := "받아 두면 인터넷 없이 즐겨요" if unlocked else "지금은 미리 보기만 가능해요"
	if failed:
		title = "받지 못했어요"
		note = "연결과 저장 공간을 확인해 주세요"
	elif pack.busy:
		title = "받는 중  0%"
	game.hud.transfer = game.kit.words(title,top+40,42,30,Palette.LIGHT,x,280)
	if pack.busy:
		game.kit.panel(Rect2(x+29,top+96,222,9),Palette.DUSK,4,0)
		game.hud.progress = game.kit.panel(Rect2(x+29,top+96,0,9),Palette.MINT,4,0)
	else:
		game.kit.words(note,top+87,26,17,Palette.MIST,x,280)

func caption_for(unlocked: bool) -> String:
	var caption := "방송 받기" if unlocked else "미리 보기 받기"
	if pack.arcade_id:
		caption = "게임 받기"
	if failed:
		caption = "다시 받기"
	if remaining>0:
		caption += "  ·  %.1f MB" % (remaining/1000000.0)
	else:
		caption = "다시 확인" if failed else "설치 확인"
	if pack.busy:
		caption = "받기 취소"
	return caption

func buttons(start: Rect2, below: float, unlocked: bool, available: int) -> void:
	var caption := caption_for(unlocked)
	game.hud.download = game.kit.button(caption,start,toggle,Palette.DUSK if pack.busy else Palette.RED,23)
	if pack.arcade_id:
		game.kit.small_link("키캡 콘서트 바로 하기",Rect2(70,below,280,48),game.arcade.open.bind(game.arcade.KEYS))
		return
	if pack.series:
		game.kit.small_link("한 편만 하기",Rect2(70,below,280,48),single)
		return
	if not game.studio_mode:
		var back := Content.Track.PUDDING if unlocked else available
		game.kit.small_link(game.show_data(back).short+" 하러 가기",Rect2(70,below,280,48),game.home.bind(back))
		return
	var target := game.regular_pick if unlocked else available
	var label: String = "정규 방송으로" if unlocked else game.show_data(target).short+" 하러 가기"
	game.kit.small_link(label,Rect2(70,below,280,48),game.home.bind(target))

func single() -> void:
	game.series = false
	game.home(game.picked())
