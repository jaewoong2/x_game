extends RefCounted

# 만질 수 있는 말랑이의 몸. 그림을 그물로 나누고, 그물눈마다 제 모양으로 돌아가려는 힘을 준다.
# 박자나 판정과 관계없는 놀이라 지난 시간(delta)으로 움직인다.
const N := 7
const STEP := 1.0/120.0
const GRAVITY := 1500.0
const FIRM := 9.0
const MAX_STRAIN := 0.65  # 한 변의 방향 변화가 45도보다 작도록 1/√2 미만을 쓴다.
var rest := PackedVector2Array()
var pos := PackedVector2Array()
var vel := PackedVector2Array()
var solid := PackedByteArray()   # 그림이 있는 그물눈. 벽과 바닥에는 이것만 부딪힌다.
var uv := PackedVector2Array()
var faces := PackedInt32Array()
var reach: float
var pinch: float
var stiff := 200.0
var center := Vector2.ZERO
var inertia := Vector2.ZERO
var calm := 1.0
var span := Vector2.ZERO
var grounded := false
var size := Vector2.ZERO
var grabs := {}                  # 손가락 → {at, near:[번호, 세기, 간격]}
var room := Rect2(0,0,420,700)
var hit := 0.0                   # 이번 갱신에서 벽이나 바닥에 부딪힌 빠르기
var spare := 0.0

# 시트마다 한 번만 투명도를 읽고, 말랑이마다 충돌점 49개만 보관한다.
static func collision_mask(from: Rect2, alpha: Image) -> PackedByteArray:
	var mask := PackedByteArray()
	for y in N:
		for x in N:
			var u := Vector2(x,y)/(N-1)
			# 가장자리는 조금 안쪽을 본다. 테두리 바로 위는 투명해서 바닥에 닿는 점이 사라진다.
			var pixel := from.position+(Vector2(0.5,0.5)+(u-Vector2(0.5,0.5))*0.85)*(from.size-Vector2.ONE)
			mask.append(int(alpha.get_pixelv(Vector2i(pixel)).a>0.3))
	mask[N*(N-1)+N/2] = 1
	return mask

func _init(from: Rect2, sheet: Vector2, wide: float, spec: Dictionary, mask: PackedByteArray) -> void:
	solid = mask
	reach = spec.reach
	pinch = spec.pinch
	stiff = spec.stiff*FIRM
	calm = exp(-spec.damp*STEP)
	size = Vector2(wide,wide*from.size.y/from.size.x)
	for y in N:
		for x in N:
			var u := Vector2(x,y)/(N-1)
			var offset := (u-Vector2(0.5,0.5))*size
			rest.append(offset)
			inertia += offset*offset
			uv.append((from.position+u*from.size)/sheet)
			if x<N-1 and y<N-1:
				var i := y*N+x
				faces.append_array([i,i+1,i+N,i+1,i+N+1,i+N])
	vel.resize(rest.size())

func place(at: Vector2) -> void:
	pos.clear()
	for p in rest:
		pos.append(at+p)
	vel.fill(Vector2.ZERO)
	center = at
	span = size
	grounded = false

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
		if far<reach:
			near.append([i,1-smoothstep(0.25,1.0,far/reach),(pos[i]-at)*(1.0-pinch)])
	grabs[id] = {"at":at.clamp(room.position,room.end),"near":near}
	return true

func drag(id: int, at: Vector2) -> void:
	if grabs.has(id):
		grabs[id].at = at.clamp(room.position,room.end)

func let_go(id: int) -> bool:
	return grabs.erase(id)

func poke(at: Vector2, power: float) -> void:
	for i in pos.size():
		var away := pos[i]-at
		vel[i] += away.normalized()*power*exp(-away.length()/90.0)

# 원래 크기보다 얼마나 늘어났는지. 1이면 그대로다.
func stretch() -> float:
	return maxf(span.x/size.x,span.y/size.y)

func update(delta: float) -> void:
	hit = 0.0
	spare = minf(spare+delta,0.05)
	while spare>=STEP:
		spare -= STEP
		step()

