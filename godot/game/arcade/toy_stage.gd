extends "res://game/arcade/arcade_stage.gd"

# 말랑이 만지기. 누르고, 늘리고, 던져 본다. 점수도 끝도 없다.
const Jelly = preload("res://game/arcade/jelly.gd")
const DESK := "res://art/arcade/desk.png"
const SEAM := 574.0
const CLEAN := 376.0     # 창문과 선반 아래, 빈 벽이 시작하는 높이
const TRAY := 176.0
signal felt(what: String, power: float)
var desk: Texture2D
var jelly: Jelly
var kind := 3
var owned := func(_i): return true
var clock := 0.0
var beat_ms := 60000.0/84
var last_beat := -1
var song_ms := -1.0      # 배경 음악의 시각. 말랑이가 박자에 맞춰 살짝 들썩인다.
var quiet := 0.0
var taut := false
var marks: Array = []     # 누른 자리에 남는 동그라미
static var alphas := {}

func _init(installed := {}) -> void:
	desk = load(installed.get(DESK,DESK))

func choose(index: int) -> void:
	kind = index
	var sheet := Toys.sheet(index)
	var path: String = Toys.SHEETS[index/6]
	if not alphas.has(path):
		var image := sheet.get_image()
		if image.is_compressed():
			image.decompress()
		alphas[path] = image
	jelly = Jelly.new(Toys.box(index),sheet.get_size(),minf(236,size.x*0.56) if live else minf(size.x*0.44,size.y*0.52),Toys.LIST[index],alphas[path])
	fit()
	jelly.place(Vector2(mid(),floor_y()-jelly.size.y*(1.5 if live and not reduced else 0.5)))

func floor_y() -> float:
	return size.y-TRAY-34 if live else size.y*0.9

func fit() -> void:
	if jelly:
		jelly.room = Rect2(10,66 if live else -200,size.x-20,floor_y()-(66 if live else -200))

func refresh(ms: int) -> void:
	super(ms)

func _process(delta: float) -> void:
	if not jelly or not is_visible_in_tree():
		return
	clock += delta
	quiet -= delta
	if live or not reduced:
		jelly.update(delta)
	if song_ms>=0 and not reduced:
		var now := floori(song_ms/beat_ms)
		if now!=last_beat:
			last_beat = now
			if jelly.grabs.is_empty():
				# 납작해졌다가 돌아오는 작은 들썩임. 미리보기에서는 누가 누르듯 크게 움직인다.
				for i in jelly.vel.size():
					jelly.vel[i].y += (-34 if live else -150)*(1-float(i)/jelly.vel.size())*2
				if not live and now%2==0:
					jelly.poke(jelly.center+Vector2(60*sin(now*1.3),-20),260)
	if jelly.hit>900 and quiet<=0:
		quiet = 0.12
		felt.emit("splat",clampf(jelly.hit/2600,0.3,1))
	var far := jelly.stretch()
	if far>1.42 and not taut and not jelly.grabs.is_empty():
		taut = true
		felt.emit("stretch",far)
	elif far<1.2:
		taut = false
	while not marks.is_empty() and clock-marks[0][1]>=0.35:
		marks.pop_front()
	queue_redraw()

func press(id: int, at: Vector2) -> bool:
	if not jelly or not jelly.grab(id,at):
		return false
	marks.append([at,clock])
	felt.emit("squish",(at.y-jelly.center.y)/jelly.size.y)
	return true

func drag(id: int, at: Vector2) -> void:
	if jelly:
		jelly.drag(id,at)

func release(id: int) -> void:
	if not jelly or not jelly.grabs.has(id):
		return
	var far := jelly.stretch()
	jelly.let_go(id)
	taut = false
	felt.emit("snap" if far>1.3 else "lift",far)

func tray(index: int) -> Rect2:
	var wide := (size.x-40)/6
	return Rect2(20+(index%6)*wide,size.y-TRAY+22+(index/6)*70,wide,68)

func _draw() -> void:
	room(desk,SEAM,CLEAN)
	if not jelly:
		return
	var high := clampf((floor_y()-jelly.center.y)/jelly.size.y-0.5,0,3)
	var radius := minf(jelly.span.x,jelly.size.x)*(0.5-0.07*high)
	var foot := Vector2(clampf(jelly.center.x,radius,size.x-radius),floor_y()-6)
	draw_set_transform(foot,0,Vector2(1,0.11))
	draw_circle(Vector2.ZERO,radius,Color(0.13,0.12,0.3,0.28-0.05*high),true,-1,true)
	draw_set_transform(Vector2.ZERO)
	jelly.draw(self,Toys.sheet(kind))
	for m in marks:
		var u: float = (clock-m[1])/0.35
		draw_circle(m[0],14+46*ease_out(u),Color(LIGHT,0.75*(1-u)),false,5*(1-u)+1,true)
	if not live:
		return
	draw_rect(Rect2(0,size.y-TRAY,size.x,TRAY),Palette.NIGHT)
	draw_rect(Rect2(0,size.y-TRAY,size.x,3),INK)
	for i in Toys.LIST.size():
		var cell := tray(i)
		var has: bool = owned.call(i)
		if i==kind:
			draw_circle(cell.get_center(),32,Palette.DUSK,true,-1,true)
			draw_circle(cell.get_center(),32,GOLD,false,3,true)
		Toys.draw(self,i,Vector2(cell.get_center().x,cell.get_center().y+20),46,Vector2.ONE,Color.WHITE if has else Color(0.1,0.11,0.2,0.75))
