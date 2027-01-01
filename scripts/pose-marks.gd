extends SceneTree
# 자세별 원화의 기준점(발이나 책상 밑변의 중심 x, 바닥 y)과 기준 폭을 godot/art/poses/feet.json에 적는다.
# 원화와 godot/art/poses/boxes.json을 바꾼 뒤 실행한다.
# 실행: ./scripts/run-godot.command --headless --script "$PWD/scripts/pose-marks.gd"
# 밑변으로 찾을 수 없는 기준점은 손으로 적는다. 떡메치기는 절구의 바닥 가운데, 통김밥과 선 조각은 단면의 아래 끝, 칼은 칼날의 가운데다.
const FIXED = {"gimbap":[[259.5,379],[661,438],[1170,325],[238,950],[759.5,780],[1272,779]],
	"props":[[269.5,395],[768.5,288],[1272,465],[263,757],[767.5,749],[1269.5,779]],
	"mochi":[[386,470],[867,470],[1384,470],[386,983],[867,983],[1411,983]],
	"rice":[[255.5,412],[758,433],[1267,368],[258.5,850],[766.5,856],[1257,978]]}
func _initialize():
	var boxes = JSON.parse_string(FileAccess.get_file_as_string("res://art/poses/boxes.json"))
	var feet := {}
	for name in boxes:
		if FIXED.has(name):
			feet[name] = FIXED[name].map(func(at): return [at[0],at[1],400])
			continue
		var img := Image.load_from_file(ProjectSettings.globalize_path("res://art/poses/%s.png"%name))
		img.convert(Image.FORMAT_RGBA8)
		feet[name] = []
		for i in boxes[name].size():
			var b: Array = boxes[name][i]
			# 뛰는 펭귄과 다리 드는 타자·투수는 발 높이가 달라 아래쪽을 넓게 본다.
			var share := 0.3 if name == "penguin" and i == 3 else (0.14 if name in ["baseball","baseball_props"] and i == 1 else 0.06)
			var low := 99999
			var high := 0
			for y in range(int(b[1]+b[3]*(1-share)),int(b[1]+b[3])):
				for x in range(int(b[0]),int(b[0]+b[2])):
					if img.get_pixel(x,y).a > 0.5:
						low = mini(low,x)
						high = maxi(high,x)
			# 책상은 폭까지 맞추고, 나머지는 원화의 크기 관계를 그대로 둔다.
			feet[name].append([(low+high)/2.0,b[1]+b[3],high-low if name == "office" else 400])
			print(name," ",i," ",feet[name][-1])
	var file := FileAccess.open("res://art/poses/feet.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(feet," ")+"\n")
	quit()
