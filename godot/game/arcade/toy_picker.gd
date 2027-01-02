extends Control

# 아래 한 줄에는 보유한 것만, 펼치면 원래 수집 순서대로 모두 보여 준다.
const Palette = preload("res://game/palette.gd")
const Toys = preload("res://game/arcade/toys.gd")
const BAR := 94.0
const FULL := 390.0
const STEP := 72.0
const ROW := Rect2(12,18,312,STEP)
const MORE := Rect2(338,22,64,62)
const COLUMNS := 5
const SLOP := 9.0
const SWIPE := 32.0
enum Gesture { TAP, SCROLL, SLIDE }

var stage: Control
var tip: Label
var heading: Label
var hint: Label
var sheet := Control.new()
var strip := Control.new()
var row := Control.new()
var grid: Array[Button] = []
var owned: Array
var selected: int
var expanded := false
var lift := 0.0
var scroll := 0.0
var slide: Tween
var snap: Tween
var finger: int
var tracking := false
var start: Vector2
var origin: float
var gesture := Gesture.TAP
var title: String
var toggle: Button
var background: StyleBoxFlat
var tile: StyleBoxFlat

func setup(game, toy: Control, shelf, take: Callable) -> void:
	stage = toy
	tip = game.hud.tip
	owned = range(Toys.LIST.size()).filter(shelf.has_toy)
	title = tr("ARCADE_TOY_COUNT").format({"n":owned.size(),"total":Toys.LIST.size()})
	clip_contents = true
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	background = game.kit.box(Palette.NIGHT,26,0)
	background.corner_radius_bottom_left = 0
	background.corner_radius_bottom_right = 0
	tile = game.kit.box(Palette.DUSK,18,0)
	add_child(sheet)
	add_child(strip)
	strip.add_child(row)
	for part in [sheet,strip,row]:
		part.mouse_filter = MOUSE_FILTER_IGNORE
	strip.position = ROW.position
	strip.size = ROW.size
	strip.clip_contents = true
	heading = game.kit.words(title,18,38,21,Palette.LIGHT,22,320)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	heading.reparent(sheet,false)
	hint = game.kit.words("ARCADE_TOY_HOW",350,30,16,Palette.MIST,16,388)
	hint.reparent(sheet,false)
	hint.visible = owned.size()<Toys.LIST.size()
	for i in Toys.LIST.size():
		var pad := button(sheet,Rect2(20+(i%COLUMNS)*76,58+(i/COLUMNS)*STEP,76,STEP),game,take.bind(i))
		pad.accessibility_name = tr(Toys.LIST[i].name) if i in owned else tr("ARCADE_TOY_NONE")
		pad.draw.connect(draw_toy.bind(pad,i,52.0))
		grid.append(pad)
	game.hud.toys = grid
	for n in owned.size():
		var i: int = owned[n]
		var pad := button(row,Rect2(n*STEP,0,STEP,STEP),game,take.bind(i))
		pad.accessibility_name = tr(Toys.LIST[i].name)
		pad.draw.connect(draw_toy.bind(pad,i,45.0))
	toggle = button(self,MORE,game,toggle_sheet)
	select(stage.kind)

# 실제 터치는 handle에서 시작점과 이동량을 확인한 뒤 한 번만 누른다.
func button(parent: Control, rect: Rect2, game, action: Callable) -> Button:
	var pad: Button = game.kit.button("",rect,action)
	pad.reparent(parent,false)
	pad.mouse_filter = MOUSE_FILTER_IGNORE
	for state in ["normal","hover","pressed","disabled"]:
		pad.add_theme_stylebox_override(state,game.kit.empty)
	return pad

func select(index: int) -> void:
	selected = index
	scroll_to((owned.find(index)+0.5)*STEP-ROW.size.x/2,false)
	for pad in grid+row.get_children():
		pad.queue_redraw()
	expand(false)

func locked(index: int) -> void:
	heading.text = tr(Toys.LIST[index].name)+" · "+tr("ARCADE_TOY_NONE")
	hint.add_theme_color_override("font_color",Palette.GOLD)

func toggle_sheet() -> void:
	expand(not expanded)

func expand(open: bool) -> void:
	tracking = false
	expanded = open
	if open:
		stage.jelly.grabs.clear()
	heading.text = title
	hint.add_theme_color_override("font_color",Palette.MIST)
	toggle.accessibility_name = tr("UI_CLOSE") if open else title
	toggle.position = Vector2(338,6) if open else MORE.position
	toggle.size.y = 52 if open else MORE.size.y
	if slide:
		slide.kill()
	var end := FULL-BAR if open else 0.0
	if stage.reduced or is_equal_approx(end,lift):
		move_sheet(end)
	else:
		slide = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		slide.tween_method(move_sheet,lift,end,0.2)

func move_sheet(value: float) -> void:
	lift = value
	stage.drawer_lift = lift
	size.y = BAR+lift
	position.y = stage.size.y-size.y
	var progress := lift/(FULL-BAR)
	strip.visible = progress<0.15
	strip.modulate.a = 1.0-smoothstep(0,0.15,progress)
	sheet.visible = progress>=0.15
	sheet.modulate.a = smoothstep(0.15,0.42,progress)
	tip.visible = lift<1
	queue_redraw()

