extends SubViewport

# 복도 한 층을 메시 하나로 묶는다. 보행, 회전, 형광등은 모두 판정 시각을 따라간다.
const Maze = preload("res://game/arcade/maze_judge.gd")
const ROOM := preload("res://game/arcade/backrooms.gdshader")
var grid: Array = []
var shadow_cell := Vector2i.ZERO
var waiting_cell := Vector2i.ZERO
const WIDTH := 3.6
const HEIGHT := 3.0
var camera := Camera3D.new()
var hall := MeshInstance3D.new()
var visitor := Sprite3D.new()
var material := ShaderMaterial.new()
var floor_id := -1
var signs := Node3D.new()
var cassette := Sprite3D.new()
var prints: Array[Sprite3D] = []

func _init() -> void:
	own_world_3d = true
	render_target_update_mode = UPDATE_DISABLED
	material.shader = ROOM
	material.set_shader_parameter("wallpaper",load("res://art/arcade/backrooms_wall.png"))
	material.set_shader_parameter("exit_art",load("res://art/arcade/backrooms_exit.png"))
	visitor.texture = load("res://art/arcade/backrooms_shadow.png")
	visitor.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	visitor.pixel_size = 2.38/visitor.texture.get_height()
	add_child(visitor)
	cassette.texture = load("res://art/arcade/backrooms_tape.svg")
	cassette.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	cassette.pixel_size = 1.55/cassette.texture.get_width()
	add_child(cassette)
	for i in 3:
		var pair := Sprite3D.new()
		pair.texture = load("res://art/arcade/backrooms_steps.svg")
		pair.pixel_size = 1.04/pair.texture.get_width()
		add_child(pair)
		prints.append(pair)
	hall.material_override = material
	add_child(hall)
	add_child(signs)
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.fov = 88.0
	camera.far = 55.0
	add_child(camera)

func point(cell: Vector2i) -> Vector3:
	return Vector3(cell.x,0,cell.y)*WIDTH

func quad(mesh: SurfaceTool, corner: Vector3, u: Vector3, v: Vector3, kind: int, sides: int) -> void:
	mesh.set_uv2(Vector2(kind,sides))
	for uv in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.DOWN]:
		mesh.set_uv(uv)
		mesh.add_vertex(corner+u*uv.x+v*uv.y)

func label(value: String, where: Vector3, side: int) -> void:
	var sign := Label3D.new()
	sign.text = value
	sign.font_size = 72
	sign.outline_size = 0
	sign.pixel_size = 0.008
	sign.modulate = Color("573f1c")
	sign.position = where
	sign.rotation.y = -side*PI/2
	signs.add_child(sign)

func build(maze: Maze) -> void:
	floor_id = maze.room
	grid = maze.rooms[floor_id]
	# 맵을 다시 그릴 때마다 실제 복도 위에 그림자를 놓는다.
	shadow_cell = maze.cell
	for i in mini(3,maze.distance[maze.cell]):
		shadow_cell += Maze.DIRS[maze.next_side(shadow_cell,maze.distance)]
	waiting_cell = shadow_cell
	for cell: Vector2i in maze.distance:
		if maze.distance[cell]==2:
			waiting_cell = cell
			break
	for sign in signs.get_children():
		sign.queue_free()
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for cell: Vector2i in maze.distance:
		var center := point(cell)
		var corner := center-Vector3(1,0,1)*WIDTH/2
		var walls := 0
		for side in 4:
			var dir: Vector2i = Maze.DIRS[side]
			if maze.distance.has(cell+dir):
				continue
			walls |= 1<<side
			var normal := Vector3(dir.x,0,dir.y)
			var right := normal.cross(Vector3.UP)
			var base := center+normal*WIDTH/2
			var left_open := maze.distance.has(cell+Maze.DIRS[posmod(side-1,4)])
			var right_open := maze.distance.has(cell+Maze.DIRS[(side+1)%4])
			var trim := int(not left_open)+2*int(not right_open)
			var exit_wall := cell==maze.door and maze.distance.has(cell-dir)
			quad(mesh,base-right*WIDTH/2,right*WIDTH,Vector3.UP*HEIGHT,3 if exit_wall else 2,trim)
			if not maze.distance.has(cell-dir) or cell==maze.door:
				continue
			elif not left_open or not right_open:
				var stencil := "B%02d"%(floor_id+1)
				if left_open:
					stencil = "<  "+stencil
				if right_open:
					stencil += "  >"
				label(stencil,base-normal*.016+Vector3.UP*1.57,side)
		quad(mesh,corner,Vector3.RIGHT*WIDTH,Vector3.BACK*WIDTH,0,walls)
		quad(mesh,corner+Vector3.UP*HEIGHT,Vector3.RIGHT*WIDTH,Vector3.BACK*WIDTH,1,0)
	hall.mesh = mesh.commit()
	material.set_shader_parameter("exit_at",Vector2(maze.door)*WIDTH)

