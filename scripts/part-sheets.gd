extends SceneTree
# 손그림으로 바꿀 부품을 방송별 1536×1024 시트에 배치한다. 칸 위치는 assets/hand/layout.json에 남긴다.
# 실행: ./scripts/run-godot.command --headless --script "$PWD/scripts/part-sheets.gd" -- 출력폴더
const SHEETS := {
	1:["chair","desk","mug","head","head_sleep","tv"],
	2:["plate","leaf","bunny"],
	3:["penguin","penguin_clap","arm","ice","feet"],
	4:["conveyor","wheel","log","roll","knife","machine"]}
func _initialize():
	var out: String = OS.get_cmdline_user_args()[0]
	var layout := {}
	for ch in SHEETS:
		var sheet := Image.create(1536,1024,false,Image.FORMAT_RGBA8)
		sheet.fill(Color(0,0,0,0))
		var cells := {}
		for i in SHEETS[ch].size():
			var img: Image = load("res://art/parts/%s.svg"%SHEETS[ch][i]).get_image()
			img.clear_mipmaps()
			img.convert(Image.FORMAT_RGBA8)
			var k := minf(452.0/img.get_width(),452.0/img.get_height())
			img.resize(roundi(img.get_width()*k),roundi(img.get_height()*k),Image.INTERPOLATE_LANCZOS)
			var at := Vector2i(i%3*512+256,i/3*512+256)-img.get_size()/2
			sheet.blend_rect(img,Rect2i(Vector2i.ZERO,img.get_size()),at)
			cells[SHEETS[ch][i]] = [at.x,at.y,img.get_width(),img.get_height()]
		layout[str(ch)] = cells
		sheet.save_png("%s/sheet%d.png"%[out,ch])
	var file := FileAccess.open(ProjectSettings.globalize_path("res://")+"../assets/hand/layout.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(layout," ")+"\n")
	quit()
