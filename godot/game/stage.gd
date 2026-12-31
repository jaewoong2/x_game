extends Control

const ROOM = preload("res://art/set.png")
const CHEF = preload("res://art/chef.png")
const CHEF_CUES = preload("res://art/chef_cues.png")
# 각 자세의 원화 영역과 허리 중심. 고개를 숙여도 조리대에서 발이 밀리지 않는다.
const CHEF_FRAMES = [
	[Rect2(88,12,470,614),Vector2(364,624)],
	[Rect2(682,12,460,614),Vector2(956,624)],
	[Rect2(133,675,460,572),Vector2(278,1244)],
	[Rect2(647,640,568,607),Vector2(926,1244)]]
enum Chef { WAIT, READY, NOD, PASS }
const PROPS = preload("res://art/props.png")
const FANS = preload("res://art/audience.png")
const Round = preload("res://game/round.gd")
const Records = preload("res://game/records.gd")
const Cast = preload("res://game/cast.gd")
const StudioCast = preload("res://game/studio_cast.gd")
const COOK = [
	[25,44,465,416,379,455], [519,52,472,408,878,455], [1035,50,457,410,1370,455],
	[24,550,462,431,371,973], [491,550,508,431,886,973], [1015,550,508,431,1400,973]]
const PUDDING = [Rect2(197,28,370,274), Rect2(925,115,444,182),
	Rect2(212,333,350,352), Rect2(938,398,383,281)]
const CROWD = [
	[Rect2(40,65,348,359),Rect2(464,18,310,406),Rect2(868,78,339,346)],
	[Rect2(42,470,348,369),Rect2(465,430,322,409),Rect2(864,487,343,352)],
	[Rect2(4,891,431,350),Rect2(438,854,371,387),Rect2(829,900,405,341)]]
const COLORS = [Color("e2674e"),Color("f3c77b"),Color("fff8ea"),Color("3f4467")]
var channel := 0
var drawn_channel := -1
var cast = Cast.new(self)
var studio_cast = StudioCast.new(self, cast)
var play
var t := 0
var live := false
var reduced := false
var stats: Dictionary

func _init():
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func setup(index: int, round_data, on_air: bool):
	channel = index
	play = round_data
	live = on_air
	drawn_channel = active_channel()
	if not (play and play.is_studio):
		cast.use(drawn_channel)
	refresh(0, play.result(0))

func active_channel() -> int:
	if play and play.is_studio:
		return 6
	if play and play.is_remix:
		return play.channel_of(t, 0)
	return channel

func refresh(ms: int, result: Dictionary):
	t = ms
	stats = result
	queue_redraw()

func _draw():
	if not play:
		return
	if play.is_studio:
		studio_cast.draw(play, t, live, reduced)
	else:
		var ch := active_channel()
		if ch != drawn_channel:
			drawn_channel = ch
			cast.use(ch)
		if ch == 0:
			kitchen()
		else:
			cast.draw(ch,play,t,live,reduced)
	if live and not play.is_studio:
		if normal_ending():
			outro()
		elif active_channel() in [0,1] and t<play.ending_ms:
			audience()

func normal_ending() -> bool:
	return live and t>=play.ending_ms and (play.watch or stats.rating<Records.ENDING)

# 시청률과 하단 판정판 사이에서 방송별 소품을 움직인다.
func outro():
	var seconds: float = 1.5 if reduced else (t-play.ending_ms)/1000.0
	var grow := smoothstep(0,0.57,seconds)
	var spin := smoothstep(0.28,0.86,seconds)
	var height := size.y*0.68-148
	var center := Vector2(210,size.y*0.32+40+height/2)
	var scale_by := minf(1,height/370)
	match active_channel():
		0:
			# 냄비가 터지자 점점 작은 푸딩이 떨어져 탑이 된다. 떨어진 자리에서 한 번 눌린 뒤 함께 기우뚱거린다.
			var table := size.y*0.32+43*minf(1,size.y*0.32/145)
			var usable := size.y-table-98
			var factor := minf(1,usable/390)
			var top := Vector2(210-16*factor,table+usable*0.64-142*factor)
			for j in 3:
				var since := seconds-0.22*j
				var drop := pow(clampf(since/0.3,0,1),2)
				var press := 0.16*sin(PI*clampf((since-0.3)/0.2,0,1))
				var wide: float = [176,130,94][j]*factor
				var dim := Vector2(wide*(1+press),wide*0.73*(1-press))
				var lean := 0.0 if reduced else (j+1)*2.2*sin(maxf(0,seconds-0.9)*TAU)
				draw_set_transform(Vector2(top.x+lean,lerpf(-10,top.y+wide*0.1,drop)),deg_to_rad(lean))
				draw_texture_rect_region(PROPS,Rect2(-dim.x/2,-dim.y,dim.x,dim.y),PUDDING[0])
				top.y -= wide*0.63
			draw_set_transform(Vector2.ZERO)
		1:
			for j in 10:
				var drop := smoothstep(0,0.83,seconds-j*0.057)
				var end_y := center.y+height*(0.24-j%3*0.18)
				prop(Vector2(40+j*39,lerpf(-90,end_y,drop)),145,19*sin(5*seconds+j))
		2:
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
		3:
			# 양옆에서 미끄러져 들어와 주인공 앞에 한 줄로 선다. 얼굴은 가리지 않는다.
			for j in 5:
				var slide := smoothstep(0,0.7,seconds-0.12*absf(j-2))
				var x := lerpf(-90.0 if j<2 else (510.0 if j>2 else 210.0),50+j*80,slide)
				var rise := (1-slide)*150 if j==2 else 0.0
				var hop := 0.0 if reduced else 10*absf(sin((seconds+j*0.12)*TAU))*float(slide==1)
				prop(Vector2(x,center.y+height*0.5-54+rise-hop),96,88+(0.0 if reduced else 6*sin(seconds*9+j)))
		4:
			prop(center,350*grow*scale_by,360*spin)

