extends RefCounted

const Palette = preload("res://game/palette.gd")

# 타이틀과 본방이 공유하는 주방 원화와 동작. 무대와 출연진은 소유하지 않는다.
const Cast = preload("res://game/cast.gd")
const CHEF_CUES = preload("res://art/chef_cues.png")
# 각 자세의 원화 영역과 허리 중심. 고개를 숙여도 조리대에서 발이 밀리지 않는다.
const CHEF_FRAMES = [
	[Rect2(88,12,470,614),Vector2(364,624)],
	[Rect2(682,12,460,614),Vector2(956,624)],
	[Rect2(133,675,460,572),Vector2(278,1244)],
	[Rect2(647,640,568,607),Vector2(926,1244)]]
enum Chef { WAIT, READY, NOD, PASS }
const PROPS = preload("res://art/props.png")
const PUDDING = [Rect2(197,28,370,274), Rect2(925,115,444,182),
	Rect2(212,333,350,352), Rect2(938,398,383,281)]
const COLORS = [Palette.RED,Palette.GOLD,Palette.LIGHT,Palette.DUSK]

# 반 박 앞의 예고 동작과 실제로 맞힌 직후의 반동을 분리한다.
static func pose(play, t: int, reduced: bool, side := -1) -> Dictionary:
	var age := 5000
	var due := 999
	var missed := 0.0
	var exact := false
	for i in range(play.window_start(t), play.notes.size()):
		var n: Dictionary = play.notes[i]
		if n.at > t + play.step_ms:
			break
		if n.get("ch",0) != 0:
			continue
		if side >= 0 and n.side != side:
			continue
		if play.continuous and n.at - t >= -120:
			due = n.at - t
		if n.hit >= 0 and n.hit <= t:
			age = t - n.hit
			exact = not reduced and n.get("exact",false)
		elif n.kind != "up" and n.at - t >= -120:
			due = n.at - t
		elif n.hit < 0:
			missed = maxf(missed,Cast.miss_at(t-n.at))
	return {"age":age,"due":due,"miss":missed,"exact":exact}

# 실제 성공 시각은 푸딩 반동에만 쓴다. 놓치거나 일찍 쳐도 다음 예고는 같은 때에 온다.
static func chef_frame(play, t: int, live: bool) -> int:
	if play.continuous:
		for i in range(play.window_start(t),play.notes.size()):
			var left: int = play.note_times[i] - t
			if left > roundi(play.beat_ms):
				break
			if left > 0:
				return Chef.READY
			if left > -play.beat_ms*0.16:
				return Chef.NOD
		return Chef.WAIT
	var step: float = play.step_ms
	match Cast.cue_at(play,t):
		Cast.Cue.READY: return Chef.READY
		Cast.Cue.BEAT: return Chef.NOD
	if live and not play.watch:
		var group: int = play.group_of(t)
		if group >= 0:
			var turn: float = play.turn_at(group)
			if t >= turn-step*1.6 and t < turn+step:
				return Chef.PASS
	return Chef.WAIT

# 앞 두 마디의 실수도 검사한다. 되감기와 일시정지 후에도 같은 시각이면 같은 양이다.
static func cover(play, t: int) -> float:
	if not play.continuous or play.practice >= 0:
		return 0.0
	var g: int = play.group_of(t)
	if g not in [1,3,9,14]:
		return 0.0
	var beat: float = play.beat_ms
	var local: float = (t-play.bar_times[g])/beat
	var length: float = play.bar_spans[g]/beat
	var rise := smoothstep(0,1.3,local)*0.25 + smoothstep(3.2,4,local)*0.75
	if g == 9:
		rise = smoothstep(3.2,4,local)
	elif g == 14:
		rise = smoothstep(0,0.8,local)
	var amount := rise*(1.0-smoothstep(length-0.84,length-0.05,local))
	var since := roundi(play.bar_times[g]-8*beat)
	# 첫 실수부터 줄여야 뒤이은 실수로 김이 다시 생기지 않는다.
	var mistake := t+1
	var first: int = play.penalties.bsearch(since)
	if first < play.penalties.size():
		mistake = play.penalties[first]
	for i in range(play.note_times.bsearch(since),play.notes.size()):
		var n: Dictionary = play.notes[i]
		if n.at+play.WINDOW >= t:
			break
		if n.hit<0:
			mistake = mini(mistake,n.at+play.WINDOW)
			break
	if mistake > t:
		return amount
	return amount*(1.0-smoothstep(0,beat*0.5,t-mistake))

