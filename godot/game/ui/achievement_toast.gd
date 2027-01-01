extends Control

const I18n = preload("res://game/i18n.gd")
const P = preload("res://game/palette.gd")
const A = preload("res://game/achievements.gd")
const Card = preload("res://game/ui/photo_card.gd")

# UI를 다시 그리면 배너와 타이머가 함께 사라진다. 플레이 화면으로 따라가지 않는다.
static func show_photos(game: BroadcastGame, ids: Array[int]) -> void:
	if ids.is_empty() or game.screen not in [game.Mode.RESULT,game.Mode.HOME,game.Mode.ARCADE,game.Mode.SHORTS,game.Mode.EDITIONS,game.Mode.CHERRY]:
		return
	if game.screen==game.Mode.ARCADE and game.arcade.step not in [game.arcade.Step.RESULT,game.arcade.Step.TOY]:
		return
	var y := 70 if game.screen==game.Mode.ARCADE else 8
	var slide := 14
	if game.screen==game.Mode.SHORTS and game.hud.has("heading"):
		# 회차 탭 아래에서 제목과 소개 두 줄을 함께 덮는다.
		y = roundi(game.hud.heading.position.y)
	elif game.hud.has("heading"):
		# 결과에서는 상단 단추를 비워 두고 방송 제목 자리에 잠시 띄운다.
		var below_buttons := ceili(game.kit.header_y()+52)
		y = maxi(below_buttons,roundi(game.hud.heading.get_rect().get_center().y-30))
		slide = mini(slide,y-below_buttons)
	elif game.hud.has("back") and game.screen==game.Mode.EDITIONS:
		y = ceili(game.kit.header_y()+52)
		slide = 0
	elif game.screen==game.Mode.HOME or game.screen==game.Mode.ARCADE and game.arcade.in_menu():
		y = int(game.hud.screen.position.y)+8
	if game.hud.has("photo_toast"):
		game.hud.photo_toast.hide()
		game.hud.photo_toast.queue_free()
	var holder := game.put(Control.new(),Rect2(48,y,324,60))
	game.hud.photo_toast = holder
	var button := game.button("",Rect2(0,0,324,60),game.photos.open.bind(ids[0] if ids.size()==1 else 0,ids[0]),P.GOLD)
	button.reparent(holder,false)
	var thumb := TextureRect.new()
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	thumb.texture = Card.texture(ids[0])
	thumb.position = Vector2(9,6)
	thumb.size = Vector2(46,46)
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(thumb)
	var title := I18n.t("PHOTO_TOAST_MANY").format({"n":ids.size()}) if ids.size()>1 else I18n.t("PHOTO_TOAST_ONE").format({"name":I18n.t(A.photos[ids[0]].title)})
	var caption := game.words(title,0,56,19,P.INK,60,252)
	caption.reparent(button,false)
	button.accessibility_name = I18n.t("PHOTO_TOAST_A11Y").format({"name":title})
	game.hud.photo_link = button
	var tween := holder.create_tween()
	if not game.stage.reduced:
		if game.hud.has("reveal"):
			holder.hide()
			tween.tween_interval(game.hud.reveal.stop/1000.0+0.42)
			tween.tween_callback(holder.show)
		holder.position.y -= slide
		holder.modulate.a = 0
		tween.tween_property(holder,"position:y",float(y),0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(holder,"modulate:a",1.0,0.16)
	# 기존 자판 내려치기와 떼기 샘플로 짧은 이중 셔터음을 낸다.
	tween.tween_callback(shutter.bind(game.sound,preload("res://sound/key_big.wav")))
	tween.tween_interval(0.08)
	tween.tween_callback(shutter.bind(game.sound,preload("res://sound/key_u0.wav")))
	tween.tween_interval(2.92)
	tween.tween_callback(holder.hide)

static func shutter(sound, sample: AudioStream) -> void:
	if not sound.fx.playing:
		sound.fx.play()
	sound.fx.get_stream_playback().play_stream(sample,0,-5,1.2)