func prop(at: Vector2, width: float, angle: float):
	if width <= 0:
		return
	match active_channel():
		1: cast.sprite("props",3,at,width*0.92,angle)
		2: cast.sprite("rice",5,at,width*0.8,angle)
		3: cast.pose("penguin",3,at+Vector2(0,46).rotated(deg_to_rad(angle-88)),width*0.95,angle-88)
		4: cast.sprite("gimbap",3,at,width,angle)
	draw_set_transform(Vector2.ZERO)

# 반 박 앞의 예고 동작과 실제로 맞힌 직후의 반동을 분리한다.
func pose(side := -1) -> Dictionary:
	var age := 5000
	var due := 999
	var missed := 0.0
	for n in play.notes:
		if n.at > t + play.step_ms:
			break
		if n.get("ch",0) != 0:
			continue
		if side >= 0 and n.side != side:
			continue
		if n.hit >= 0 and n.hit <= t:
			age = t - n.hit
		elif n.kind != "up" and n.at - t >= -120:
			due = n.at - t
		elif n.hit < 0:
			missed = maxf(missed,Cast.miss_at(t-n.at))
	return {"age":age,"due":due,"miss":missed}

# 실제 성공 시각은 푸딩 반동에만 쓴다. 놓치거나 일찍 쳐도 다음 예고는 같은 때에 온다.
func chef_frame() -> int:
	var step: float = play.step_ms
	match Cast.cue_at(play,t):
		Cast.Cue.READY: return Chef.READY
		Cast.Cue.BEAT: return Chef.NOD
	if live and not play.watch:
		var group: int = play.group_of(t)
		if group >= 0:
			var turn: float = play.intro_ms+(group+0.5)*play.group_ms
			if t >= turn-step*1.6 and t < turn+step:
				return Chef.PASS
	return Chef.WAIT

func draw_chef(at: Vector2, height: float, frame: int):
	var region: Rect2 = CHEF_FRAMES[frame][0]
	var waist: Vector2 = CHEF_FRAMES[frame][1]
	var k := height/600.0
	draw_texture_rect_region(CHEF_CUES,Rect2(at+(region.position-waist)*k,region.size*k),region)

func kitchen():
	var floor_y := size.y * 0.32
	var wall := minf(1, floor_y / 145)
	var offset := floor_y - 237 * wall
	if offset > 0:
		draw_texture_rect_region(ROOM,Rect2(0,0,420,offset+1),Rect2(0,0,941,100))
	draw_texture_rect_region(ROOM,Rect2(0,offset,420,282*wall),Rect2(0,0,941,630))
	var table := floor_y + 43 * wall
	draw_texture_rect_region(ROOM,Rect2(0,table-1,420,size.y-table+1),Rect2(0,628,941,1044))
	var k := clampf((floor_y - 24) / 430,0.19,0.36)
	var anchor := Vector2(108 + k * 100,floor_y)
	if live and t >= play.ending_ms:
		# 냄비가 넘치는 장면은 마지막 입력 뒤에만 나온다.
		var frame := 5 if reduced or t >= play.ending_ms+800 else 4
		var c = COOK[frame]
		draw_texture_rect_region(CHEF,Rect2(anchor+Vector2(c[0]-c[4],c[1]-c[5])*k,Vector2(c[2],c[3])*k),Rect2(c[0],c[1],c[2],c[3]))
	else:
		draw_chef(Vector2(94,floor_y),420*k,chef_frame())
		anchor.x = 191
		draw_texture_rect_region(CHEF,Rect2(anchor+Vector2(-84,-165)*k,Vector2(198,168)*k),Rect2(284,290,198,168))
	for j in (0 if reduced else 5):
		var u := ((t + 247*j) % 1400) / 1400.0
		draw_circle(anchor+Vector2(48+13*sin(u*6+j),-113-u*163)*k,(7+u*12)*k,Color(1,1,0.95,sin(u*PI)*0.7))
	var twins: bool = live and not play.is_remix and t >= 17900 and t < 41800
	var usable := size.y - table - (98 if live else 0)
	var center := table + usable * 0.64
	var factor := minf(1.0, usable / 390)
	if twins:
		for side in 2:
			dessert(Vector2(107+side*206,center-25),minf(factor,0.50),pose(side))
	else:
		dessert(Vector2(210,center),factor,pose())

