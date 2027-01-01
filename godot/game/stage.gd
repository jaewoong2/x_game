extends Control

const Palette = preload("res://game/palette.gd")
const Catalog = preload("res://game/show_catalog.gd")
const Track = Catalog.Track
const FONT = Palette.FONT
const ROOM = preload("res://art/set.png")
const CHEF = preload("res://art/chef.png")
const CherryStage = preload("res://game/cherry_stage.gd")
const Kitchen = preload("res://game/kitchen.gd")
const Chef = Kitchen.Chef
const BeatGuide = preload("res://game/beat_guide.gd")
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
# 시범 세 타와 다음 실전 동작의 예고만 그린다. 실제 판정표에는 넣지 않는다.
var count_to := 0
var preview_notes: Array[Dictionary] = []
var t := 0
var live := false
var reduced := false
var keep_guide := false
var challenge := false
var stats: Dictionary
# 헛손질은 앞쪽 배우와 도구에만 쓴다. 판정표와 성공 연출은 그대로 둔다.
var swing_ms := -10000
var swing_channel := -1
var swing_rewind := -1
var swing_side := 0
var swing_move := ""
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
	set_process(false)
	for point in cherry_outline:
		cherry_uv.append((point+Vector2(510,730))/PROPS.get_size())
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func prefetch(track: int, tentative := false) -> void:
	if track == cast.content.next_preview:
		return
	cast.content.prefetch(track,tentative)
	set_process(not cast.content.pending.is_empty())

func _process(_delta: float) -> void:
	cast.content.poll()
	if cast.content.pending.is_empty():
		set_process(false)

func _exit_tree() -> void:
	cast.content.poll(true)

func release_art() -> void:
	play = null
	cast.prepare(Track.PUDDING,true,false)
	studio_cast.prepare()

func setup(index: int, round_data: Round, on_air: bool, rotating := false) -> void:
	# 스레드 결과를 기다리는 동안 이전 화면의 그리기 요청이 처리될 수 있다.
	# 다음 그림이 모두 준비된 뒤에만 채널과 박자표를 바꾼다.
	var track := Track.REMIX if round_data.is_remix and not round_data.is_studio else index
	cast.prepare(track,on_air,rotating)
	studio_cast.prepare()
	channel = index
	play = round_data
	cherry_rewind = -1
	live = on_air
	t = play.start
	prepare_count(0)
	drawn_channel = active_channel()
	material = lighting.material
	finale = false
	lighting.reset()
	if not play.is_studio:
		cast.use(drawn_channel)
	refresh(t, play.live_result(t))

func prepare_count(target: int) -> void:
	stop_swing()
	count_to = target
	preview_notes.clear()
	if target==0 or not play.continuous:
		return
	# 푸딩처럼 첫 박을 쉬는 곡도 ‘시작!’에 바로 칠 수 있게 한다.
	var first := play.note_times.bsearch(target)
	if first==play.notes.size():
		return
	count_to = play.note_times[first]
	for left in [3,2,1]:
		var at := count_to-roundi(left*play.beat_ms)
		preview_notes.append({"at":at,"hit":at,"kind":"tap","side":left%2,"demo":true})
	preview_notes.append(play.notes[first])

func demo_notes() -> Array:
	if t<count_to and not preview_notes.is_empty():
		# 첫 타를 일찍 맞히면 그 순간부터 실제 반동과 꾹 동작을 쓴다.
		var hit: int = preview_notes.back().hit
		if hit<0 or t<hit:
			return preview_notes
	return Round.EMPTY_PHRASE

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

func stop_swing() -> void:
	swing_ms = -10000

func swing(ms: int, move := "tap") -> void:
	if not live or play.watch or play.fell_at >= 0 or play.active >= 0 or ms >= mini(play.end, play.ending_ms):
		return
	swing_ms = ms
	swing_channel = play.channel_of(ms, channel)
	swing_rewind = play.rewinds
	swing_move = move
	if swing_channel == Track.PUDDING and not play.cherry:
		swing_side = play.upcoming(ms).get("side", 0)

func swing_age() -> int:
	var age := t - swing_ms
	if age < 0 or age >= (100 if reduced else 170) or play.rewinds != swing_rewind or t >= mini(play.end, play.ending_ms):
		return -1
	if play.channel_of(t, channel) != swing_channel or play.active >= 0 or play.fell_at >= 0:
		return -1
	return age

