extends RefCounted

# 말랑이 열두 개. stiff는 제 모양으로 돌아오는 힘, damp는 출렁임이 잦아드는 빠르기, pitch는 누를 때 나는 음이다.
const GIFTS := [3,8,11]   # 처음부터 있는 것. 나머지는 왁뿌볼을 말끔하게 깨면 나온다.
const LIST := [
	{"name":"복숭아","feel":"탱글탱글","stiff":300.0,"damp":4.2,"pitch":0,"wax":"ffd9cf"},
	{"name":"고양이 발","feel":"말랑말랑","stiff":190.0,"damp":5.0,"pitch":5,"wax":"fff0dc"},
	{"name":"병아리","feel":"폭신폭신","stiff":240.0,"damp":6.5,"pitch":9,"wax":"ffeaa0"},
	{"name":"찹쌀떡","feel":"쫀득쫀득","stiff":130.0,"damp":6.0,"pitch":-3,"wax":"fbf3e6"},
	{"name":"문어","feel":"흐물흐물","stiff":105.0,"damp":3.6,"pitch":-5,"wax":"ffc4b4"},
	{"name":"딸기","feel":"탱글탱글","stiff":320.0,"damp":4.6,"pitch":4,"wax":"ffc9cf"},
	{"name":"식빵","feel":"푹신푹신","stiff":220.0,"damp":8.5,"pitch":-1,"wax":"f6ddb4"},
	{"name":"아기 물범","feel":"통통","stiff":260.0,"damp":4.4,"pitch":2,"wax":"dfe9f6"},
	{"name":"구름","feel":"몽실몽실","stiff":120.0,"damp":7.5,"pitch":12,"wax":"c9e4f7"},
	{"name":"개구리","feel":"찰랑찰랑","stiff":170.0,"damp":3.4,"pitch":-8,"wax":"cfeab4"},
	{"name":"만두","feel":"쫄깃쫄깃","stiff":210.0,"damp":5.2,"pitch":-2,"wax":"f3e6d0"},
	{"name":"푸딩","feel":"출렁출렁","stiff":155.0,"damp":2.9,"pitch":7,"wax":"ffdf94"}]
# 왁뿌볼 열두 개에 들어 있는 순서. 아직 없는 것부터 나온다.
const ORDER := [0,2,5,1,9,7,4,6,10,3,8,11]
const SHEETS := ["res://art/arcade/squish1.png","res://art/arcade/squish2.png"]
static var boxes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/arcade/boxes.json"))

# 그리는 동안 놓이지 않게 붙잡아 두고, 오락실을 나갈 때 비운다.
static var sheets := {}

static func sheet(index: int) -> Texture2D:
	var path: String = SHEETS[index/6]
	if not sheets.has(path):
		sheets[path] = load(path)
	return sheets[path]

static func box(index: int) -> Rect2:
	return area("squish%d"%(index/6+1),index%6)

static func area(sheet_name: String, cell: int) -> Rect2:
	var b: Array = boxes[sheet_name][cell]
	return Rect2(b[0],b[1],b[2],b[3])

# 발밑(아래 가운데)을 기준으로 그린다.
static func draw(on: CanvasItem, index: int, foot: Vector2, width: float, stretch := Vector2.ONE, tint := Color.WHITE, angle := 0.0) -> void:
	var from := box(index)
	var to := Vector2(width,width*from.size.y/from.size.x)
	on.draw_set_transform(foot,angle,stretch)
	on.draw_texture_rect_region(sheet(index),Rect2(Vector2(-to.x/2,-to.y),to),from,tint)
	on.draw_set_transform(Vector2.ZERO)
