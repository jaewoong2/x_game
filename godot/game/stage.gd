extends Control

const Palette = preload("res://game/palette.gd")
const Catalog = preload("res://game/show_catalog.gd")
const Track = Catalog.Track
const FONT = Palette.FONT
const ROOM = preload("res://art/set.png")
const CHEF = preload("res://art/chef.png")
const Kitchen = preload("res://game/kitchen.gd")
const Chef = Kitchen.Chef
const PROPS = Kitchen.PROPS
const FANS = preload("res://art/audience.png")
const Round = preload("res://game/round.gd")
const Records = preload("res://game/records.gd")
const Cast = preload("res://game/cast.gd")
const StudioCast = preload("res://game/studio_cast.gd")
const Lighting = preload("res://game/lighting.gd")
const Toys = preload("res://game/toys.gd")
const COOK = [
	[25,44,465,416,379,455], [519,52,472,408,878,455], [1035,50,457,410,1370,455],
	[24,550,462,431,371,973], [491,550,508,431,886,973], [1015,550,508,431,1400,973]]
const PUDDING = Kitchen.PUDDING
const CHEER_MS := 1500
const CROWD = [
	[Rect2(40,65,348,359),Rect2(464,18,310,406),Rect2(868,78,339,346)],
	[Rect2(42,470,348,369),Rect2(465,430,322,409),Rect2(864,487,343,352)],
	[Rect2(4,891,431,350),Rect2(438,854,371,387),Rect2(829,900,405,341)]]
const COLORS = [Palette.RED,Palette.GOLD,Palette.LIGHT,Palette.DUSK]
var channel: int = Track.PUDDING
var drawn_channel := -1
var cast := Cast.new(self)
var studio_cast := StudioCast.new(self, cast)
var lighting := Lighting.new()
var toys := Toys.new(self)
var finale := false   # 특별 엔딩의 사진 뒤에서 파티를 이어 간다
var play: Round
var t := 0
var live := false
var reduced := false
var stats: Dictionary
var mistake_ms := -10000
var star_ms := -10000   # 방송 중에 별을 새로 딴 시각
var star_count := 0

# 접시 원화에서 체리의 짙은 테두리 바깥선만 따라간 것. 꼭지 다음에 열매를 한 바퀴 돈다.
var cherry_outline := PackedVector2Array([
	Vector2(82,94.5), Vector2(85,77.5), Vector2(92,60), Vector2(103,45.5), Vector2(116.5,34.5), Vector2(131.5,27),
	Vector2(141.5,25.2), Vector2(148,28), Vector2(150.8,35), Vector2(148,42), Vector2(143,44.8), Vector2(133,47.5),
	Vector2(123.5,53), Vector2(114,62), Vector2(105,73), Vector2(98.5,84.5), Vector2(95,94), Vector2(100.9,99.5),
	Vector2(106.9,103.9), Vector2(112,109.1), Vector2(116.1,115.1), Vector2(119.1,121.6), Vector2(120.9,128.5), Vector2(121.4,135.6),
	Vector2(120.7,142.7), Vector2(118.7,149.5), Vector2(115.5,156), Vector2(111.2,161.9), Vector2(105.9,167), Vector2(99.8,171.2),
	Vector2(93.1,174.4), Vector2(85.8,176.6), Vector2(78.3,177.5), Vector2(70.7,177.3), Vector2(63.2,175.9), Vector2(56.1,173.4),
	Vector2(49.6,169.8), Vector2(43.7,165.3), Vector2(38.8,159.9), Vector2(34.9,153.8), Vector2(32.1,147.2), Vector2(30.5,140.2),
	Vector2(30.2,133.1), Vector2(31.2,126.1), Vector2(33.4,119.3), Vector2(36.8,112.9), Vector2(41.3,107.2), Vector2(46.7,102.2),
	Vector2(52.9,98.1), Vector2(59.8,95.1), Vector2(67.1,93.2), Vector2(74.7,92.4)])