# 냄비에서 요리사 쪽으로 부푸는 김. 조리대와 박자 점 사이에만 그린다.
static func steam(canvas: Control, floor_y: float, k: float, amount: float) -> void:
	if amount<=0:
		return
	var base := Vector2(175,floor_y-142*k)
	var high := minf(floor_y-72.0,472*k)*pow(amount,0.78)
	var width := minf(1.0,amount*1.8)
	var cloud := Vector2(lerpf(175,94,smoothstep(0,0.42,amount)),floor_y-high*0.5)
	var ink := Color(Palette.LIGHT,clampf(amount*5,0,1))
	for j in 5:
		var u := j/5.0
		canvas.draw_circle(base.lerp(cloud,u)-Vector2(0,9*sin(PI*u)),(11+u*24)*width,ink,true,-1,true)
	canvas.draw_set_transform(cloud,0,Vector2(width,high/160.0))
	for shape in [Vector3(-42,19,49),Vector3(36,15,55),Vector3(0,22,57),Vector3(-42,-22,41),Vector3(8,-31,49),Vector3(48,-14,36)]:
		canvas.draw_circle(Vector2(shape.x,shape.y),shape.z,ink,true,-1,true)
	if amount>0.5:
		canvas.draw_arc(Vector2(-14,-23),17,-2.8,1.4,24,Palette.SOFT,3,true)
		canvas.draw_arc(Vector2(24,25),24,2.8,5.9,24,Palette.SOFT,3,true)
	canvas.draw_set_transform(Vector2.ZERO)

static func draw_chef(canvas: Control, at: Vector2, height: float, frame: int) -> void:
	var region: Rect2 = CHEF_FRAMES[frame][0]
	var waist: Vector2 = CHEF_FRAMES[frame][1]
	var k := height/600.0
	canvas.draw_texture_rect_region(CHEF_CUES,Rect2(at+(region.position-waist)*k,region.size*k),region)

# 결말은 음악의 마지막 네 음에 맞춘다. 쿵, 쿵, 쿵 뒤에 한 박 쉬고 짠!
const KNOCKS := [0.0,0.5,1.0,2.0]
const TADA := 2.0
const TOWER := [146.0,90.0]   # 위로 쌓이는 푸딩의 폭. 아래 푸딩의 캐러멜 윗면(폭의 65%)보다 좁아야 얹혀 보인다.
const SINK := 0.2   # 윗면 안쪽에 앉도록 아래 푸딩 키의 이만큼 내려온다.

static func end_beats(play, t: int, reduced: bool) -> float:
	return 4.0 if reduced else (t-play.ending_ms)/play.beat_ms

# 부딪힐 때마다 눌렸다가 되튀는 정도. first는 처음 받는 충격의 번호다.
static func jelly(beats: float, first := 0) -> float:
	var sum := 0.0
	for i in range(first,KNOCKS.size()):
		var since: float = beats-KNOCKS[i]
		if since>0:
			sum += (1.5 if KNOCKS[i]==TADA else 1.0)*sin(since*TAU/0.9)*exp(-since*2.4)
	return sum

# 체리가 앉은 뒤 탑 전체가 기우뚱거린다. 결과로 넘어갈 때까지 조금씩 남는다.
static func sway(beats: float) -> float:
	var since := beats-TADA
	return 0.0 if since<=0 else 4.2*sin(since*TAU*0.8)*exp(-since*0.7)