func step() -> void:
	var many := pos.size()
	var ax := Vector2.ZERO
	var ay := Vector2.ZERO
	var mean := Vector2.ZERO
	for i in many:
		var p := pos[i]-center
		ax += p*rest[i].x
		ay += p*rest[i].y
		mean += vel[i]
	mean /= many
	# 지금 모양에 가장 잘 맞는 회전과 전체가 늘어난 정도.
	var axis := Vector2(ax.x+ay.y,ax.y-ay.x).normalized()
	var down := Vector2(-axis.y,axis.x)
	var follow := 0.5 if grabs.is_empty() else 0.72
	var right := axis.lerp(ax/inertia.x,follow).limit_length(1.7)
	var below := down.lerp(ay/inertia.y,follow).limit_length(1.7)
	# 손을 놓고 바닥에 앉으면 천천히 똑바로 돌아온다.
	if grounded and grabs.is_empty():
		right = right.lerp(Vector2.RIGHT,0.012)
		below = below.lerp(Vector2.DOWN,0.012)
	for i in many:
		var goal := center+right*rest[i].x+below*rest[i].y
		var v := vel[i]+(goal-pos[i])*(stiff*STEP)
		v.y += GRAVITY*STEP
		vel[i] = mean+(v-mean)*calm
	if not grabs.is_empty():
		share_drag()
	advance(axis,down)

func share_drag() -> void:
	for id in grabs:
		var hold: Dictionary = grabs[id]
		for item in hold.near:
			var i: int = item[0]
			var goal: Vector2 = hold.at+item[2]
			vel[i] = vel[i].lerp(((goal-pos[i])*58).limit_length(6000),item[1]*0.62)
	# 한 손으로 누른 자국은 남기고, 두 손으로 당길 때는 몸 전체가 함께 늘어난다.
	var share := 0.78 if grabs.size()==1 else 0.96
	var flow := Vector2.ZERO
	var vx := Vector2.ZERO
	var vy := Vector2.ZERO
	for i in vel.size():
		flow += vel[i]
		vx += vel[i]*rest[i].x
		vy += vel[i]*rest[i].y
	flow /= vel.size()
	vx /= inertia.x
	vy /= inertia.y
	for i in vel.size():
		vel[i] = vel[i].lerp(flow+vx*rest[i].x+vy*rest[i].y,share)

func advance(axis: Vector2, down: Vector2) -> void:
	# 회전한 원형과 비교해 가장 많이 변한 가로·세로 변을 찾는다.
	var many := pos.size()
	var cell := size/(N-1)
	var dx := axis*cell.x
	var dy := down*cell.y
	var ex := 0.0
	var ey := 0.0
	center = Vector2.ZERO
	for i in many:
		var p := pos[i]+vel[i]*STEP
		pos[i] = p
		center += p
		if i%N:
			ex = maxf(ex,(p-pos[i-1]-dx).length_squared())
		if i>=N:
			ey = maxf(ey,(p-pos[i-N]-dy).length_squared())
	center /= many
	var strain := maxf(ex/(cell.x*cell.x),ey/(cell.y*cell.y))
	var low := Vector2.INF
	var high := -Vector2.INF
	# 그물눈이 뒤집히기 전에 이동과 회전은 유지하고 변형만 줄인다.
	var ratio := MAX_STRAIN/sqrt(strain) if strain>MAX_STRAIN*MAX_STRAIN else 1.0
	for i in many:
		if ratio<1.0:
			var base := center+axis*rest[i].x+down*rest[i].y
			var p := base.lerp(pos[i],ratio)
			vel[i] += (p-pos[i])*(0.18/STEP)
			pos[i] = p
		if solid[i]:
			low = low.min(pos[i])
			high = high.max(pos[i])
	span = high-low
	contact(low,high)

func contact(low: Vector2, high: Vector2) -> void:
	var depth := (room.position-low).max(Vector2.ZERO)+(high-room.end).max(Vector2.ZERO)
	grounded = high.y>=room.end.y
	if depth==Vector2.ZERO:
		return
	# 닿은 쪽은 벽에 두고 반대편까지 함께 눌러, 테두리가 한 줄에 포개지지 않게 한다.
	var squeeze := (depth*0.75/span).min(Vector2(0.18,0.18))
	var scale_by := (Vector2.ONE-squeeze).min(room.size/span)
	var start := low.clamp(room.position,room.end-span*scale_by)
	var friction := Vector2(0.92 if grounded else 1.0,0.95 if depth.x>0 else 1.0)
	for i in pos.size():
		var p := start+(pos[i]-low)*scale_by
		var v := vel[i]+(p-pos[i])/STEP
		vel[i] = v*friction
		pos[i] = p
	center = start+(center-low)*scale_by
	span *= scale_by
	hit = maxf(hit,maxf(depth.x,depth.y)/STEP)

func draw(on: CanvasItem, sheet: Texture2D) -> void:
	RenderingServer.canvas_item_add_triangle_array(on.get_canvas_item(),faces,pos,PackedColorArray([Color.WHITE]),uv,PackedInt32Array(),PackedFloat32Array(),sheet.get_rid())
