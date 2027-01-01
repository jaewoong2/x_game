extends RefCounted

# 코인 충전 창. 1개, 10개, 20개를 같은 모양으로 놓고 가격과 구매 후 수량을 함께 적는다.
const Palette = preload("res://game/palette.gd")
const Hearts = preload("res://game/arcade/hearts.gd")
const INK := Palette.INK
const RED := Palette.RED
const NIGHT := Palette.NIGHT
const SOFT := Palette.SOFT
const LIGHT := Palette.LIGHT

# 하트를 새긴 동전. 코인 하나가 목숨 전부라는 뜻이다.
class Coin extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(56,56)
		mouse_filter = MOUSE_FILTER_IGNORE
		texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	func _draw() -> void:
		var mid := size/2
		draw_circle(mid+Vector2(0,2),26,Palette.INK,true,-1,true)
		draw_circle(mid,24,Palette.NEWS_GOLD,true,-1,true)
		draw_circle(mid,19,Palette.GOLD.darkened(0.16),false,2,true)
		Hearts.stamp(self,Rect2(mid-Vector2(14,14),Vector2(28,28)),true)

var game: BroadcastGame

func _init(owner: BroadcastGame) -> void:
	game = owner

func shop(animate: bool) -> void:
	var kit := game.kit
	var coins = game.coins
	var view = game.sponsor_view
	var locked: bool = game.sponsor.busy or game.sponsor.showing!=""
	if is_instance_valid(game.hud.get("coin_shop")):
		game.hud.coin_shop.hide()
		game.hud.coin_shop.queue_free()
	var made: Dictionary = view.sheet(coins.close,locked)
	var column: VBoxContainer = made.column
	game.hud.coin_shop = made.root

	var header := kit.row_pair(column)
	var heading: Label = kit.row_text(header,tr("COIN_SHOP"),28,48)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var dismiss := kit.row_button(header,tr("UI_CLOSE"),coins.close,SOFT,18,48)
	dismiss.size_flags_horizontal = Control.SIZE_FILL
	dismiss.custom_minimum_size.x = 72
	dismiss.disabled = locked
	game.hud.coin_close = dismiss

	var plate := PanelContainer.new()
	var style := kit.box(LIGHT,18,0)
	style.set_content_margin_all(14)
	plate.add_theme_stylebox_override("panel",style)
	column.add_child(plate)
	var row := kit.row_pair(plate)
	row.add_child(Coin.new())
	var copy := VBoxContainer.new()
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.alignment = BoxContainer.ALIGNMENT_CENTER
	copy.add_theme_constant_override("separation",2)
	row.add_child(copy)
	game.hud.coin_count = kit.row_text(copy,tr("COIN_OWNED").format({"n":coins.count()}),24,30)
	var rule := kit.row_text(copy,tr("COIN_RULE").format({"n":coins.LIMIT}),16,22)
	for label in [game.hud.coin_count,rule]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	rule.add_theme_color_override("font_color",view.BROWN)

	if coins.note!="":
		game.hud.coin_shop_note = kit.row_text(column,coins.note,15,24)
		game.hud.coin_shop_note.add_theme_color_override("font_color",NIGHT if coins.note_ok else RED.darkened(0.28))

	var packs := {}
	for n in coins.PACKS:
		var price: String = game.sponsor.link.coin_price(n)
		var pack: Button = view.price_button(column,tr("COIN_PACK").format({"n":n}),price,coins.buy.bind(n,price),locked)
		if pack.has_meta("preview"):
			var after := tr("COIN_AFTER").format({"n":coins.count()+n})
			pack.get_meta("preview").text = after
			pack.accessibility_name = pack.text+" · "+after
		packs[n] = pack
	game.hud.coin_packs = packs
	if animate:
		made.card.size = made.card.get_combined_minimum_size()
		kit.arrive(made.card)
