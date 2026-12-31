extends RefCounted

# 만질 수 있는 말랑이의 몸. 그림을 그물로 나누고, 그물눈마다 제 모양으로 돌아가려는 힘을 준다.
# 박자나 판정과 관계없는 놀이라 지난 시간(delta)으로 움직인다.
const N := 11
const STEP := 1.0/120.0
const GRAVITY := 1500.0
const REACH := 78.0
const FIRM := 9.0      # 바닥에 닿은 몇 점이 온몸을 받치므로 제 모양으로 돌아가는 힘이 넉넉해야 한다.
var rest := PackedVector2Array()
var pos := PackedVector2Array()
var vel := PackedVector2Array()
var solid := PackedByteArray()   # 그림이 있는 그물눈. 벽과 바닥에는 이것만 부딪힌다.
var uv := PackedVector2Array()
var faces := PackedInt32Array()
var stiff := 200.0
var damp := 5.0
var center := Vector2.ZERO
var spin := 0.0
var size := Vector2.ZERO
var grabs := {}                  # 손가락 → {at, near:[번호, 세기, 간격]}
var room := Rect2(0,0,420,700)
var hit := 0.0                   # 이번 갱신에서 벽이나 바닥에 부딪힌 빠르기
var spare := 0.0

func _init(from: Rect2, sheet: Vector2, wide: float, spec: Dictionary, alpha: Image) -> void:
	stiff = spec.stiff*FIRM
	damp = spec.damp
	size = Vector2(wide,wide*from.size.y/from.size.x)
	for y in N:
		for x in N:
			var u := Vector2(x,y)/(N-1)
			rest.append((u-Vector2(0.5,0.5))*size)
			# 가장자리는 조금 안쪽을 본다. 테두리 바로 위는 투명해서 바닥에 닿는 점이 사라진다.
			var pixel := from.position+(Vector2(0.5,0.5)+(u-Vector2(0.5,0.5))*0.9)*(from.size-Vector2.ONE)
			uv.append((from.position+u*from.size)/sheet)
			solid.append(int(alpha==null or alpha.get_pixelv(Vector2i(pixel)).a>0.3))
			if x<N-1 and y<N-1:
				var i := y*N+x
				faces.append_array([i,i+1,i+N,i+1,i+N+1,i+N])
	vel.resize(rest.size())
	# 그림의 맨 아래 가운데는 늘 바닥에 닿는다.
	solid[N*(N-1)+N/2] = 1

func place(at: Vector2) -> void:
	pos.clear()
	for p in rest:
		pos.append(at+p)
	vel.fill(Vector2.ZERO)
	center = at

func touches(at: Vector2) -> bool:
	for i in pos.size():
		if solid[i] and pos[i].distance_to(at)<size.x*0.13:
			return true
	return false

func grab(id: int, at: Vector2) -> bool:
	if not touches(at):
		return false
	var near := []
	for i in pos.size():
		var far := pos[i].distance_to(at)
		if far<REACH:
			near.append([i,1-smoothstep(0.25,1.0,far/REACH),pos[i]-at])
	grabs[id] = {"at":at,"near":near}
	return true

func drag(id: int, at: Vector2) -> void:
	if grabs.has(id):
		grabs[id].at = at

func let_go(id: int) -> bool:
	return grabs.erase(id)

func poke(at: Vector2, power: float) -> void:
	for i in pos.size():
		var away := pos[i]-at
		vel[i] += away.normalized()*power*exp(-away.length()/90.0)

# 원래 크기보다 얼마나 늘어났는지. 1이면 그대로다.
func stretch() -> float:
	var low := Vector2.INF
	var high := -Vector2.INF
	for i in pos.size():
		if solid[i]:
			low = low.min(pos[i])
			high = high.max(pos[i])
	var now := high-low
	return maxf(now.x/size.x,now.y/size.y)

func update(delta: float) -> void:
	hit = 0.0
	spare = minf(spare+delta,0.05)
	while spare>=STEP:
		spare -= STEP
		step()

func step() -> void:
	var many := pos.size()
	center = Vector2.ZERO
	for p in pos:
		center += p
	center /= many
	# 지금 모양에 가장 잘 맞는 회전을 구해, 그 자세의 제자리로 당긴다.
	var along := 0.0
	var across := 0.0
	var xx := 0.0
	var yy := 0.0
	var ax := Vector2.ZERO
	var ay := Vector2.ZERO
	for i in many:
		var p := pos[i]-center
		var q := rest[i]
		along += p.dot(q)
		across += q.cross(p)
		ax += p*q.x
		ay += p*q.y
		xx += q.x*q.x
		yy += q.y*q.y
	spin = atan2(across,along)
	# 전체가 늘어난 모양도 조금 따라가야 떡처럼 늘어진다.
	var right := Vector2.RIGHT.rotated(spin).lerp(ax/xx,0.5).limit_length(1.7)
	var below := Vector2.DOWN.rotated(spin).lerp(ay/yy,0.5).limit_length(1.7)
	var mean := Vector2.ZERO
	for v in vel:
		mean += v
	mean /= many
	var calm := exp(-damp*STEP)
	for i in many:
		var goal := center+right*rest[i].x+below*rest[i].y
		var v := vel[i]+(goal-pos[i])*stiff*STEP
		v.y += GRAVITY*STEP
		# 출렁임만 잦아들고 통째로 움직이는 속도는 남는다.
		vel[i] = mean+(v-mean)*calm
	for id in grabs:
		var hold: Dictionary = grabs[id]
		for item in hold.near:
			var i: int = item[0]
			var goal: Vector2 = hold.at+item[2]*0.7
			vel[i] = vel[i].lerp(((goal-pos[i])*58).limit_length(6000),item[1]*0.62)
	# 이웃과 속도를 나눠 그물이 찢어져 보이지 않게 한다.
	for y in N:
		for x in range(1,N):
			var i := y*N+x
			var share := (vel[i]-vel[i-1])*0.14
			vel[i] -= share
			vel[i-1] += share
	for i in range(N,many):
		var share := (vel[i]-vel[i-N])*0.14
		vel[i] -= share
		vel[i-N] += share
	var low := room.position
	var high := room.end
	for i in many:
		pos[i] += vel[i]*STEP
		if not solid[i]:
			# 투명한 모서리도 바닥 밑으로는 접히지 않게 한다.
			pos[i].y = minf(pos[i].y,high.y+2)
			continue
		if pos[i].y>high.y:
			hit = maxf(hit,vel[i].y)
			pos[i].y = high.y
			vel[i] = Vector2(vel[i].x*0.8,-vel[i].y*0.12)
		elif pos[i].y<low.y:
			hit = maxf(hit,-vel[i].y)
			pos[i].y = low.y
			vel[i].y *= -0.2
		if pos[i].x<low.x or pos[i].x>high.x:
			hit = maxf(hit,absf(vel[i].x))
			pos[i].x = clampf(pos[i].x,low.x,high.x)
			vel[i] = Vector2(-vel[i].x*0.2,vel[i].y*0.72)

func draw(on: CanvasItem, sheet: Texture2D) -> void:
	RenderingServer.canvas_item_add_triangle_array(on.get_canvas_item(),faces,pos,PackedColorArray([Color.WHITE]),uv,PackedInt32Array(),PackedFloat32Array(),sheet.get_rid())