func swing_depth() -> float:
	var age := swing_age()
	if age < 0:
		return 0.0
	if reduced:
		return 0.65
	return (0.6 + 0.4 * smoothstep(0, 42, age)) * (1.0 - smoothstep(55, 170, age))

func guide_cover() -> float:
	return 0.0 if not live or reduced or keep_guide else BeatGuide.cover(play,t)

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
		if light_level()>0 and not challenge:
			recording(stats.combo>=25)
		audience()
	elif finale:
		if not reduced:
			toys.party(t-play.ending_ms)
			if closing():
				toys.party(t-play.ending_ms-Kitchen.TADA*play.beat_ms)
	elif not play.is_studio and normal_ending():
		outro()

func landing_pose(seat: Transform2D, beats: float) -> Transform2D:
	var outcome := play.cherry_landing()
	if outcome==3:
		return seat
	var u := clampf(beats-Kitchen.KNOCKS[2],0,1)
	var table := size.y*0.32
	var goal := Vector2(80,table-clampf((table-24)/430,0.19,0.36)*420-12)
	if outcome==1:
		# 체리가 탁자에 한 번 튀고 옆 방송으로 굴러간다.
		var roll := clampf((beats-Kitchen.TADA)/1.9,0,1)
		goal = Vector2(308+roll*roll*175,size.y*0.72-64*sin(roll*PI)*(1-roll))
		seat = seat.rotated_local(roll*TAU)
	seat.origin = seat.origin.lerp(goal,u)-Vector2(0,88*u*(1-u))
	return seat

func normal_ending() -> bool:
	return live and t>=play.ending_ms and (challenge or play.watch or stats.rating<Records.ENDING)

# 푸딩 편의 결말. 음악의 마지막 음에 맞춰 조명과 요리사도 함께 바뀐다.
func pudding_end() -> bool:
	return closing() and not play.is_studio and active_channel()==Track.PUDDING

# 마지막 응답 뒤, 음악이 끝날 때까지. 모든 방송의 음악이 같은 네 음(Kitchen.KNOCKS)으로 끝난다.
func closing() -> bool:
	return live and t>=play.ending_ms

func end_beats() -> float:
	return Kitchen.end_beats(play,t,reduced)

