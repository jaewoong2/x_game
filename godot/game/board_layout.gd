extends RefCounted

static func place(board: Control, size: Vector2) -> void:
	var area := Rect2(Vector2.ZERO,size)
	if OS.has_feature("mobile"):
		var pixels := Vector2(DisplayServer.window_get_size())
		var safe := Rect2(DisplayServer.get_display_safe_area())
		if pixels.x > 0 and safe.has_area():
			area = area.intersection(Rect2(safe.position*size/pixels,safe.size*size/pixels))
	var scale_by := minf(area.size.x/420,area.size.y/760)
	if scale_by <= 0:
		return
	board.scale = Vector2.ONE*scale_by
	board.size = Vector2(420,minf(940,area.size.y/scale_by))
	board.position = area.get_center() - board.size*scale_by/2