var cherry_uv := PackedVector2Array()
var cherry_index := 0
var cherry_count := 0
var cherry_last := -10000
var cherry_time := -1
var cherry_rewind := -1

func _init() -> void:
	for point in cherry_outline:
		cherry_uv.append((point+Vector2(510,730))/PROPS.get_size())
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func setup(index: int, round_data: Round, on_air: bool) -> void:
	channel = index
	play = round_data
	cherry_rewind = -1
	live = on_air
	t = play.start
	drawn_channel = active_channel()
	material = lighting.material
	finale = false
	lighting.reset()
	if play.is_studio:
		studio_cast.prepare(index)
	else:
		if play.is_remix and live:
			for ch in Catalog.REGULAR:
				cast.prepare(ch)
		cast.use(drawn_channel)
	refresh(t, play.live_result(t))

func active_channel() -> int:
	if play and play.is_studio:
		return Track.BLEEP
	if play and play.is_remix:
		return play.channel_of(t, Track.PUDDING)
	return channel

func refresh(ms: int, result: Dictionary) -> void:
	t = ms
	stats = result
	queue_redraw()

func _draw() -> void:
	if not play:
		return
	lighting.update(self)
	if play.is_studio:
		studio_cast.draw(play, t, live, reduced)
	else:
		var ch := active_channel()
		if ch != drawn_channel:
			drawn_channel = ch
			cast.use(ch)
		if ch == Track.PUDDING:
			kitchen()
		else:
			cast.draw(ch,play,t,live,reduced)
	if live and t < play.ending_ms:
		if light_level()>0:
			recording(stats.combo>=25)
		audience()
	elif finale:
		if not reduced:
			toys.party(t-play.ending_ms)
			if pudding_end():
				toys.party(t-play.ending_ms-Kitchen.TADA*play.beat_ms)
	elif not play.is_studio and normal_ending():
		outro()

func normal_ending() -> bool:
	return live and t>=play.ending_ms and (play.watch or stats.rating<Records.ENDING)

# 푸딩 편의 결말. 음악의 마지막 음에 맞춰 조명과 요리사도 함께 바뀐다.
func pudding_end() -> bool:
	return live and not play.is_studio and t>=play.ending_ms and active_channel()==Track.PUDDING

func end_beats() -> float:
	return Kitchen.end_beats(play,t,reduced)