# 접시의 푸딩 위에 두 개를 더 쌓고, 접시에서 튀어 오른 체리의 자리를 돌려준다.
static func tower(canvas: Control, beats: float, reduced: bool, center: Vector2, factor: float) -> Transform2D:
	var tilt := 0.0 if reduced else deg_to_rad(sway(beats))
	var angle := 0.0
	var below := (177-44*(0.0 if reduced else jelly(beats)))*factor
	var at := center+Vector2(-16,30)*factor-Vector2(0,below)
	if not reduced and beats>=TADA and beats<TADA+0.9:
		var u := (beats-TADA)/0.9
		var top := at-Vector2(0,190)*factor
		for j in 9:
			var way := Vector2.from_angle(-PI+j*PI/8)*Vector2(1.25,1)
			Cast.star(canvas,top+way*(56+96*(1-pow(1-u,2)))*factor,1.25*factor*sin(PI*u)*(1.0 if j%2 else 0.72))
	for j in TOWER.size():
		var land: float = KNOCKS[j+1]
		if beats<land-0.5:
			break
		var wide: float = TOWER[j]*factor
		var press := 0.0 if reduced else 0.15*jelly(beats,j+1)
		var fall := clampf((beats-land+0.5)/0.5,0,1)
		if fall<1:
			press = -0.09
		var dim := Vector2(wide*(1+press),wide*0.73*(1-press))
		angle += tilt
		var foot := at+Vector2(0,below*SINK).rotated(angle)
		foot.y = lerpf(-10,foot.y,fall*fall)
		var hit := (beats-land)/0.4
		if not reduced and hit>0 and hit<1:
			# 닿은 자리에서 캐러멜이 양옆으로 튄다.
			for i in 4:
				var side := -1.0 if i%2 else 1.0
				var drop := foot+Vector2(side*(wide*0.42+(44+i*13)*hit),-(30+i*9)*hit+88*hit*hit)*Vector2(1,factor)
				canvas.draw_circle(drop,(8-i)*factor*(1-hit*hit),Color("a95413"),true,-1,true)
		if fall==1:
			# 캐러멜에 닿은 자리의 그림자
			canvas.draw_set_transform(foot+Vector2(0,-dim.y*0.1).rotated(angle),angle,Vector2(1,0.27))
			canvas.draw_circle(Vector2.ZERO,minf(dim.x,wide)*0.5,Color("5c1a04",0.6),true,-1,true)
		canvas.draw_set_transform(foot,angle)
		canvas.draw_texture_rect_region(PROPS,Rect2(-dim.x/2,-dim.y,dim.x,dim.y),PUDDING[0])
		canvas.draw_set_transform(Vector2.ZERO)
		at = foot+Vector2(0,-dim.y).rotated(angle)
		below = dim.y
	# 두 번째 푸딩이 떨어진 충격으로 체리가 튀어 오른다.
	var u := clampf(beats-KNOCKS[2],0,1)
	var size := lerpf(0.67,0.5,u)*factor
	var press := 0.0 if reduced else 0.16*jelly(beats,3)
	var seat := at+Vector2(0,-10*factor*(1-press)).rotated(angle)
	var from := center+Vector2(141,-8)*factor
	var spot := from.lerp(seat,u)-Vector2(0,150*factor*4*u*(1-u))
	return Transform2D(angle-TAU*(1-u),Vector2(1+press,1-press)*size,0,spot)

# 원화의 접시 테두리를 따라 잘라 주황색 주방 그림자를 제외한다.
const RIM := [Vector2(82,740),Vector2(670,740),Vector2(670,897),Vector2(640,921),
	Vector2(604,939),Vector2(550,953),Vector2(478,964),Vector2(377,970),
	Vector2(275,964),Vector2(202,953),Vector2(150,939),Vector2(112,921),Vector2(82,897)]

static var white := PackedColorArray([Color.WHITE])
static var rim_points := PackedVector2Array()
static var rim_uvs := PackedVector2Array()

static func _static_init() -> void:
	for v in RIM:
		rim_points.append((v-Vector2(82,740))*0.67-Vector2(197,92))
		rim_uvs.append(v/PROPS.get_size())

