extends SceneTree

# ./scripts/run-godot.command --headless --script "$PWD/scripts/pose-regions.gd"
# 3열 2행으로 그린 원화에서 투명 여백을 뺀 좌표를 기록한다. 원본 PNG는 바꾸지 않는다.
const FOLDER := "res://art/poses/"
const SHEETS := ["office", "penguin", "rice", "gimbap", "props", "mochi", "baseball", "baseball_props"]

func _initialize():
	var boxes := {}
	for name in SHEETS:
		var source: String = FOLDER+name+".png"
		if not FileAccess.file_exists(source):
			continue
		var sheet := Image.load_from_file(ProjectSettings.globalize_path(source))
		sheet.convert(Image.FORMAT_RGBA8)
		var size := sheet.get_size()/Vector2i(3,2)
		var rects := []
		for i in 6:
			var cell := Rect2i(Vector2i(i%3,i/3)*size, size)
			var bounds := ink(sheet,cell)
			if not bounds.has_area():
				printerr("빈 칸 ",name," ",i)
				quit(1)
				return
			if bounds.position.x<=cell.position.x or bounds.end.x>=cell.end.x or bounds.position.y<=cell.position.y or bounds.end.y>=cell.end.y:
				printerr("칸 경계를 확인하세요 ",name," ",i)
			rects.append([bounds.position.x,bounds.position.y,bounds.size.x,bounds.size.y])
		print(name," ",rects)
		boxes[name] = rects
	var dest := FileAccess.open(FOLDER+"boxes.json",FileAccess.WRITE)
	dest.store_string(JSON.stringify(boxes," ")+"\n")
	quit()

func ink(sheet: Image, cell: Rect2i) -> Rect2i:
	var low := cell.end
	var high := cell.position-Vector2i.ONE
	for y in range(cell.position.y,cell.end.y):
		for x in range(cell.position.x,cell.end.x):
			if sheet.get_pixel(x,y).a>0.3:
				low = low.min(Vector2i(x,y))
				high = high.max(Vector2i(x,y))
	return Rect2i(low,high-low+Vector2i.ONE)