# 시청률과 하단 판정판 사이에서 방송별 소품을 움직인다.
func outro() -> void:
	var seconds: float = 1.5 if reduced else (t-play.ending_ms)/1000.0
	var grow := smoothstep(0,0.57,seconds)
	var spin := smoothstep(0.28,0.86,seconds)
	var height := size.y*0.68-148
	var center := Vector2(210,size.y*0.32+40+height/2)
	var scale_by := minf(1,height/370)
	match active_channel():
		Track.PUDDING:
			# 냄비가 터지자 푸딩이 떨어져 탑이 되고, 마지막 음에 체리가 꼭대기에 앉는다.
			var table := size.y*0.32+43*minf(1,size.y*0.32/145)
			var usable := size.y-table-98
			var beats := end_beats()
			var seat := Kitchen.tower(self,beats,reduced,Vector2(210,table+usable*0.64),minf(1,usable/390))
			if beats>=Kitchen.KNOCKS[2]:
				draw_set_transform_matrix(seat.translated_local(-Vector2(76,136)))
				draw_polygon(cherry_outline,Kitchen.white,cherry_uv,PROPS)
				draw_set_transform(Vector2.ZERO)
				if not reduced and beats>=Kitchen.TADA and beats<Kitchen.TADA+0.3:
					Cast.glint(self,seat.origin,46*(1-(beats-Kitchen.TADA)/0.3))
		Track.OFFICE:
			for j in 10:
				var drop := smoothstep(0,0.83,seconds-j*0.057)
				var end_y := center.y+height*(0.24-j%3*0.18)
				prop(Vector2(40+j*39,lerpf(-90,end_y,drop)),145,19*sin(5*seconds+j))
		Track.MOCHI:
			# 토끼들이 절구에서 차례로 튀어나와 주인공 앞에 한 줄로 선다.
			var from := center+Vector2(106,60)*scale_by
			# 멀리 가는 토끼일수록 낮게 뛰어 주인공의 얼굴을 가리지 않는다.
			for j in 4:
				var since := seconds-0.24*j
				var u := clampf(since/0.5,0,1)
				if u <= 0:
					continue
				var to := Vector2(66+j*96,center.y+height*0.5-66) # 짧은 화면에서도 발이 점수판 위에 선다
				var hop := 0.0 if reduced else 9*absf(sin(since*TAU))*float(u == 1)
				var high: float = [10,35,80,120][j]*scale_by
				prop(from.lerp(to,u)-Vector2(0,high*sin(PI*u)+hop),112*lerpf(0.4,1,u),-360*(1-u))
		Track.PENGUIN:
			# 양옆에서 미끄러져 들어와 주인공 앞에 한 줄로 선다. 얼굴은 가리지 않는다.
			for j in 5:
				var slide := smoothstep(0,0.7,seconds-0.12*absf(j-2))
				var x := lerpf(-90.0 if j<2 else (510.0 if j>2 else 210.0),50+j*80,slide)
				var rise := (1-slide)*150 if j==2 else 0.0
				var hop := 0.0 if reduced else 10*absf(sin((seconds+j*0.12)*TAU))*float(slide==1)
				prop(Vector2(x,center.y+height*0.5-54+rise-hop),96,88+(0.0 if reduced else 6*sin(seconds*9+j)))
		Track.GIMBAP:
			prop(center,350*grow*scale_by,360*spin)

func prop(at: Vector2, width: float, angle: float) -> void:
	if width <= 0:
		return
	match active_channel():
		Track.OFFICE: cast.sprite("props",3,at,width*0.92,angle)
		Track.MOCHI: cast.sprite("rice",5,at,width*0.8,angle)
		Track.PENGUIN: cast.pose("penguin",3,at+Vector2(0,46).rotated(deg_to_rad(angle-88)),width*0.95,angle-88)
		Track.GIMBAP: cast.sprite("gimbap",3,at,width,angle)
	draw_set_transform(Vector2.ZERO)

func fling() -> void:
	toys.fling()

func pose(side := -1) -> Dictionary:
	return Kitchen.pose(play,t,reduced,side)

func chef_frame() -> int:
	return Kitchen.chef_frame(play,t,live)

func twins_on() -> bool:
	var group: int = play.group_of(t)
	return live and not play.is_remix and group >= 4 and group < 10

# 시범·교대와 다음 예고 사이, 쉬는 자세에서만 당황하거나 안도한다.
func reaction(cue: int) -> int:
	if reduced or not live or play.watch or play.practice >= 0 or cue != Cast.Cue.REST:
		return 0
	if t < mistake_ms or mistake_ms < 0 or play.group_of(t) != play.group_of(mistake_ms):
		return 0
	if stats.last > mistake_ms:
		return 1 if stats.combo == 1 and t-stats.last < 300 else 0
	return -1 if t-mistake_ms < 300 else 0

