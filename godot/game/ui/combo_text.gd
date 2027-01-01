extends Control

# 숫자는 자릿수마다 같은 칸을 쓰고, 글은 글자의 실제 폭만큼 칸을 준다. 긴 낱말은 WORD_ROOM 안에 들도록 함께 줄인다.
const Palette = preload("res://game/palette.gd")
const Round = preload("res://game/round.gd")
const GOLD = preload("res://game/ui/combo_gold.gdshader")
const DIGIT := Vector2(17,34)
const SYLLABLE := Vector2(19,28)
const WORD_ROOM := 46.0
const WORD_PX := 22
const GOLD_AT := 25
const FULL_SIZE := 50

var text := ""
var digits: bool
var cell: Vector2
var rest := Vector2.ONE
var widths := PackedFloat32Array()
var starts := PackedFloat32Array()
var glyphs: Array[Label] = []
var gold := false
var settled := false

func _init(is_number: bool) -> void:
	digits = is_number
	cell = DIGIT if digits else SYLLABLE
	hide()

func add_glyph() -> void:
	var letter := Label.new()
	letter.mouse_filter = MOUSE_FILTER_IGNORE
	letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	letter.add_theme_font_override("font",Palette.FONT)
	letter.add_theme_font_size_override("font_size",30 if digits else 22)
	letter.add_theme_color_override("font_shadow_color",Palette.NIGHT)
	letter.add_theme_constant_override("shadow_offset_x",0)
	letter.add_theme_constant_override("shadow_offset_y",1)
	letter.add_theme_constant_override("shadow_outline_size",5)
	letter.size = cell
	letter.pivot_offset = cell/2
	add_child(letter)
	glyphs.append(letter)

# 25까지는 매 타 눈에 띄게 키우고 이후에는 완만하게 키운다.
# 세 자리부터는 차례 안내에 닿지 않게 폭만 좁힌다.
func set_count(count: int, reduced: bool) -> void:
	var early := clampi(count,5,GOLD_AT)-5
	var late := clampi(count,GOLD_AT,FULL_SIZE)-GOLD_AT
	var growth := 0.86+early*(0.020 if digits else 0.015)+late*0.004
	var width := minf(growth,1.0 if count>=100 else 1.26)
	rest = Vector2.ONE if reduced or count<5 else Vector2(width,growth)
	text = str(count) if digits else (tr("HUD_FEVER") if count>=Round.FEVER else tr("HUD_COMBO"))
	settled = false
	gold = count>=(GOLD_AT if digits else Round.FEVER)
	measure()
	size = Vector2(starts[-1]*rest.x,cell.y)
	pivot_offset = size*Vector2(0.65 if digits else 0.0,0.5)
	while glyphs.size()<text.length():
		add_glyph()
	for i in glyphs.size():
		var letter := glyphs[i]
		letter.visible = i<text.length()
		if not letter.visible:
			continue
		letter.size = Vector2(widths[i],cell.y)
		letter.pivot_offset = letter.size/2
		letter.text = text[i]
		letter.add_theme_color_override("font_color",Palette.BEAT_GOLD if gold else Palette.LIGHT)
		if gold and not letter.material:
			var foil := ShaderMaterial.new()
			foil.shader = GOLD
			foil.set_shader_parameter("cell",cell)
			foil.set_shader_parameter("top_color",Palette.LIGHT)
			foil.set_shader_parameter("foot_color",Palette.RED)
			letter.material = foil
		elif not gold:
			letter.material = null

func measure() -> void:
	widths.clear()
	starts = PackedFloat32Array([0.0])
	var px := WORD_PX
	if not digits:
		var wide := 0.0
		for letter in text:
			wide += Palette.FONT.get_char_size(letter.unicode_at(0),WORD_PX).x+1
		px = floori(WORD_PX*minf(1.0,WORD_ROOM/wide))
	for letter in text:
		widths.append(cell.x if digits else Palette.FONT.get_char_size(letter.unicode_at(0),px).x+float(px)/WORD_PX)
		starts.append(starts[-1]+widths[-1])
	for letter in glyphs:
		if not digits:
			letter.add_theme_font_size_override("font_size",px)

func letter_x(i: int) -> float:
	return (starts[i]+widths[i]/2)*rest.x-widths[i]/2

# 같은 판정 시각은 같은 모양으로 그린다. 연타·되감기에도 이전 동작이 쌓이지 않는다.
static func pop(age: int) -> float:
	if age<=0 or age>=210:
		return 0.0
	if age<40:
		return smoothstep(0,40,age)
	if age<145:
		return lerpf(1,-0.14,smoothstep(40,145,age))
	return lerpf(-0.14,0,smoothstep(145,210,age))

func animate(count: int, hit_age: int, fever_age: int) -> void:
	var entry := count>=Round.FEVER and fever_age>=0 and fever_age<315
	var shine := count>=GOLD_AT and fever_age>=0 and fever_age<480
	var active := (hit_age>=0 and hit_age<300) or entry or shine
	if settled and not active:
		return
	settled = not active
	if digits:
		bounce_digits(count,hit_age)
	else:
		bounce_word(fever_age if entry else hit_age,entry,count%5==0)
	if gold:
		# 25콤보의 빛은 다음 타를 쳐도 숫자에서 '버'까지 한 번만 지나간다.
		var head := (fever_age-140)/68.0 if shine else -1.0
		for i in text.length():
			var x := head-i-(0 if digits else 2)
			glyphs[i].material.set_shader_parameter("gleam",clampf(x,-1,2))

func bounce_digits(count: int, age: int) -> void:
	var pulse := pop(age)
	var accent := count==Round.FEVER or count==GOLD_AT
	var milestone := count%5==0
	var weight := 1.0 if accent else 0.5 if milestone else 0.0
	scale = Vector2.ONE+Vector2(0.15,0.12)*pulse*weight
	var press := 1.0-smoothstep(0,35,age) if age>=0 else 0.0
	for i in text.length():
		var letter := glyphs[i]
		# 보통은 바뀐 자리만, 10·100처럼 올림이 생기면 그 자리까지 튀긴다.
		var place := 10**(text.length()-i-1)
		var changed := count%place==0 or accent
		var lift := pulse if changed else 0.0
		var squash := press if changed else 0.0
		var stretch := 0.10 if milestone else 0.21
		# 글자가 커질수록 위아래 여백은 줄어든다. 튀는 순간에도 막대를 비운다.
		var height := minf(1.43/scale.y,rest.y*(1.0+stretch*lift-0.15*squash))
		letter.scale = Vector2(rest.x*(1.0+0.07*lift+0.10*squash),height)
		letter.position = Vector2(letter_x(i),1.5*squash-lift)
		letter.rotation_degrees = 0.0 if milestone else -4.0*lift

func bounce_word(age: int, entry: bool, milestone: bool) -> void:
	var pulse := pop(age-45) if entry or milestone else 0.0
	scale = Vector2.ONE*(1.0+pulse*(0.12 if entry else 0.06))
	rotation_degrees = -4.0*pulse
	for i in text.length():
		var letter := glyphs[i]
		var lift := 0.0
		if entry:
			lift = pop(age-45-i*60)
		elif milestone:
			lift = 0.5*pop(age-45-i*45)
		letter.scale = rest*Vector2(1.0+0.08*lift,1.0+0.18*lift)
		letter.position = Vector2(letter_x(i),-3.5*lift)
		letter.rotation_degrees = (-6.0 if i==0 else 7.0)*lift