static func dessert(canvas: Control, play, t: int, reduced: bool, twins: bool, ending: bool, center: Vector2, factor: float, p: Dictionary, title := false) -> void:
	var age := Cast.pose_age(p.age,p.exact)
	var frame := 1 if age >= 42 and age < 113 else (2 if age >= 113 and age < 195 else (3 if age >= 195 and age < 280 else 0))
	var lift := sin(PI*clampf(p.due/play.step_ms,0,1))
	var contact := 1.0 - smoothstep(0,130,absf(p.due))
	var squish := sin(PI * clampf(age/145.0,0,1)) - 0.43*sin(PI*clampf((age-145)/120.0,0,1))
	if p.exact:
		squish *= 1.18
	# 별은 음식과 숟가락 뒤에서 퍼진다.
	if p.age < 340 and not reduced:
		var u: float = p.age/340.0
		for j in 7:
			var a := -PI+j*PI/6
			var pt := center+Vector2(-16+cos(a)*(96+92*u),-40+sin(a)*(96+84*u))*factor
			Cast.star(canvas,pt,factor*sin(PI*u)*(1.0 if p.exact else 0.7)*(1.0 if j%2 else 0.72))
	var beats := end_beats(play,t,reduced) if ending else -1.0
	if ending and not reduced:
		squish += jelly(beats)
	# 놓치면 푸딩이 한쪽으로 기울며 주저앉는다.
	var h: float = 177 - 44*squish - 17*p.miss
	var w: float = 242 + 28*squish + 12*p.miss
	if twins or beats>=KNOCKS[2]:
		# 원화 왼쪽 절반을 좌우로 맞붙여 체리 없는 접시 두 개를 만든다.
		for direction in [-1,1]:
			canvas.draw_set_transform(center,0,Vector2(direction,1)*factor)
			canvas.draw_texture_rect_region(PROPS,Rect2(-197,-92,198,167),Rect2(82,740,295,249))
	else:
		canvas.draw_set_transform(center,0,Vector2.ONE*factor)
		if title:
			canvas.draw_set_transform(center+Vector2(0,48)*factor,0,Vector2(1,0.14)*factor)
			canvas.draw_circle(Vector2.ZERO,176,Color("19153385"),true,-1,true)
			canvas.draw_set_transform(center,0,Vector2.ONE*factor)
			canvas.draw_polygon(rim_points,white,rim_uvs,PROPS)
		else:
			canvas.draw_texture_rect_region(PROPS,Rect2(-197,-92,394,167),Rect2(82,740,588,249))
	canvas.draw_set_transform(center+Vector2(-16,30)*factor,deg_to_rad(-7*p.miss),Vector2.ONE*factor)
	canvas.draw_texture_rect_region(PROPS,Rect2(-w/2,-h,w,h),PUDDING[frame])
	if play.cherry and not ending:
		canvas.draw_set_transform(Vector2.ZERO)
		return
	var gap := (40*(1-contact)+58*lift)*smoothstep(75,120,age)
	var tip := Vector2(-26,30-h*0.88-gap-35*sin(PI*clampf((age-90)/150.0,0,1)))
	# 결말에서는 푸딩 탑이 쌓일 자리를 비우고 오른쪽으로 빠진다.
	if ending:
		tip.x += 420*(1.0 if reduced else smoothstep(0,0.35,(t-play.ending_ms)/1000.0))
	# 타이틀에서는 손잡이가 TV 아래에 머물도록 숟가락 끝을 축으로 돌린다.
	var angle := 6.0 if p.exact and p.age < Cast.HOLD_MS else contact*6-lift*10
	if play.continuous and not ending:
		angle = contact*6+lift*14
		tip.x -= 16*lift
		tip.y = 30-h*0.88-40*(1-contact)-55*lift
	if title:
		angle += (1.0-contact)*lerpf(24,8,clampf((canvas.size.y-760)/180.0,0,1))
	canvas.draw_set_transform(center+tip*factor,deg_to_rad(angle),Vector2.ONE*factor)
	canvas.draw_texture_rect_region(PROPS,Rect2(-54,-117,277,121),Rect2(850,714,609,265))
	canvas.draw_set_transform(Vector2.ZERO)
	if p.exact and p.age < 170:
		var splash: float = p.age/170.0
		var at := center+tip*factor
		if p.age < 70:
			var length := 36*factor*(1-smoothstep(30,70,p.age))
			Cast.glint(canvas,at,length)
		for j in 3:
			var drop := at+Vector2.from_angle(-2.85+j*1.13)*(40+splash*94)*factor
			drop.y += 44*splash*splash*factor
			var radius := (10-j)*factor*(1-splash*splash)
			canvas.draw_circle(drop,radius,Color("a95413"),true,-1,true)
			canvas.draw_circle(drop-Vector2.ONE*radius*0.34,radius*0.24,COLORS[2],true,-1,true)
