extends SceneTree

# ./scripts/run-godot.command --headless --script ../scripts/pack-icons.gd
# 첫 시트 여섯 칸 뒤에 두 번째 시트 여섯 칸을 붙인다. 한 칸은 화면의 4배 해상도다.
func _initialize() -> void:
	var atlas := Image.create_empty(512, 384, false, Image.FORMAT_RGBA8)
	var sources: Array[Image] = [Image.load_from_file("../assets/poses/icons.png"), Image.load_from_file("../assets/poses/icons2.png")]
	for i in 12:
		var index := i % 6
		var cell := sources[i / 6].get_region(Rect2i(index % 3 * 512, index / 3 * 512, 512, 512))
		cell.convert(Image.FORMAT_RGBA8)
		cell.resize(128, 128, Image.INTERPOLATE_LANCZOS)
		atlas.blit_rect(cell, Rect2i(0,0,128,128), Vector2i(i % 4, i / 4) * 128)
	quit(atlas.save_png("res://art/tv/icons.png"))
