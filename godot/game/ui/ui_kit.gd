extends RefCounted

const Palette = preload("res://game/palette.gd")
const Catalog = preload("res://game/show_catalog.gd")
const Track = Catalog.Track
const AirButton = preload("res://game/air_button.gd")
const Goals = preload("res://game/goals.gd")
const Rewards = preload("res://game/rewards.gd")
const TV = preload("res://art/tv/tv.png")
const FONT = Palette.FONT
var reward_sheets: Dictionary[String, Texture2D] = {}
const INK := Palette.INK
const PAPER := Palette.PAPER
const GOLD := Palette.GOLD   # 켜진 상태와 배지
const RED := Palette.RED    # 가장 중요한 단추 하나
const NIGHT := Palette.NIGHT  # 벽, 그리고 카드 위의 제목 글자
const DUSK := Palette.DUSK   # 벽 위의 보통 단추
const SOFT := Palette.SOFT   # 카드 위의 보통 단추
const LIGHT := Palette.LIGHT
const MIST := Palette.MIST   # 벽 위의 작은 글자와 아이콘
const EDGE := 36.0  # 방송 선택에서 로고, 제목, 별, 시작 단추가 시작하는 세로선
const ANTENNA_TOP := 120.0 # 상단 아이콘과 방송국 이름 아래에 안테나가 들어갈 높이
const PAD := 24.0   # 카드 안쪽 여백
const MenuRow = preload("res://game/ui/menu_row.gd")
const Session = preload("res://game/session.gd")
const Mode = Session.Mode

var game: BroadcastGame
var styles := {}
var empty := StyleBoxEmpty.new()
var selected_style := box(GOLD,12,0)

func _init(owner: BroadcastGame) -> void:
	game = owner

# 버튼에서 시작한 포인터는 화면이 바뀌거나 밖으로 이동해도 떼기까지 UI 소유다.
var button_pointers: Dictionary[int, bool] = {}
const TOP_BUTTONS := ["sound","pause","skip_lessons"]

# 연습 중에만 보인다. 버튼 터치는 무대 입력과 분리한다.
func lesson_controls(title: String, skip: Callable, y := 6.0) -> void:
	var tag := words(title,y,28,16,GOLD,12,94)
	tag.add_theme_stylebox_override("normal",box(NIGHT,14,0))
	game.hud.lesson = tag
	game.hud.skip_lessons = button(tr("UI_SKIP"),Rect2(12,y+30,94,48),skip,PAPER,16)
	game.hud.skip_lessons.accessibility_name = tr("UI_SKIP_A11Y")

func button_touch(event: InputEvent, id: int) -> bool:
	if not event.pressed or event.canceled:
		return button_pointers.erase(id)
	button_pointers.erase(id)
	for key in TOP_BUTTONS:
		var control: Control = game.hud.get(key)
		if control and control.is_visible_in_tree() and control.get_global_rect().has_point(event.position):
			button_pointers[id] = true
			return true
	return false