func limit() -> float:
	return maxf(0,owned.size()*STEP-ROW.size.x)

func scroll_to(value: float, animate: bool) -> void:
	if snap:
		snap.kill()
	var end := clampf(value,0,limit())
	if animate and not stage.reduced:
		snap = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		snap.tween_method(move_row,scroll,end,0.14)
	else:
		move_row(end)

func move_row(value: float) -> void:
	scroll = value
	row.position.x = maxf(0,(ROW.size.x-owned.size()*STEP)/2)-scroll
	queue_redraw()

func cancel() -> void:
	if tracking:
		scroll_to(origin,false)
		expand(expanded)

# 무대에서 잡은 손은 선택 바를 지나도 끝까지 무대에 남는다.
func handle(event: InputEvent, id: int, pointer: bool, at: Vector2) -> bool:
	if pointer and event.pressed and not event.canceled:
		if not expanded and not get_rect().has_point(at):
			return false
		if slide and slide.is_running():
			return true
		if not tracking:
			finger = id
			tracking = true
			start = at
			origin = scroll
			gesture = Gesture.TAP
			if snap:
				snap.kill()
		return true
	if not tracking or finger!=id:
		return expanded
	if pointer and event.canceled:
		cancel()
		return true
	var delta := at-start
	if gesture==Gesture.TAP and delta.length()>SLOP:
		gesture = Gesture.SCROLL if absf(delta.x)>absf(delta.y) else Gesture.SLIDE
		if gesture==Gesture.SLIDE and slide:
			slide.kill()
	if gesture==Gesture.SCROLL and not expanded:
		move_row(clampf(origin-delta.x,0,limit()))
	elif gesture==Gesture.SLIDE:
		move_sheet(clampf((FULL-BAR if expanded else 0.0)-delta.y,0,FULL-BAR))
	if pointer:
		tracking = false
		match gesture:
			Gesture.SLIDE:
				expand(delta.y<SWIPE if expanded else delta.y < -SWIPE)
			Gesture.SCROLL:
				if not expanded:
					var target := snappedf(scroll,STEP)
					if absf(scroll-origin)<STEP/2 and absf(delta.x)<STEP/2:
						target = origin
					elif limit()-scroll<STEP/2:
						target = limit()
					scroll_to(target,true)
			Gesture.TAP:
				tap(start-position)
	return true

func tap(local: Vector2) -> void:
	if expanded:
		if local.y<0:
			expand(false)
		elif local.y<58:
			toggle.pressed.emit()
		else:
			for pad in grid:
				if pad.get_rect().has_point(local):
					pad.pressed.emit()
					return
	elif ROW.has_point(local):
		for pad in row.get_children():
			if pad.get_rect().has_point(local-strip.position-row.position):
				pad.pressed.emit()
				return
	elif MORE.has_point(local) or local.y<ROW.position.y:
		toggle.pressed.emit()

func draw_toy(pad: Button, index: int, width: float) -> void:
	var c := pad.size/2
	var has := index in owned
	var r := width/2+5
	pad.draw_circle(c,r,Palette.DUSK,true,-1,true)
	if index==selected:
		pad.draw_circle(c,r+2,Palette.GOLD,false,3,true)
	var shape := Toys.box(index).size
	var foot := c+Vector2(0,width*shape.y/shape.x/2)
	Toys.draw(pad,index,foot,width,Vector2.ONE,Color.WHITE if has else Color(Palette.MIST,0.44))
	if not has:
		var lock := c+Vector2(20,19)
		pad.draw_circle(lock,10,Palette.NIGHT,true,-1,true)
		pad.draw_arc(lock,3.6,PI,TAU,12,Palette.MIST,2,true)
		pad.draw_rect(Rect2(lock-Vector2(5,0),Vector2(10,7)),Palette.MIST)

func _draw() -> void:
	draw_style_box(background,Rect2(Vector2.ZERO,size))
	draw_line(Vector2(190,10),Vector2(230,10),Palette.MIST,4,true)
	if sheet.visible:
		var p := Vector2(370,33)
		draw_circle(p,19,Palette.DUSK,true,-1,true)
		draw_polyline([p+Vector2(-8,-3),p+Vector2(0,4),p+Vector2(8,-3)],Palette.LIGHT,3,true)
	elif strip.visible:
		draw_style_box(tile,MORE)
		for i in 4:
			draw_rect(Rect2(MORE.position+Vector2(21+(i%2)*13,10+(i/2)*13),Vector2(9,9)),Palette.GOLD)
		draw_string(Palette.FONT,MORE.position+Vector2(0,51),"%d / %d"%[owned.size(),grid.size()],HORIZONTAL_ALIGNMENT_CENTER,MORE.size.x,16,Palette.LIGHT)
		if limit()>0:
			var width := ROW.size.x*ROW.size.x/(STEP*owned.size())
			var x := ROW.position.x+(ROW.size.x-width)*scroll/limit()
			draw_line(Vector2(x,89),Vector2(x+width,89),Palette.MIST,3,true)
