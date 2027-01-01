extends RefCounted

# 방송마다 다른 소품이 튀고, 콤보가 끊기면 우수수 떨어지고, 특별 엔딩에서는 쏟아진다.
# 앞쪽 접점과 박자 예고를 가리지 않게 늘 주인공보다 먼저 그리고 양옆으로 보낸다.
const Track = preload("res://game/show_catalog.gd").Track
const Kitchen = preload("res://game/kitchen.gd")
const Cutin = preload("res://game/cutin.gd")
const Captions = preload("res://game/caption_desk.gd")
const StudioCast = preload("res://game/studio_cast.gd")
const FALL := 720.0   # 떨어진 소품이 화면 밖으로 나가는 시간
var on: Control

func _init(stage: Control) -> void:
	on = stage

static func luck(seed_at: float) -> float:
	return fposmod(sin(seed_at*12.9)*437.5,1.0)

# 5콤보부터 칠 때마다 튀어 오른다. 피버가 오를수록 많아진다.
func fling() -> void:
	var play = on.play
	var t: int = on.t
	if on.reduced or not on.live or play.watch or play.practice>=0 or t>=play.ending_ms:
		return
	if play.continuous:
		# 튀는 소품이 뒤쪽 박자 동작을 가리거나 예고처럼 보이지 않게 한다.
		return
	drop()
	if on.stats.combo<5:
		return
	var many: int = 1+on.light_level()
	var from: float = on.size.y*0.32+(on.size.y*0.68-90)*(0.42 if play.is_studio else 0.5)
	for i in range(play.window_start(t),play.notes.size()):
		var n: Dictionary = play.notes[i]
		if n.at>t+play.window_ms:
			break
		if n.demo or n.hit<0 or n.hit>t:
			continue
		var u: float = (t-n.hit)/980.0
		if u>=1:
			continue
		for j in many:
			var side := 1 if (i+j)%2 else -1
			var spin := luck(i*7+j)
			var at := Vector2(210+side*(64+(96+j*18+40*spin)*u),from-(640+50*j-90*spin)*u+(800+30*j)*u*u)
			# 콤보와 별을 덮지 않게 내려오면서 작아진다.
			draw(at,(62.0+16*spin)*smoothstep(0,0.1,u)*(1-smoothstep(0.74,0.98,u)),side*(30+300*spin)*u)

# 콤보가 끊기면 조명이 퍽 나가며 소품이 힘없이 떨어진다. 뒤쪽 출연자는 가리지 않는다.
func drop() -> void:
	var age: float = on.t-on.lighting.broke_at
	if age<0 or age>=FALL:
		return
	var many: int = on.lighting.broke_many
	var top: float = on.size.y*0.32+60
	for j in many:
		var spin := luck(j*3+1)
		var u := clampf((age-60*luck(j*5+2))/(FALL-60),0,1)
		if u<=0:
			continue
		var x := 36+(348.0/maxi(1,many-1))*j
		var y := top+90*spin-90*u+(on.size.y-top+150)*u*u
		draw(Vector2(x,y),60+14*spin,(spin-0.5)*420*u)

# 특별 엔딩의 사진 뒤로 양옆에서 솟았다 떨어진다.
func party(ms: float) -> void:
	for j in 14:
		var u := (ms-90*(j%7)-40*luck(j))/1150.0
		if u<=0 or u>=1:
			continue
		var side := 1 if j%2 else -1
		var spin := luck(j*3+4)
		var x := 210+side*(196-(150*spin+30)*u)
		var y: float = on.size.y*(0.98-(2.9+0.5*spin)*u+(2.9+0.4*spin)*u*u)
		draw(Vector2(x,y),66+18*spin,side*(60+300*spin)*u)

func draw(at: Vector2, width: float, angle: float) -> void:
	if width<1:
		return
	var track: int = on.active_channel()
	var studio: StudioCast = on.studio_cast
	if on.play.is_studio:
		track = studio.scene_at(on.play,on.t)
	var tilt := deg_to_rad(angle*0.4)
	match track:
		Track.PUDDING:
			# 원화를 그대로 줄여 쓴다.
			on.draw_set_transform(at,tilt)
			on.draw_texture_rect_region(Kitchen.PROPS,Rect2(-width*0.5,-width*0.37,width,width*0.74),Kitchen.PUDDING[0])
		Track.MOCHI:
			# 절구 위로 튀는 떡과 같은 그림이다.
			on.draw_set_transform(at,tilt)
			on.draw_texture_rect_region(on.cast.poses["mochi"].tex,Rect2(-width*0.45,-width*0.35,width*0.9,width*0.7),Rect2(805,738,106,82))
		Track.BLEEP:
			studio.stamp(StudioCast.UP.at,at+Vector2(0,width*0.4),width/420.0,angle*0.4)
		Track.CAPTION:
			on.draw_set_transform(at,tilt)
			studio.captions.key(Captions.UP,Vector2(0,width*0.45),Vector2.ONE*width/400.0,Color.WHITE)
		Track.CUTIN:
			Cutin.draw(on,Cutin.Kind.SKULL,at,width,angle*0.4)
		Track.EDIT:
			var ball := StudioCast.EditDesk.BALL
			var tall := width*ball.size.y/ball.size.x
			on.draw_set_transform(at,tilt)
			on.draw_texture_rect_region(studio.edits.sheet,Rect2(-width*0.5,-tall*0.5,width,tall),ball)
		Track.CAMERA:
			studio.stamp(StudioCast.CameraDesk.UP.at,at+Vector2(0,width*0.5),width/380.0,angle*0.4,1.0,studio.cameras.sheet)
		_:
			on.prop(at,width,angle+(90 if track==Track.PENGUIN else 0))
	on.draw_set_transform(Vector2.ZERO)
