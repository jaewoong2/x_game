extends SceneTree

# 무대가 직접 쓰는 원화 여섯 장, 각 칸의 기준점과 배경 네 장을 확인한다.
const Stage = preload("res://game/stage.gd")
const SHEETS := ["office","rice","penguin","gimbap","props","mochi","baseball","baseball_props"]
var checks := 0
var failed := 0

func check(ok: bool, label: String):
	checks += 1
	if not ok:
		failed += 1
		printerr("실패  ",label)

func _initialize():
	var stage := Stage.new()
	root.add_child(stage)
	var cast = stage.cast
	for name in SHEETS:
		check(cast.poses.has(name),name+" 원화 불러오기")
		if not cast.poses.has(name):
			continue
		var sheet = cast.poses[name]
		var rect := Rect2(Vector2.ZERO,sheet.tex.get_size())
		check(sheet.boxes.size()==6 and sheet.feet.size()==6,name+" 원화와 기준점 개수")
		var prev: Array[Rect2] = []
		for i in mini(sheet.boxes.size(),sheet.feet.size()):
			var b = sheet.boxes[i]
			var f = sheet.feet[i]
			var box := Rect2(b[0],b[1],b[2],b[3])
			var ok: bool = box.has_area() and rect.encloses(box) and f[2]>0 and box.grow(1).has_point(Vector2(f[0],f[1]))
			for other in prev:
				if box.intersects(other):
					ok = false
			check(ok,"%s %d번 칸의 크기, 기준점과 인접 칸 경계"%[name,i])
			prev.append(box)
	for i in range(1,5):
		cast.use(i)
		check(cast.scenery != null and cast.lines.has(str(i)),"%d번 무대 배경과 기준선"%i)
	stage.free()
	print("그림 검사 %d개 중 %d개 실패"%[checks,failed])
	quit(1 if failed else 0)
