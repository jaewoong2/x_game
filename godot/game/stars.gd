extends Control

const Palette = preload("res://game/palette.gd")

const Records = preload("res://game/records.gd")
var count := 0

static func accuracy(r: Dictionary) -> int:
	return roundi(100.0*r.exact/r.total) if r.total else 0

static func perfect(r: Dictionary) -> bool:
	return r.total > 0 and r.exact == r.total and r.rating == 100.0

func update_rating(rating: float) -> void:
	var earned := int(rating>=Records.NEXT)+int(rating>=Records.STICKER)+int(rating>=Records.ENDING)
	if count != earned:
		count = earned
		queue_redraw()

func _draw() -> void:
	var radius := minf(size.y/2,size.x/6)
	for j in 3:
		var center := Vector2(size.x*(j+0.5)/3,size.y/2)
		var points := PackedVector2Array()
		for i in 10:
			var angle := PI*i/5-PI/2
			points.append(center+Vector2.from_angle(angle)*radius*(1 if i%2==0 else 0.49))
		draw_colored_polygon(points,Color("ffce28") if j<count else Color("fff9e6"))
		points.append(points[0])
		draw_polyline(points,Palette.INK,1.7,true)
