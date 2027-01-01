extends RefCounted

const I18n = preload("res://game/i18n.gd")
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
	game.hud.transfer = game.words(I18n.t("EXTRAS_SHARE_TIP"),y+430,30,17,game.LIGHT)
	game.button(I18n.t("REVIEW_TO_RESULT"),Rect2(42,y+478,134,56),game.go_back,game.SOFT,19)
	game.kit.button_icon(game.button(I18n.t("EXTRAS_SAVE_NEWS"),Rect2(188,y+478,190,56),pick.bind(game,"news"),game.RED,19),AirButton.Icon.SHARE)

static func pick(game: BroadcastGame, action: String) -> void:
	var png := action in ["news","photo"]
	if png and OS.has_feature("ios"):
		save_to_photos(game.hud.preview,game.hud.transfer)
		return
	var dialog := FileDialog.new()
	var reading := action=="restore"
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.use_native_dialog = true
	dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE if reading else FileDialog.FILE_MODE_SAVE_FILE
	dialog.filters = PackedStringArray(["*.png ; PNG"] if png else ["*.json ; "+I18n.t("APP_NAME")])
	dialog.title = {"photo":I18n.t("EXTRAS_DIALOG_PHOTO"),"news":I18n.t("EXTRAS_DIALOG_NEWS"),"backup":I18n.t("EXTRAS_DIALOG_BACKUP"),"restore":I18n.t("EXTRAS_DIALOG_RESTORE")}[action]
	game.add_child(dialog)
	dialog.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_PICTURES if png else OS.SYSTEM_DIR_DOCUMENTS)
	if not reading:
		dialog.current_file = "telebeat-%d.png"%Time.get_unix_time_from_system() if png else "telebeat-records.json"
	var origin := game.screen
	dialog.canceled.connect(dialog.queue_free)
	dialog.file_selected.connect(func(path: String):
		dialog.queue_free()
		if game.screen==origin and game.hud.has("transfer"):
			game.hud.transfer.text = transfer(game,action,path)
			game.hud.transfer.show())
	dialog.popup_centered_ratio(0.9)

static func save_to_photos(preview: TextureRect, status: Label) -> void:
	if status.has_meta("saving"):
		return
	status.show()
	if not ClassDB.class_exists(&"TelebeatPhotos"):
		status.text = I18n.t("EXTRAS_NO_PHOTOS")
		return
	var image := preview.texture.get_image()
	var png := image.save_png_to_buffer() if image and not image.is_empty() else PackedByteArray()
	if png.is_empty():
		status.text = I18n.t("EXTRAS_IMAGE_FAIL")
		return
	status.set_meta("saving",true)
	status.text = I18n.t("EXTRAS_SAVING")
	# 권한 확인 중 다른 카드로 이동해도 원래 카드에만 결과를 표시한다.
	var done := func(result: String):
		if not is_instance_valid(status):
			return
		status.remove_meta("saving")
		match result:
			"saved": status.text = I18n.t("EXTRAS_SAVED")
			"denied": status.text = I18n.t("EXTRAS_DENIED")
			_: status.text = I18n.t("EXTRAS_IMAGE_FAIL")
	ClassDB.class_call_static(&"TelebeatPhotos",&"save_png",png,done)

# 기록 백업은 화면 없이 records만 담은 사전에서도 실행할 수 있다.
static func transfer(game: Variant, action: String, path: String) -> String:
	if action in ["news","photo"]:
		var image: Image = game.hud.preview.texture.get_image()
		if image and image.save_png(path)==OK:
			return I18n.t("EXTRAS_PHOTO_DONE") if action=="photo" else I18n.t("EXTRAS_NEWS_DONE")
		return I18n.t("EXTRAS_IMAGE_FAIL")
	if action=="restore":
		var file := FileAccess.open(path,FileAccess.READ)
		if not file or file.get_length()>Backup.LIMIT or not Backup.merge(game.records,file.get_as_text()):
			return I18n.t("EXTRAS_BAD_BACKUP")
		if game is BroadcastGame:
			game.photos.evaluate()
		game.records.save()
		return I18n.t("EXTRAS_RESTORED") if not game.records.save_error else I18n.t("EXTRAS_DISK_FAIL")
	var out := FileAccess.open(path,FileAccess.WRITE)
	if out and out.store_string(Backup.encode(game.records)):
		out.flush()
		if out.get_error()==OK:
			return I18n.t("EXTRAS_BACKED_UP")
	return I18n.t("EXTRAS_BACKUP_FAIL")