# 시청률과 하단 판정판 사이에서 방송별 소품을 움직인다.
func outro() -> void:
	var beats := end_beats()
	var tada := beats-Kitchen.TADA
	var height := size.y*0.68-148
	var center := Vector2(210,size.y*0.32+40+height/2)
	var scale_by := minf(1,height/370)
	match active_channel():
		Track.PUDDING:
			# 냄비가 터지자 푸딩이 떨어져 탑이 되고, 마지막 음에 체리가 꼭대기에 앉는다.
			var table := size.y*0.32+43*minf(1,size.y*0.32/145)
			var usable := size.y-table-98
			var seat := Kitchen.tower(self,beats,reduced,Vector2(210,table+usable*0.64),minf(1,usable/390))
			if beats>=Kitchen.KNOCKS[2]:
				if play.short_take:
					seat = landing_pose(seat,beats)
				draw_set_transform_matrix(seat.translated_local(-Vector2(76,136)))
				draw_polygon(cherry_outline,Kitchen.white,cherry_uv,PROPS)
				draw_set_transform(Vector2.ZERO)
				if not reduced and beats>=Kitchen.TADA and beats<Kitchen.TADA+0.3:
					Cast.glint(self,seat.origin,46*(1-(beats-Kitchen.TADA)/0.3))
		Track.OFFICE:
			# 홈런볼이 사방에서 튀어 오르고 마지막 음에 만루 축포처럼 하늘로 퍼진다.
			if reduced or tada>1.6:
				return
			for j in 9:
				var second := j>=5
				var land: float = Kitchen.KNOCKS[2 if second else 1]
				var u := clampf((beats-land+0.5)/0.5-0.05*(j%3),0,1)
				if u<=0:
					continue
				var spot := Vector2(46+j*42,center.y+height*(0.24-0.1*(j%2))) if not second else Vector2(78+(j-5)*66,center.y+height*(0.06-0.1*(j%2)))
				var tilt := 22.0*sin(j*2.1)
				var at := Vector2(spot.x,lerpf(-80,spot.y,u*u))
				var bounce_up := absf(sin((beats-land)*PI*2.0))*18.0*exp(-maxf(0.0,beats-land)*1.8) if beats>land and tada<0 else 0.0
				at.y -= bounce_up
				if tada>=0:
					var way := (spot-Vector2(210,center.y+height*0.32)).normalized()
					at += Vector2(way.x*520+(j%3-1)*55,way.y*420-340)*tada+Vector2(0,440*tada*tada)
					tilt += (320+60*(j%4))*tada*signf(way.x+0.01)
				prop(at,82,tilt)
		Track.MOCHI:
			# 토끼들이 절구에서 차례로 튀어나와 주인공 앞에 한 줄로 선다.
			var from := center+Vector2(106,60)*scale_by
			# 멀리 가는 토끼일수록 낮게 뛰어 주인공의 얼굴을 가리지 않는다.
			for j in 4:
				# 떡메로 칠 때마다 한 마리씩 나오고, 마지막 음부터는 다 같이 뛴다.
				var u := clampf((beats-Kitchen.KNOCKS[j])/0.85,0,1)
				if u <= 0:
					continue
				var to := Vector2(66+j*96,center.y+height*0.5-66) # 짧은 화면에서도 발이 점수판 위에 선다
				var hop := 0.0 if reduced or tada<0 or u<1 else 34*absf(sin(PI*tada))*exp(-tada*0.35)
				var high: float = [10,35,80,120][j]*scale_by
				prop(from.lerp(to,u)-Vector2(0,high*sin(PI*u)+hop),112*lerpf(0.4,1,u),-360*(1-u))
		Track.PENGUIN:
			# 양옆에서 미끄러져 들어와 주인공 앞에 한 줄로 선다. 얼굴은 가리지 않는다.
			# 바깥 둘, 안쪽 둘이 음에 맞춰 도착하고 마지막 음에 가운데가 솟으며 다 함께 뛴다.
			for j in [0,4,1,3,2]:
				var land: float = [0.5,1.0,2.0,1.0,0.5][j]
				var u := clampf((beats-land+0.5)/0.5,0,1)
				if u<=0:
					continue
				var x := lerpf(-70.0 if j<2 else (490.0 if j>2 else 210.0),50+j*80,1-(1-u)*(1-u))
				var ground: float = center.y+height*0.5-8+(1-u)*(170 if j==2 else 0)
				var cell := 4
				var hop := 0.0
				var lean := 0.0 if j==2 else signf(j-2)*-12*(1-u)
				if not reduced:
					if tada<0:
						# 쉬는 박에 다 같이 날개를 벌리고 웅크린다.
						cell = 1 if beats>1.15 else (3 if u<1 else 0)
					else:
						hop = absf(sin(PI*tada))
						cell = 2 if tada<0.12 else 3
				var press := 0.0 if reduced else 0.12*smoothstep(1.3,1.9,beats)*float(tada<0)+0.13*exp(-tada*9)*float(tada>=0)
				cast.pose("penguin",cell,Vector2(x,ground-(46+10*(j%2))*hop),82,lean,Vector2(1+press,1-press))
			draw_set_transform(Vector2.ZERO)
		Track.GIMBAP:
			# 세 번째 칼질에 튀어 오른 조각이 화면 밖에서 커져서 마지막 음에 쿵 떨어진다.
			var ground := center.y+height*0.5-14
			var wide := 330*scale_by
			if tada<0:
				var up := (beats-Kitchen.KNOCKS[2])/0.4
				if up>=0 and up<1:
					prop(Vector2(lerpf(170,210,up),lerpf(center.y,-120,up*(2-up))),lerpf(120,190,up)*scale_by,-300*up)
				var near := smoothstep(1.25,2.0,beats)
				if near>0:
					draw_set_transform(Vector2(210,ground-8),0,Vector2(1,0.13))
					draw_circle(Vector2.ZERO,wide*0.52*near,Color(Cast.LINE,0.4*near),true,-1,true)
					draw_set_transform(Vector2.ZERO)
			var fall := clampf((beats-1.72)/0.28,0,1)
			if fall>0:
				var press := (-0.05 if tada<0 else 0.0) if not reduced else 0.0
				if tada>=0 and not reduced:
					press = 0.15*cos(tada*TAU/0.62)*exp(-tada*3.2)
				var roll := 0.0 if reduced else 1.5*Kitchen.sway(beats)
				var box: Array = cast.poses["gimbap"].boxes[3]
				var dim := Vector2(wide,wide*box[3]/box[2])
				draw_set_transform(Vector2(210+roll*2,lerpf(-20,ground,fall*fall)),deg_to_rad(roll),Vector2(1+press,1-press))
				draw_texture_rect_region(cast.poses["gimbap"].tex,Rect2(-dim.x/2,-dim.y,dim.x,dim.y),Rect2(box[0],box[1],box[2],box[3]))
				draw_set_transform(Vector2.ZERO)

