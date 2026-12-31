extends SceneTree
# 투명 배경의 손그림 시트에서 부품별 영역을 찾아 godot/art/hand/regions.json에 적는다. 시트는 수정하지 않는다.
# 각 부품의 알파 경계를 벡터 부품의 윤곽 상자에 맞추므로 그림이 칸 안에서 조금 어긋나도 회전축이 유지된다.
# 실행: ./scripts/run-godot.command --headless --script "$PWD/scripts/part-regions.gd"
func _initialize():
	var layout = JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://")+"../assets/hand/layout.json"))
	var regions := {}
	for ch in layout:
		var path := "res://art/hand/sheet%s.png"%ch
		if not FileAccess.file_exists(path):
			continue
		var sheet := Image.load_from_file(ProjectSettings.globalize_path(path))
		sheet.convert(Image.FORMAT_RGBA8)
		var k := Vector2(sheet.get_width()/1536.0,sheet.get_height()/1024.0)
		for name in layout[ch]:
			# 저장된 좌표로 칸을 찾는다. JSON의 이름 순서는 시트의 칸 순서와 다르다.
			var spot: Array = layout[ch][name]
			var slot := Vector2(floorf(spot[0]/512.0),floorf(spot[1]/512.0))
			var cell := Rect2i(Vector2i(slot*512*k),Vector2i(Vector2(512,512)*k))
			var from := solid(sheet.get_region(cell))
			var guide: Image = load("res://art/parts/%s.svg"%name).get_image()
			guide.clear_mipmaps()
			guide.convert(Image.FORMAT_RGBA8)
			var to := solid(guide)
			if from.size.x < 8 or from.size.y < 8:
				printerr("빈 칸  %s/%s"%[ch,name])
				continue
			var zoom := Vector2(from.size)/Vector2(to.size)
			var at := Vector2(cell.position+from.position)-Vector2(to.position)*zoom
			var span := Vector2(guide.get_size())*zoom
			regions[name] = [int(ch),snappedf(at.x,0.01),snappedf(at.y,0.01),snappedf(span.x,0.01),snappedf(span.y,0.01)]
			var edge := from.position.x < 2 or from.position.y < 2 or from.end.x > cell.size.x-2 or from.end.y > cell.size.y-2
			print("%s/%s  비율 차이 %+.0f%%%s"%[ch,name,(zoom.x/zoom.y-1)*100,"  칸 경계에 닿음" if edge else ""])
	var file := FileAccess.open("res://art/hand/regions.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(regions," ")+"\n")
	quit()

func solid(img: Image) -> Rect2i:
	var low := img.get_size()
	var high := Vector2i(-1,-1)
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x,y).a > 0.3:
				low = low.min(Vector2i(x,y))
				high = high.max(Vector2i(x,y))
	return Rect2i(low,high-low+Vector2i.ONE) if high.x >= 0 else Rect2i()