func kitchen() -> void:
	var floor_y := size.y * 0.32
	var wall := minf(1, floor_y / 145)
	var offset := floor_y - 237 * wall
	if offset > 0:
		draw_texture_rect_region(ROOM,Rect2(0,0,420,offset+1),Rect2(0,0,941,100),Cast.WALL)
	var table := floor_y + 43 * wall
	draw_texture_rect_region(ROOM,Rect2(0,offset,420,237*wall),Rect2(0,0,941,529.5),Cast.WALL)
	draw_texture_rect_region(ROOM,Rect2(0,floor_y,420,45*wall),Rect2(0,529.5,941,100.5),Cast.LEDGE)
	draw_texture_rect_region(ROOM,Rect2(0,table-1,420,size.y-table+1),Rect2(0,628,941,1044),Cast.FLOOR)
	var k := clampf((floor_y - 24) / 430,0.19,0.36)
	var anchor := Vector2(108 + k * 100,floor_y)
	var chef := chef_frame()
	var mood := reaction(Cast.Cue.REST) if chef == Chef.WAIT else 0
	var over := pudding_end()
	if over and (finale or end_beats()>=Kitchen.TADA):
		# 짠! 하고 손을 내민다. 특별 엔딩에서는 냄비가 터지지 않는다.
		var hop := 0.0 if reduced else 9*absf(Kitchen.jelly(end_beats(),0 if finale else 3))
		Kitchen.draw_chef(self,Vector2(94,floor_y-hop),420*k,Chef.PASS)
		if finale:
			anchor.x = 191
			draw_texture_rect_region(CHEF,Rect2(anchor+Vector2(-84,-165)*k,Vector2(198,168)*k),Rect2(284,290,198,168))
		else:
			draw_texture_rect_region(CHEF,Rect2(anchor+Vector2(-100,-173)*k,Vector2(210,181)*k),Rect2(1300,800,210,181))
	elif mood < 0 or over:
		# 실수하면 땀을 흘리며 뚜껑을 잡고, 결말에서만 뚜껑이 날아간다.
		var frame := 2 if mood < 0 else 4
		var c = COOK[frame]
		draw_texture_rect_region(CHEF,Rect2(anchor+Vector2(c[0]-c[4],c[1]-c[5])*k,Vector2(c[2],c[3])*k),Rect2(c[0],c[1],c[2],c[3]))
	else:
		# 방송 중에 손을 내미는 PASS는 차례 신호로만 쓴다.
		var relief := 6*sin(PI*(t-stats.last)/300.0) if mood > 0 else 0.0
		Kitchen.draw_chef(self,Vector2(94,floor_y-relief),420*k,chef)
		anchor.x = 191
		draw_texture_rect_region(CHEF,Rect2(anchor+Vector2(-84,-165)*k,Vector2(198,168)*k),Rect2(284,290,198,168))
	for j in (0 if reduced else 5):
		var u := ((t + 247*j) % 1400) / 1400.0
		draw_circle(anchor+Vector2(48+13*sin(u*6+j),-113-u*163)*k,(7+u*12)*k,Color(1,1,0.95,sin(u*PI)*0.7))
	fling()
	var twins := twins_on()
	var usable := size.y - table - (98 if live else 0)
	var center := table + usable * 0.64
	var factor := minf(1.0, usable / 390)
	if twins:
		for side in 2:
			Kitchen.dessert(self,play,t,reduced,twins,normal_ending(),Vector2(107+side*206,center-25),minf(factor,0.50),pose(side))
		draw_cherry(center-25)
	else:
		Kitchen.dessert(self,play,t,reduced,twins,normal_ending(),Vector2(210,center),factor,pose())

# 단일 시계로 다시 계산해 일시정지와 연습에서도 체리가 튀던 자리에 그대로 온다.
func cherry_at(y: float) -> Vector2:
	# 판정 창을 완전히 지난 노트만 누적한다. 아직 바뀔 수 있는 박은 매번 다시 읽는다.
	if t < cherry_time or cherry_rewind != play.rewinds:
		cherry_rewind = play.rewinds
		cherry_index = play.note_times.bsearch(play.bar_times[4])
		cherry_count = 0
		cherry_last = -10000
	cherry_time = t
	while cherry_index < play.notes.size() and play.note_times[cherry_index] < t-play.WINDOW:
		var hit: int = play.notes[cherry_index].hit
		if hit >= 0:
			cherry_count += 1
			cherry_last = hit
		cherry_index += 1
	var side := cherry_count % 2
	var last := cherry_last
	for i in range(cherry_index,play.notes.size()):
		var n := play.notes[i]
		if n.at > t+play.WINDOW:
			break
		if n.hit >= 0 and n.hit <= t:
			side = 1-side
			last = n.hit
	var u := 1.0 if reduced else clampf((t-last)/minf(210,play.step_ms*0.8),0,1)
	var x := lerpf(159,261,u if side else 1-u)
	return Vector2(x,y-9-66*sin(PI*u))