func box(color: Color, radius := 16, border := 2, shadow := 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.set_border_width_all(border)
	style.border_color = INK
	style.shadow_size = shadow
	style.shadow_offset = Vector2(0,shadow)
	style.shadow_color = INK
	return style

func put(node: Control, rect: Rect2) -> Control:
	game.ui.add_child(node)
	node.position = rect.position
	node.size = rect.size
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node

func card_box(radius := 26, border := 0) -> StyleBoxFlat:
	var style := box(PAPER,radius,border)
	style.shadow_size = 18
	style.shadow_offset = Vector2(0,8)
	style.shadow_color = Color(0.05,0.06,0.13,0.42)
	return style

func panel(rect: Rect2, color: Color, radius := 16, border := 2) -> Panel:
	var node = put(Panel.new(),rect)
	node.add_theme_stylebox_override("panel",card_box(radius,border) if color==PAPER and radius>=20 else box(color,radius,border))
	return node

# 카드 안쪽을 y=0부터 채운 뒤 부른다. 위아래 여백이 같아지도록 높이를 맞추고 화면 가운데로 옮긴다.
func settle(card: Control, bottom: float) -> void:
	card.size.y = bottom+PAD
	var top := roundf((game.board.size.y-card.size.y)/2)
	for i in range(card.get_index(),game.ui.get_child_count()):
		game.ui.get_child(i).position.y += top

# 언어마다 글 길이가 다르다. 정한 자리에 들어갈 때까지 글자를 줄이고, 글이나 자리가 바뀌면 다시 잰다.
const SMALLEST := 12
const ICON_ROOM := 1.34   # 단추 글자 앞 아이콘의 폭. 글자 크기에 곱한다.

static func fit_label(label: Label, floor_px := SMALLEST) -> Label:
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	watch_fit(label,floor_px)
	return label

static func fit_button(b: Button, floor_px := SMALLEST) -> Button:
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	watch_fit(b,floor_px)
	return b

static func watch_fit(node: Control, floor_px: int) -> void:
	node.set_meta("fit_floor",floor_px)
	if not node.has_meta("fit"):
		var check := refit.bind(node.get_instance_id())
		node.resized.connect(check)
		node.draw.connect(check,CONNECT_DEFERRED)
	refit(node.get_instance_id())

static func refit(id: int) -> void:
	var node := instance_from_id(id) as Control
	if not node or not node.has_meta("fit_floor"):
		return
	var now := node.get_theme_font_size("font_size")
	var last: Vector2i = node.get_meta("fit",Vector2i.ZERO)   # 처음 정한 크기와 맞춘 크기
	var px := last.x if now==last.y else now
	var base := px
	var room := node.size.x-node.get_theme_stylebox("normal").get_minimum_size().x
	if room<=0:
		node.set_meta("fit",Vector2i(base,now))
		return
	if node is Label and node.size.x>=420:
		room = 420-2*PAD   # 화면 폭을 다 쓰는 글도 카드 밖으로 나가지 않는다.
	if node is Button:
		room -= 8   # 글이 단추 끝에 붙지 않게 한다.
	var floor_px: int = mini(node.get_meta("fit_floor"),base)
	var icon: float = node.get_meta("fit_icon",0.0)
	while px>floor_px and FONT.get_multiline_string_size(node.text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x+icon*px>room:
		px -= 1
	node.set_meta("fit",Vector2i(base,px))
	if px!=now:
		node.add_theme_font_size_override("font_size",px)

func words(value: String, y: float, height: float, px := 20, color := INK, x := 0.0, width := 420.0) -> Label:
	var node = put(Label.new(),Rect2(x,y,width,height))
	node.text = tr(value)
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	node.add_theme_font_override("font",FONT)
	node.add_theme_font_size_override("font_size",px)
	node.add_theme_color_override("font_color",color)
	return fit_label(node)

func pro_badge(x: float, y: float, crown := false) -> Label:
	var width := 88 if crown else 48
	var label := words(tr("UI_PRO_CROWN") if crown else "PRO",y,24,16,GOLD,x,width)
	label.add_theme_stylebox_override("normal",box(NIGHT,12,0))
	return label

func button(value: String, rect: Rect2, action: Callable, color := SOFT, px := 18) -> Button:
	var b = put(Button.new(),rect)
	b.text = tr(value)
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font",FONT)
	b.add_theme_font_size_override("font_size",px)
	style_button(b,color)
	if color in [RED,GOLD,DUSK] and rect.size.y>=48 and not game.stage.reduced:
		b.button_down.connect(press_feedback.bind(b,true))
		b.button_up.connect(press_feedback.bind(b,false))
	b.pressed.connect(game.sound.tap.play)
	if action.is_valid():
		b.pressed.connect(action)
	return fit_button(b)

# 테두리 안쪽으로 빛이 눌렸다 사라진다. 버튼의 터치 범위는 고정한다.
func press_feedback(b: Button, down: bool) -> void:
	var old: Tween = b.get_meta("press_tween") if b.has_meta("press_tween") else null
	if old:
		old.kill()
	var tween := b.create_tween()
	b.set_meta("press_tween",tween)
	if down:
		tween.tween_property(b,"modulate",Color(0.88,0.88,0.88),0.06)
	else:
		tween.tween_property(b,"modulate",Color.WHITE,0.12)

# 테두리 없이 아래쪽 두께만 있는 단추. 누르면 두께가 사라진다.
func style_button(b: Button, color: Color) -> void:
	if not styles.has(color):
		var regular := flat(color)
		styles[color] = {"normal":regular, "hover":regular, "pressed":flat(color.darkened(0.07),true), "disabled":regular}
	var ink := LIGHT if color in [RED,DUSK] else Color(LIGHT,0.5) if color.a<1 else INK
	for state in styles[color]:
		b.add_theme_stylebox_override(state,styles[color][state])
		b.add_theme_color_override("font_"+state+"_color",ink)
	b.add_theme_color_override("font_color",ink)

# 줄을 묶는 밝은 판. 줄은 menu_row로 넣는다.
func row_group(parent: Container) -> VBoxContainer:
	var plate := PanelContainer.new()
	plate.add_theme_stylebox_override("panel",box(LIGHT,18,0))
	parent.add_child(plate)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation",0)
	plate.add_child(rows)
	return rows

func menu_row(rows: Container, kind: MenuRow.Kind, title: String, note := "", action := Callable()) -> MenuRow:
	var row := MenuRow.new(kind,title,note)
	if action.is_valid():
		row.pressed.connect(game.sound.tap.play)
		row.pressed.connect(action)
	rows.add_child(row)
	return row

# 누르면 고를 것이 펼쳐지는 줄. options는 [이름, 설명]의 목록이고 chosen은 지금 고른 번호를 돌려준다.
func select_row(rows: Container, title: String, options: Array, chosen: Callable, action: Callable) -> MenuRow:
	var row := MenuRow.new(MenuRow.Kind.SELECT,title)
	row.pressed.connect(game.sound.tap.play)
	row.pressed.connect(func(): open_list(row,options,chosen.call(),action))
	rows.add_child(row)
	return row

# 줄 바로 아래에 펼치고, 자리가 모자라면 위로 펼친다. 목록 밖을 누르면 닫힌다.
func open_list(row: MenuRow, options: Array, chosen: int, action: Callable) -> void:
	close_list()
	var cover: Button = put(Button.new(),Rect2(Vector2.ZERO,game.board.size))
	cover.mouse_filter = Control.MOUSE_FILTER_STOP
	cover.focus_mode = Control.FOCUS_NONE
	cover.accessibility_name = tr("UI_CLOSE")
	var dim := StyleBoxFlat.new()
	dim.bg_color = Color(NIGHT,0.28)
	for state in ["normal","hover","pressed","disabled"]:
		cover.add_theme_stylebox_override(state,dim)
	cover.pressed.connect(close_list)
	var sheet := PanelContainer.new()
	var back := card_box(18,2)
	back.bg_color = LIGHT
	back.border_color = SOFT.darkened(0.08)
	back.shadow_size = 16
	back.shadow_offset = Vector2(0,6)
	back.shadow_color = Color(INK,0.28)
	sheet.add_theme_stylebox_override("panel",back)
	cover.add_child(sheet)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",0)
	sheet.add_child(column)
	var made: Array[MenuRow] = []
	for i in options.size():
		var item := menu_row(column,MenuRow.Kind.CHOICE,options[i][0],options[i][1],func():
			close_list()
			action.call(i))
		item.choose(i==chosen)
		made.append(item)
	var at: Vector2 = cover.get_global_transform().affine_inverse()*(row.get_global_transform()*Vector2.ZERO)
	var height := sheet.get_combined_minimum_size().y
	var below := at.y+row.size.y+4
	sheet.position = Vector2(at.x,below if below+height<=game.board.size.y-12 else at.y-height-4)
	sheet.size = Vector2(row.size.x,height)
	game.hud.list = cover
	game.hud.list_items = made

func close_list() -> bool:
	if not game.hud.has("list"):
		return false
	var tools: bool = game.hud.list==game.hud.get("tools")
	if tools or game.hud.has("lineup"):
		game.dial.show()
		game.hud.erase("lineup")
		game.hud.erase("lineup_tabs")
	game.hud.list.hide()
	if not tools:
		game.hud.list.queue_free()
	game.hud.erase("list")
	game.hud.erase("list_items")
	return true

# 나란히 놓고 하나를 고르는 칸. 고른 칸만 노란색이다. 누르면 action에 칸 번호를 넘긴다.
func choices(parent: Control, names: Array, action: Callable, px := 18) -> Array[Button]:
	var track := PanelContainer.new()
	var back := box(SOFT,16,0)
	back.set_content_margin_all(4)
	track.add_theme_stylebox_override("panel",back)
	parent.add_child(track)
	var row := row_pair(track)
	row.add_theme_constant_override("separation",4)
	var made: Array[Button] = []
	for i in names.size():
		made.append(row_button(row,names[i],action.bind(i),SOFT,px,44))
	return made

func pick(buttons: Array[Button], chosen: int) -> void:
	for i in buttons.size():
		var b := buttons[i]
		var style: StyleBox = empty
		if i==chosen:
			style = selected_style
		for state in ["normal","hover","pressed","disabled"]:
			b.add_theme_stylebox_override(state,style)
		for state in ["font_color","font_hover_color","font_pressed_color"]:
			b.add_theme_color_override(state,INK if i==chosen else Color(INK,0.72))

# 난이도 결과, 구간 연습, 방송 기록과 오늘의 방송은 그림 옆에 한 가지 수치를 크게 놓는다.
func score_panel(panel: Panel, art: Control, caption: String, figure: String) -> VBoxContainer:
	panel.add_theme_stylebox_override("panel",box(LIGHT,18,0))
	panel.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	panel.add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var score := VBoxContainer.new()
	score.alignment = BoxContainer.ALIGNMENT_CENTER
	score.add_theme_constant_override("separation",0)
	panel.add_child(score)
	score.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	score.anchor_right = 0.52
	row_text(score,caption,18)
	row_text(score,figure,46,62)
	return score

func score_stars(score: Container, rating: float) -> Goals:
	var stars := Goals.new(Goals.earned(rating),false)
	stars.crownless = true
	stars.custom_minimum_size = Vector2(32*0.83*3,32)
	stars.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	score.add_child(stars)
	return stars

func card_column(title_text: String, close: Callable, icon: Button = null, subtitle := "") -> VBoxContainer:
	var center := CenterContainer.new()
	put(center,Rect2(Vector2.ZERO,game.board.size))
	var card := PanelContainer.new()
	card.custom_minimum_size.x = 384
	card.add_theme_stylebox_override("panel",card_box(26,0))
	center.add_child(card)
	var margin := MarginContainer.new()
	for side in ["top","bottom","left","right"]:
		margin.add_theme_constant_override("margin_"+side,24)
	card.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",12)
	margin.add_child(column)
	var row := row_pair(column)
	var titles: Container = row
	if subtitle:
		titles = VBoxContainer.new()
		titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		titles.add_theme_constant_override("separation",0)
		row.add_child(titles)
	var heading := fit_label(row_text(titles,title_text,27,34 if subtitle else 48),16)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	heading.autowrap_mode = TextServer.AUTOWRAP_OFF
	if subtitle:
		var sub := fit_label(row_text(titles,subtitle,16,22))
		sub.autowrap_mode = TextServer.AUTOWRAP_OFF
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		sub.add_theme_color_override("font_color",Color(INK,0.72))
	if icon:
		icon.reparent(row,false)
		icon.custom_minimum_size = Vector2(60,60)
	elif close.is_valid():
		var dismiss := row_button(row,tr("UI_CLOSE"),close,SOFT,18,48)
		dismiss.size_flags_horizontal = Control.SIZE_FILL
		dismiss.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dismiss.custom_minimum_size.x = 72
	return column

func row_pair(parent: Container) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",12)
	parent.add_child(row)
	return row

func row_button(parent: Container, text: String, action: Callable, color := SOFT, px := 18, height := 54) -> Button:
	var b: Button = button(text,Rect2(0,0,0,height),action,color,px)
	b.custom_minimum_size.y = height
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.reparent(parent,false)
	return b

# 단추 아래 줄에 이동할 방송이나 난이도를 보여 준다. 공유 스타일은 바꾸지 않는다.
func button_note(b: Button, note: String) -> Label:
	b.accessibility_name = b.text+" · "+note
	for state in ["normal","hover","pressed","disabled"]:
		var style := b.get_theme_stylebox(state).duplicate() as StyleBox
		style.content_margin_bottom = style.get_margin(SIDE_BOTTOM)+18
		b.add_theme_stylebox_override(state,style)
	var label := words(note,0,20,15,b.get_theme_color("font_color"))
	label.reparent(b,false)
	label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	label.offset_top = -27
	label.offset_left = 6
	label.offset_right = -6
	label.offset_bottom = -7
	return label

# 단추 글자 앞에 아이콘을 나란히 가운데 정렬해 그린다. text는 화면 읽기 프로그램과 검사를 위해 유지한다.
func button_icon(b: Button, kind: AirButton.Icon, offset_y := 0.0) -> Button:
	var ink := b.get_theme_color("font_color")
	b.set_meta("fit_icon",ICON_ROOM)
	refit(b.get_instance_id())
	for look in ["font_color","font_focus_color","font_hover_color","font_pressed_color","font_disabled_color","font_hover_pressed_color"]:
		b.add_theme_color_override(look,Color.TRANSPARENT)
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	b.draw.connect(func():
		var px := b.get_theme_font_size("font_size")
		var icon_size := roundf(px*1.24)
		var gap := roundf(px*0.10)
		var label_size := FONT.get_string_size(b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,px)
		var down := b.get_draw_mode() in [BaseButton.DRAW_PRESSED,BaseButton.DRAW_HOVER_PRESSED]
		var cy := (b.size.y-(0.0 if down else 4.0))*0.5+offset_y
		# 아이콘 칸 양옆의 투명 여백을 감안해 조금 왼쪽으로 당겨 시각적 중심을 맞춘다.
		var total := icon_size+gap+label_size.x
		var start := roundf((b.size.x-total)*0.5-icon_size*0.08)
		var cell := Rect2(AirButton.CELLS[kind]*AirButton.CELL,Vector2.ONE*AirButton.CELL)
		b.draw_texture_rect_region(AirButton.ART,Rect2(start,roundf(cy-icon_size*0.5),icon_size,icon_size),cell,ink)
		b.draw_string(FONT,Vector2(start+icon_size+gap,cy+px*0.36),b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,ink)
	)
	return b

func row_text(parent: Container, text: String, px := 16, height := 26) -> Label:
	var label: Label = words(text,0,height,px)
	label.custom_minimum_size.y = height
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.reparent(parent,false)
	# 세로로 쌓은 글은 카드 폭에서 줄을 바꾼다. 가로로 나란한 글은 제 폭을 지킨다.
	label.remove_meta("fit_floor")
	label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	if parent is VBoxContainer:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

func flat(color: Color, down := false) -> StyleBoxFlat:
	var style: StyleBoxFlat = box(color,16,0,0)
	style.border_color = Color(color.darkened(0.24),color.a)
	style.border_width_bottom = 0 if down else 4
	if color==RED or color==GOLD:
		style.set_corner_radius_all(19)
		style.border_color = color.lerp(INK,0.38)
		style.shadow_size = 0 if down else 4
		style.shadow_offset = Vector2(0,2)
		style.shadow_color = Color(INK,0.16)
	return style

# 본방 시작 전에 그 편의 엔딩만 준비한다. 스티커와 다른 엔딩은 처음 볼 때 읽는다.
func reward_sheet(index: int, ending: bool) -> Texture2D:
	var path := "res://art/stickers.png"
	if ending:
		path = "res://art/special.png" if index>=Catalog.REMIX_ART else "res://art/endings.png"
	if not reward_sheets.has(path):
		reward_sheets[path] = load(path)
	return reward_sheets[path]

func reward_art(index: int, ending: bool) -> AtlasTexture:
	if not ending and index==Track.MOCHI:
		return Rewards.rabbit()
	var art := AtlasTexture.new()
	art.atlas = reward_sheet(index,ending)
	art.region = Rect2(index%3*512+5,floori(index/3.0)*512+5,502,502)
	if not ending and index == Track.PUDDING:
		art.region.size.x = 494
	if ending and index>=Catalog.REMIX_ART:
		art.region = Rect2(4+(index-Catalog.REMIX_ART)*887,4,879,879)
	art.filter_clip = true
	return art

func picture(index: int, rect: Rect2, ending := false, missing := false) -> TextureRect:
	var art := reward_art(index,ending)
	var node = put(TextureRect.new(),rect)
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.texture = art
	if missing:
		node.modulate = Color(0.18,0.1,0.04,0.22)
	return node

func air_button(kind: AirButton.Icon, x: float, action: Callable) -> Button:
	var icon := AirButton.new(kind,MIST if game.screen in [Mode.HOME,Mode.RESULT,Mode.ARCADE,Mode.CINEMA] else INK if game.screen==Mode.PAUSE else LIGHT if game.studio_mode else NIGHT)
	put(icon,Rect2(x,2,60,60))
	icon.mouse_filter = Control.MOUSE_FILTER_STOP
	icon.pressed.connect(game.sound.tap.play)
	icon.pressed.connect(action)
	return icon

func sound_button(x: float) -> Button:
	return air_button(AirButton.Icon.MUTED if game.muted else AirButton.Icon.SOUND,x,game.settings_view.mute)

# 장면 안의 글자 링크.
func menu_link(label: String, rect: Rect2, action: Callable, px := 18) -> Button:
	var link = button(label,rect,action,DUSK,px)
	for state in ["normal","hover","pressed","disabled"]:
		link.add_theme_stylebox_override(state,empty)
	link.add_theme_color_override("font_pressed_color",GOLD)
	link.add_theme_color_override("font_hover_color",GOLD)
	return link

# 방송 선택과 결과가 같은 TV를 쓴다. TV, 큰 단추, 작은 글자를 한 묶음으로 보고 남는 높이를 위아래로 나눈다.
func header_y() -> float:
	return 4+maxf(game.board.size.y-760,0)*0.08

func tv_heading_y(top: float) -> float:
	var y := 59.0+maxf(0,top-70)*0.43
	return minf(y,top-52) if top>=ANTENNA_TOP else y

func deck_gap() -> float:
	return 16.0+clampf((game.board.size.y-760)*0.21,0,36)

func tv_place() -> Vector2:
	var k: float = 420.0/game.marks.tv[0]
	var at := Vector2(0,62+maxf(0,game.board.size.y-62-(game.marks.tv[1]*k+142))/2)
	var m: Array = game.marks.screen
	game.hud.screen = Rect2(at+Vector2(m[0],m[1])*k,Vector2(m[2],m[3])*k)
	# 무대는 폭 420을 기준으로 그리므로 화면 자리에 맞춰 통째로 줄인다.
	game.stage.scale = Vector2.ONE*game.hud.screen.size.x/420
	game.stage.position = game.hud.screen.position
	game.stage.size = Vector2(420,game.hud.screen.size.y/game.stage.scale.x)
	var show := game.show_data()
	var glow := Color(show.color) if game.studio_mode else Color(show.get("floor",show.color))
	var tv_bottom: float = at.y+game.marks.tv[1]*k
	game.wall.light(glow,game.hud.screen.get_center(),tv_bottom-18.0)
	return at

# TV 속에 놓을 것을 모두 그린 뒤에 부른다. 둥근 테두리가 모서리를 덮는다.
func tv_body(at: Vector2, has_heading := false) -> void:
	var body = put(TextureRect.new(),Rect2(at,Vector2(420,game.marks.tv[1]*420.0/game.marks.tv[0])))
	body.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	body.texture = TV
	if (has_heading or game.dial.visible) and at.y<ANTENNA_TOP:
		# 짧은 화면에서는 방송국 이름 뒤로 튀어나오는 안테나만 잘라 낸다.
		var trim := floorf(47*TV.get_width()/420.0)
		var face := AtlasTexture.new()
		face.atlas = TV
		face.region = Rect2(0,trim,TV.get_width(),TV.get_height()-trim)
		body.texture = face
		var inset := trim*420/TV.get_width()
		body.position.y += inset
		body.size.y -= inset
	body.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

# 방송 선택의 세로선에 왼쪽을 맞춘 글. y는 글자의 가운데다.
func side_words(value: String, y: float, px: int, color: Color) -> Label:
	var label = words(value,y-px*0.7,px*1.4,px,color,EDGE,190)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return label

func small_link(label: String, rect: Rect2, action: Callable) -> Button:
	if game.screen in [Mode.HOME,Mode.ARCADE,Mode.CINEMA,Mode.RESULT]:
		var key := button(label,rect,action,DUSK,17 if rect.size.x>=86 else 15)
		key.add_theme_color_override("font_disabled_color",MIST)
		return key
	var link = menu_link(label,rect,action,16)
	for state in ["font_color","font_normal_color","font_disabled_color"]:
		link.add_theme_color_override(state,MIST)
	return link

# 새로 꺼낸 편성표와 사진만 짧게 펼친다.
func arrive(item: Control) -> void:
	if game.stage.reduced:
		return
	item.pivot_offset = item.size/2
	item.scale = Vector2.ONE*0.96
	item.modulate.a = 0.5
	var tween := item.create_tween()
	tween.tween_property(item,"scale",Vector2.ONE,0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(item,"modulate:a",1.0,0.12)

func fade_in() -> void:
	var shade = put(ColorRect.new(),Rect2(Vector2.ZERO,game.board.size))
	shade.color = Color(NIGHT,0.42)
	var fade = shade.create_tween()
	fade.tween_property(shade,"modulate:a",0.0,0.14)
	# 다이얼은 막 위에 있어 따로 밝힌다. 막을 지우면 이 효과도 끝나므로 지우기 전에 함께 돌린다.
	game.dial.modulate = Color(0.6,0.62,0.72)
	fade.parallel().tween_property(game.dial,"modulate",Color.WHITE,0.14)
	fade.tween_callback(shade.queue_free)
