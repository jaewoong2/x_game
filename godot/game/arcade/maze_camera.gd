extends SubViewport

# 복도 한 층을 메시 하나로 묶는다. 보행, 회전, 형광등은 모두 판정 시각을 따라간다.
const Maze = preload("res://game/arcade/maze_judge.gd")
const ROOM := preload("res://game/arcade/backrooms.gdshader")
const VISITORS := [Vector2i(1,2),Vector2i(5,5),Vector2i(7,3)]
const WIDTH := 3.6
const HEIGHT := 3.0
var camera := Camera3D.new()
var hall := MeshInstance3D.new()
var visitor := Sprite3D.new()
var material := ShaderMaterial.new()
var floor_id := -1
var signs := Node3D.new()

func _init() -> void:
	own_world_3d = true
	render_target_update_mode = UPDATE_DISABLED
	material.shader = ROOM
	material.set_shader_parameter("wallpaper",preload("res://art/arcade/backrooms_wall.png"))
	material.set_shader_parameter("exit_art",preload("res://art/arcade/backrooms_exit.png"))
	visitor.texture = preload("res://art/arcade/backrooms_shadow.png")
	visitor.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	visitor.pixel_size = 2.38/visitor.texture.get_height()
	add_child(visitor)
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
	visitor.position = point(VISITORS[floor_id])+Vector3(.58,1.19,-.24)
	material.set_shader_parameter("visitor",Vector2(visitor.position.x,visitor.position.z))
	material.set_shader_parameter("exit_at",Vector2(maze.door)*WIDTH)

func render(maze: Maze, ms: int, reduced: bool, flash: float, area: Vector2) -> void:
	var target := Vector2i((area*1.5).round())
	if target.x<2 or target.y<2:
		return
	if size!=target:
		size = target
	if floor_id!=maze.room:
		build(maze)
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
	# 지나간 그림자는 돌아봐도 없다. 한 칸 앞까지 오기 전에 시야에서 지운다.
	var distance := camera.position.distance_to(visitor.position)
	var presence := smoothstep(5.1,6.6,distance)
	if maze.trail.has(VISITORS[floor_id]):
		presence = 0.0
	visitor.modulate.a = presence
	visitor.visible = presence>0.0
	material.set_shader_parameter("presence",0.0 if reduced else presence)
	material.set_shader_parameter("pulse",flash)
	render_target_update_mode = UPDATE_WHEN_VISIBLE
