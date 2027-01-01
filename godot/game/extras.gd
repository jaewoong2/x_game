extends RefCounted

const Backup = preload("res://game/backup.gd")
const NewsCard = preload("res://game/news_card.gd")
const AirButton = preload("res://game/air_button.gd")

static func news_ui(game: BroadcastGame) -> void:
	var y: float = (game.board.size.y-536)/2
	var preview: TextureRect = game.put(TextureRect.new(),Rect2(42,y,336,420))
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var viewport := SubViewport.new()
	viewport.size = NewsCard.RESOLUTION
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	preview.add_child(viewport)
	var card := NewsCard.new()
	card.setup(game)
	viewport.add_child(card)
	preview.texture = viewport.get_texture()
	game.hud.preview = preview
	game.hud.transfer = game.words("이미지를 저장한 뒤 공유해 보세요",y+430,30,17,game.LIGHT)
	game.button("결과로",Rect2(42,y+478,134,56),game.go_back,game.SOFT,19)
	game.kit.button_icon(game.button("속보 이미지 저장",Rect2(188,y+478,190,56),pick.bind(game,"news"),game.RED,19),AirButton.Icon.SHARE)

static func pick(game: BroadcastGame, action: String) -> void:
	var dialog := FileDialog.new()
	var png := action=="news"
	var reading := action=="restore"
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.use_native_dialog = true
	dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE if reading else FileDialog.FILE_MODE_SAVE_FILE
	dialog.filters = PackedStringArray(["*.png ; PNG"] if png else ["*.json ; 테레비트"])
	dialog.title = {"news":"속보 저장","backup":"기록 백업","restore":"기록 복원"}[action]
	game.add_child(dialog)
	dialog.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_PICTURES if png else OS.SYSTEM_DIR_DOCUMENTS)
	if not reading:
		dialog.current_file = "telebeat-%d.png"%Time.get_unix_time_from_system() if png else "telebeat-records.json"
	dialog.canceled.connect(dialog.queue_free)
	dialog.file_selected.connect(func(path: String):
		dialog.queue_free()
		if game.screen==(game.Mode.NEWS if png else game.Mode.SETTINGS) and game.hud.has("transfer"):
			game.hud.transfer.text = transfer(game,action,path))
	dialog.popup_centered_ratio(0.9)

# 기록 백업은 화면 없이 records만 담은 사전에서도 실행할 수 있다.
static func transfer(game: Variant, action: String, path: String) -> String:
	if action=="news":
		var image: Image = game.hud.preview.texture.get_image()
		if image and image.save_png(path)==OK:
			return "속보 이미지를 저장했어요"
		return "이미지를 저장하지 못했어요"
	if action=="restore":
		var file := FileAccess.open(path,FileAccess.READ)
		if not file or file.get_length()>Backup.LIMIT or not Backup.merge(game.records,file.get_as_text()):
			return "테레비트 백업 파일을 확인해 주세요"
		game.records.save()
		return "더 높은 기록을 반영했어요" if not game.records.save_error else "기기에 저장하지 못했어요"
	var out := FileAccess.open(path,FileAccess.WRITE)
	if out and out.store_string(Backup.encode(game.records)):
		out.flush()
		if out.get_error()==OK:
			return "기록을 백업했어요"
	return "백업 파일을 저장하지 못했어요"
