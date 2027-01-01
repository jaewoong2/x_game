extends RefCounted

# stiff는 복원력, damp는 감쇠, reach는 딸려 오는 반경, pinch는 손끝으로 오므리는 비율.
# sound는 arcade_sound.py의 누름·놓기 한 쌍, buzz는 진동 길이(ms), strength는 세기다.
const GIFTS := [3,8,11]   # 처음부터 있는 것. 나머지는 왁뿌볼을 말끔하게 깨면 나온다.
const LIST := [
	{"name":"TOY_PEACH","feel":"TOY_PEACH_FEEL","stiff":300.0,"damp":4.2,"pitch":0,
		"reach":88.0,"pinch":0.23,"sound":"peach","buzz":19,"strength":0.67},
	{"name":"TOY_PAW","feel":"TOY_PAW_FEEL","stiff":190.0,"damp":5.0,"pitch":5,
		"reach":63.0,"pinch":0.48,"sound":"paw","buzz":16,"strength":0.39},
	{"name":"TOY_CHICK","feel":"TOY_CHICK_FEEL","stiff":240.0,"damp":6.5,"pitch":9,
		"reach":71.0,"pinch":0.36,"sound":"chick","buzz":12,"strength":0.29},
	{"name":"TOY_MOCHI","feel":"TOY_MOCHI_FEEL","stiff":130.0,"damp":6.0,"pitch":-3,
		"reach":94.0,"pinch":0.52,"sound":"mochi","buzz":37,"strength":0.64},
	{"name":"TOY_OCTOPUS","feel":"TOY_OCTOPUS_FEEL","stiff":105.0,"damp":3.6,"pitch":-5,
		"reach":61.0,"pinch":0.58,"sound":"octopus","buzz":32,"strength":0.36},
	{"name":"TOY_BERRY","feel":"TOY_BERRY_FEEL","stiff":320.0,"damp":4.6,"pitch":4,
		"reach":79.0,"pinch":0.16,"sound":"berry","buzz":14,"strength":0.76},
	{"name":"TOY_BREAD","feel":"TOY_BREAD_FEEL","stiff":220.0,"damp":8.5,"pitch":-1,
		"reach":101.0,"pinch":0.46,"sound":"bread","buzz":25,"strength":0.31},
	{"name":"TOY_SEAL","feel":"TOY_SEAL_FEEL","stiff":260.0,"damp":4.4,"pitch":2,
		"reach":98.0,"pinch":0.19,"sound":"seal","buzz":23,"strength":0.72},
	{"name":"TOY_CLOUD","feel":"TOY_CLOUD_FEEL","stiff":120.0,"damp":7.5,"pitch":12,
		"reach":108.0,"pinch":0.57,"sound":"cloud","buzz":18,"strength":0.18},
	{"name":"TOY_FROG","feel":"TOY_FROG_FEEL","stiff":170.0,"damp":3.4,"pitch":-8,
		"reach":74.0,"pinch":0.3,"sound":"frog","buzz":21,"strength":0.49},
	{"name":"TOY_DUMPLING","feel":"TOY_DUMPLING_FEEL","stiff":210.0,"damp":5.2,"pitch":-2,
		"reach":85.0,"pinch":0.4,"sound":"dumpling","buzz":29,"strength":0.56},
	{"name":"TOY_PUDDING","feel":"TOY_PUDDING_FEEL","stiff":155.0,"damp":2.9,"pitch":7,
		"reach":89.0,"pinch":0.34,"sound":"pudding","buzz":27,"strength":0.44},
	{"name":"TOY_BUNNY","feel":"TOY_BUNNY_FEEL","stiff":285.0,"damp":5.4,"pitch":8,
		"reach":68.0,"pinch":0.31,"sound":"bunny","buzz":15,"strength":0.41},
	{"name":"TOY_TANGERINE","feel":"TOY_TANGERINE_FEEL","stiff":275.0,"damp":4.8,"pitch":3,
		"reach":76.0,"pinch":0.26,"sound":"tangerine","buzz":17,"strength":0.69},
	{"name":"TOY_WHALE","feel":"TOY_WHALE_FEEL","stiff":135.0,"damp":3.3,"pitch":-7,
		"reach":106.0,"pinch":0.42,"sound":"whale","buzz":35,"strength":0.53},
	{"name":"TOY_STAR","feel":"TOY_STAR_FEEL","stiff":180.0,"damp":3.1,"pitch":11,
		"reach":65.0,"pinch":0.55,"sound":"star","buzz":13,"strength":0.46},
	{"name":"TOY_BEAR","feel":"TOY_BEAR_FEEL","stiff":145.0,"damp":8.2,"pitch":-4,
		"reach":103.0,"pinch":0.5,"sound":"bear","buzz":30,"strength":0.27},
	{"name":"TOY_MACARON","feel":"TOY_MACARON_FEEL","stiff":305.0,"damp":7.2,"pitch":6,
		"reach":83.0,"pinch":0.25,"sound":"macaron","buzz":20,"strength":0.59},
	{"name":"TOY_PENGUIN","feel":"TOY_PENGUIN_FEEL","stiff":250.0,"damp":3.8,"pitch":1,
		"reach":91.0,"pinch":0.22,"sound":"penguin","buzz":22,"strength":0.62},
	{"name":"TOY_GIMBAP","feel":"TOY_GIMBAP_FEEL","stiff":230.0,"damp":6.2,"pitch":-6,
		"reach":81.0,"pinch":0.45,"sound":"gimbap","buzz":26,"strength":0.57}]
# 한 판의 볼 수와 별개인 수집 순서. 아직 없는 것부터 나온다.
const ORDER := [0,2,5,1,9,7,4,6,10,12,13,14,15,16,17,18,19,3,8,11]
const SHEETS := ["res://art/arcade/squish1.png","res://art/arcade/squish2.png","res://art/arcade/squish3.png"]
# 앞 두 장은 여섯 칸씩, 셋째 장은 여덟 칸이다. 저장 번호는 그대로 둔다.
const FIRST_ID := [0,6,12]
static var boxes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/arcade/boxes.json"))

# 그리는 동안 놓이지 않게 붙잡아 두고, 오락실을 나갈 때 비운다.
static var sheets := {}

static func sheet_index(index: int) -> int:
	return FIRST_ID.bsearch(index,false)-1

static func sheet(index: int) -> Texture2D:
	var path: String = SHEETS[sheet_index(index)]
	if not sheets.has(path):
		sheets[path] = load(path)
	return sheets[path]

static func box(index: int) -> Rect2:
	var page := sheet_index(index)
	return area("squish%d"%(page+1),index-FIRST_ID[page])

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
