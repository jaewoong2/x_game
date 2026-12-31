extends RefCounted

const SHEET = preload("res://art/rewards.png")

static func cut(rect: Rect2) -> AtlasTexture:
	var art := AtlasTexture.new()
	art.atlas = SHEET
	art.region = rect
	art.filter_clip = true
	return art

static func rabbit() -> AtlasTexture:
	return cut(Rect2(39,51,800,800))

static func crown() -> AtlasTexture:
	return cut(Rect2(944,72,768,768))