# 접시 원화의 빨간 열매와 꼭지 외곽을 따라 찍는다.
func draw_cherry(y: float) -> void:
	draw_set_transform(cherry_at(y)-Vector2(76,136)*0.39,0,Vector2.ONE*0.39)
	draw_polygon(cherry_outline,Kitchen.white,cherry_uv,PROPS)
	draw_set_transform(Vector2.ZERO)

# 15 콤보 방송 조명 → 25 콤보 황금시간대.
# 무대 벽을 그린 직후에만 호출한다. 예고하는 출연자와 집게는 조명보다 앞에 선다.
func light_level() -> int:
	if not live or play.watch or t >= play.ending_ms or stats.combo < 15:
		return 0
	return 2 if stats.combo >= 25 else 1

func beat_pulse() -> float:
	return 1.0-smoothstep(0.0,0.68,fposmod(t-play.intro_ms,play.beat_ms)/play.beat_ms)

# 조명이 켜질 때 두 박 동안만 방송 표시등을 비춘다. 집게가 있는 무대는 차례표 아래에 둔다.
func recording(gold: bool) -> void:
	var age: int = t-stats.get("fever",-10000)
	if age<0 or age>=play.beat_ms*2:
		return
	var pos := Vector2(116,86) if active_channel()==Track.GIMBAP else Vector2(40,32)
	var pulse := 0.0 if reduced else beat_pulse()
	var ink := Color("2b2f4a")
	var text := pos+Vector2(11,6)
	draw_circle(pos,7,ink,true,-1,true)
	draw_circle(pos,4.5+1.5*pulse,COLORS[0].lightened(0.5*pulse),true,-1,true)
	draw_string_outline(FONT,text,"REC",HORIZONTAL_ALIGNMENT_LEFT,-1,16,5,ink)
	draw_string(FONT,text,"REC",HORIZONTAL_ALIGNMENT_LEFT,-1,16,COLORS[1] if gold else COLORS[2])

func audience() -> void:
	# 관객은 별을 딴 순간에만 별의 수만큼 와서 만세를 부르고 돌아간다.
	var since := t-star_ms
	if star_ms>=0 and since>=0 and since<CHEER_MS:
		var side := active_channel() >= Track.MOCHI
		var seats := 344 if side else 246
		var baseline := size.y - 78.0 if side else size.y*0.32
		var show_up := minf(smoothstep(0,120,since),1-smoothstep(CHEER_MS-250,CHEER_MS,since))
		for j in star_count:
			var age := since-j*60
			var rect: Rect2 = CROWD[2 if age>=0 and age<1050 else 0][j]
			var dim := rect.size*(0.079 if side else 0.102)
			var jump := 0.0 if reduced or age<0 or age>=1050 else absf(sin(age*PI/350))*15
			var pos := Vector2(seats+(j-(star_count-1)*0.5)*36,baseline-jump)
			draw_texture_rect_region(FANS,Rect2(pos-Vector2(dim.x/2,dim.y),dim),rect,Color(1,1,1,show_up))
	if not reduced and t - stats.burst < 1200:
		for i in 28:
			var u: float = (t-stats.burst-i%7*35)/940.0
			if u>0 and u<1:
				var x := 210+(1 if i%2 else -1)*(216-(40+i%9*4)*sin(PI*u))
				var y := size.y*(0.37+i%5*0.05-(0.74+i%6*0.1)*u+1.14*u*u)
				draw_set_transform(Vector2(x,y),i+u*9)
				draw_rect(Rect2(-3,-7,6,14),COLORS[i%4])
		draw_set_transform(Vector2.ZERO)