func dessert(center: Vector2, factor: float, p: Dictionary, title := false):
	var age: int = p.age
	var frame := 1 if age >= 42 and age < 113 else (2 if age >= 113 and age < 195 else (3 if age >= 195 and age < 280 else 0))
	var lift := sin(PI*clampf(p.due/play.step_ms,0,1))
	var contact := 1.0 - smoothstep(0,130,absf(p.due))
	var squish := sin(PI * clampf(age/145.0,0,1)) - 0.43*sin(PI*clampf((age-145)/120.0,0,1))
	# 놓치면 푸딩이 한쪽으로 기울며 주저앉는다.
	var h: float = 177 - 44*squish - 17*p.miss
	var w: float = 242 + 28*squish + 12*p.miss
	draw_set_transform(center,0,Vector2.ONE*factor)
	draw_texture_rect_region(PROPS,Rect2(-197,-92,394,167),Rect2(82,740,588,249))
	draw_set_transform(center+Vector2(-16,30)*factor,deg_to_rad(-7*p.miss),Vector2.ONE*factor)
	draw_texture_rect_region(PROPS,Rect2(-w/2,-h,w,h),PUDDING[frame])
	var gap := (40*(1-contact)+58*lift)*smoothstep(75,120,age)
	var tip := Vector2(-26,30-h*0.88-gap-35*sin(PI*clampf((age-90)/150.0,0,1)))
	# 결말에서는 푸딩 탑이 쌓일 자리를 비우고 오른쪽으로 빠진다.
	if normal_ending():
		tip.x += 420*(1.0 if reduced else smoothstep(0,0.35,(t-play.ending_ms)/1000.0))
	# 타이틀에서는 손잡이가 TV 아래에 머물도록 숟가락 끝을 축으로 돌린다.
	var angle := contact*6-lift*10
	if title:
		angle += (1.0-contact)*lerpf(24,8,clampf((size.y-760)/180.0,0,1))
	draw_set_transform(center+tip*factor,deg_to_rad(angle),Vector2.ONE*factor)
	draw_texture_rect_region(PROPS,Rect2(-54,-117,277,121),Rect2(850,714,609,265))
	draw_set_transform(Vector2.ZERO)
	if age < 295 and not reduced:
		var u := age/295.0
		for j in 6:
			var a := j*PI/3+0.23
			var pt := center+Vector2(-16+cos(a)*(134+38*u),-58+sin(a)*(94+48*u))*factor
			Cast.star(self,pt,factor*sin(PI*u),u)

func audience():
	var count := mini(3,int(stats.longest/5.0))
	var fever: bool = stats.combo >= 15
	var seats := 246
	for j in count:
		var age: int = t-stats.cheer-j*60
		var row := 2 if age>=0 and age<700 else (1 if t-stats.last<220 else 0)
		var rect: Rect2 = CROWD[row][j]
		var dim := rect.size*0.102
		var beat_hop := 6.0*absf(sin(t*PI/play.beat_ms+j*0.5)) if fever and not reduced else 0.0
		var jump := absf(sin(age*PI/350))*15 if row==2 and not reduced else beat_hop
		var pos := Vector2(seats+(j-(count-1)*0.5)*39,size.y*0.32-jump)
		draw_texture_rect_region(FANS,Rect2(pos-Vector2(dim.x/2,dim.y),dim),rect)
	if not reduced and t - stats.burst < 1200:
		for i in 28:
			var u: float = (t-stats.burst-i%7*35)/940.0
			if u>0 and u<1:
				var x := 210+(1 if i%2 else -1)*(216-(40+i%9*4)*sin(PI*u))
				var y := size.y*(0.37+i%5*0.05-(0.74+i%6*0.1)*u+1.14*u*u)
				draw_set_transform(Vector2(x,y),i+u*9)
				draw_rect(Rect2(-3,-7,6,14),COLORS[i%4])
		draw_set_transform(Vector2.ZERO)