# 발자국은 벽을 뚫지 않고 칸과 칸 사이에만 남는다.
func trace(maze: Maze, ms: int, reduced: bool, flash: float) -> void:
	cassette.visible = maze.room not in maze.tapes and maze.passed_at<0
	var bob := 0.0 if reduced else .09*sin(TAU*ms/(maze.beat*2))
	cassette.position = point(maze.tape)+Vector3.UP*(1.32+bob)
	material.set_shader_parameter("tape_at",Vector2(maze.tape)*WIDTH if cassette.visible else Vector2(-100,-100))
	var return_trip := maze.tapes.size()==maze.rooms.size()
	var costs := maze.distance if return_trip else maze.tape_distance
	var lit := return_trip or (cassette.visible and maze.combo>=Maze.TRAIL_COMBO)
	material.set_shader_parameter("rescue",return_trip)
	var at := maze.cell
	for pair in prints:
		pair.visible = lit and costs[at]>0
		if pair.visible:
			var side := maze.next_side(at,costs)
			var dest: Vector2i = at+Maze.DIRS[side]
			var offset := point(Maze.DIRS[(side+3)%4])*.23
			pair.position = point(at).lerp(point(dest),.52)+Vector3.UP*.018+offset
			pair.rotation = Vector3(-PI/2,-side*PI/2,0)
			pair.modulate = Color("69ffdf") if return_trip else Color.WHITE
			pair.modulate.a = .8+.2*flash
			at = dest

func render(maze: Maze, ms: int, reduced: bool, flash: float, area: Vector2) -> void:
	var target := Vector2i((area*1.5).round())
	if target.x<2 or target.y<2:
		return
	if size!=target:
		size = target
	if floor_id!=maze.room or not is_same(grid,maze.rooms[maze.room]):
		build(maze)
	trace(maze,ms,reduced,flash)
	var f := float(maze.facing)
	var center := point(maze.cell)
	var age := ms-maze.moved_at
	var progress := 1.0 if reduced else smoothstep(0.0,300.0,float(age))
	var lift := 0.0
	if maze.lane_used==Maze.FORWARD:
		center -= point(Maze.DIRS[maze.facing])*(1.0-progress)
		lift = .065*sin(progress*PI)
	elif maze.lane_used>=0:
		f += (1.0-progress)*(1.0 if maze.lane_used==Maze.LEFT else -1.0)
	camera.rotation.y = -f*PI/2
	camera.position = center+Vector3.UP*(1.5+lift)+camera.basis.z*1.17
	# 마지막 녹음을 찾으면 그림자가 출구 두 칸 앞에서 기다린다.
	var spot: Vector2i = shadow_cell
	if maze.tapes.size()==maze.rooms.size():
		spot = waiting_cell
	visitor.position = point(spot)+Vector3(.58,1.19,-.24)
	material.set_shader_parameter("visitor",Vector2(visitor.position.x,visitor.position.z))
	var distance := camera.position.distance_to(visitor.position)
	var presence := smoothstep(5.1,6.6,distance)
	if maze.trail.has(spot):
		presence = 0.0
	visitor.modulate.a = presence
	visitor.visible = presence>0.0
	material.set_shader_parameter("presence",0.0 if reduced else presence)
	material.set_shader_parameter("pulse",flash)
	render_target_update_mode = UPDATE_WHEN_VISIBLE