func prop(at: Vector2, width: float, angle: float) -> void:
	if width <= 0:
		return
	match active_channel():
		Track.OFFICE: cast.sprite("baseball_props",3,at,width*0.64,angle)
		Track.MOCHI: cast.sprite("rice",5,at,width*0.8,angle)
		Track.PENGUIN: cast.pose("penguin",3,at+Vector2(0,46).rotated(deg_to_rad(angle-88)),width*0.95,angle-88)
		Track.GIMBAP: cast.sprite("gimbap",3,at,width,angle)
	draw_set_transform(Vector2.ZERO)

func fling() -> void:
	toys.fling()

func pose(side := -1) -> Dictionary:
	var p := Kitchen.pose(play,t,reduced,side,demo_notes())
	if side < 0 or side == swing_side:
		p.swing = swing_depth()
	return p

func chef_frame() -> int:
	return Kitchen.chef_frame(play,t,live,demo_notes())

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
	var mood := reaction(Cast.Cue.REST) if chef == Chef.WAIT and not play.continuous else 0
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
		var pulse := 0.0
		if play.continuous and not reduced and not over:
			pulse = 11*beat_pulse()
			var amount := guide_cover()
			if play.group_of(t)==14 and amount>0:
				for j in 3:
					var rect: Rect2 = CROWD[2][j]
					var dim := rect.size*k*1.13
					var feet := Vector2(96+(j-1)*58,floor_y)
					draw_texture_rect_region(FANS,Rect2(feet-Vector2(dim.x*0.5,dim.y),dim),rect,Color(1,1,1,amount))
			else:
				Kitchen.steam(self,floor_y,k,amount)
		draw_texture_rect_region(CHEF,Rect2(anchor+Vector2(-84,-165+pulse)*k,Vector2(198,168-pulse)*k),Rect2(284,290,198,168))
	for j in (0 if reduced else 5):
		var u := ((t + 247*j) % 1400) / 1400.0
		draw_circle(anchor+Vector2(48+13*sin(u*6+j),-113-u*163)*k,(7+u*12)*k,Color(1,1,0.95,sin(u*PI)*0.7))
	if play.cherry and not over:
		CherryStage.draw(self,table)
		return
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
	if play.continuous:
		# 놓쳐도 다음 숟가락과 같은 쪽으로 이동한다.
		var next: int = play.note_times.bsearch(t,false)
		if next == 0:
			return Vector2(159,y-9)
		var prev: Dictionary = play.notes[next-1]
		var hop := 1.0 if reduced else clampf((t-prev.at)/210.0,0,1)
		return Vector2(lerpf(159,261,hop if prev.side==0 else 1-hop),y-9-66*sin(PI*hop))
	# 판정 창을 완전히 지난 노트만 누적한다. 아직 바뀔 수 있는 박은 매번 다시 읽는다.
	if t < cherry_time or cherry_rewind != play.rewinds:
		cherry_rewind = play.rewinds
		cherry_index = play.note_times.bsearch(play.bar_times[4])
		cherry_count = 0
		cherry_last = -10000
	cherry_time = t
	while cherry_index < play.notes.size() and play.note_times[cherry_index] < t-play.window_ms:
		var hit: int = play.notes[cherry_index].hit
		if hit >= 0:
			cherry_count += 1
			cherry_last = hit
		cherry_index += 1
	var side := cherry_count % 2
	var last := cherry_last
	for i in range(cherry_index,play.notes.size()):
		var n := play.notes[i]
		if n.at > t+play.window_ms:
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

# 피버 첫 두 박의 표시등은 콤보 오른쪽에 둔다. 교대나 제작실 채널명이 있으면 하트 아래로 비킨다.
func recording(gold: bool) -> void:
	var age: int = t-stats.get("fever",-10000)
	if age<0 or age>=play.beat_ms*2:
		return
	var right_busy := (not play.continuous and active_channel()!=Track.GIMBAP) or (play.is_studio and play.is_remix)
	var pos := Vector2(38,62) if right_busy else Vector2(288,30)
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
