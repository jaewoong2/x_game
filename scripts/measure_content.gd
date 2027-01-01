extends SceneTree

# 내보내기 전 모바일 임포트 파일의 크기와 홈 탐색 중 캐시된 리소스 개수를 따로 잰다.
# ./scripts/run-godot.command --headless --script "$PWD/scripts/measure_content.gd"
const Catalog = preload("res://game/show_catalog.gd")
const Content = preload("res://game/show_content.gd")
const Records = preload("res://game/records.gd")
var sizes := {}
var excluded := []

func _initialize() -> void:
	run.call_deferred()

func scan(folder: String) -> bool:
	for sub in DirAccess.get_directories_at(folder):
		if not scan(folder.path_join(sub)):
			return false
	for file in DirAccess.get_files_at(folder):
		if not file.ends_with(".import"):
			continue
		var path := folder.path_join(file)
		var source := path.trim_prefix("res://").trim_suffix(".import")
		if excluded.any(func(pattern): return source.matchn(pattern.strip_edges())):
			continue
		var config := ConfigFile.new()
		if config.load(path) != OK:
			printerr("임포트 설정 오류 ", path)
			return false
		var key := "path.etc2" if config.has_section_key("remap","path.etc2") else "path"
		var target: String = config.get_value("remap",key,"")
		var data := FileAccess.open(target,FileAccess.READ) if target else null
		if not data or data.get_length() <= 0:
			printerr("모바일 임포트 파일 누락 ", path, " ", target)
			return false
		sizes[source] = data.get_length()
	return true

func total(paths: Array) -> int:
	var bytes := 0
	for path in paths:
		bytes += sizes[path]
	return bytes

func report() -> bool:
	var presets := ConfigFile.new()
	if presets.load("res://export_presets.cfg") != OK:
		return false
	for section in ["preset.0","preset.1"]:
		if presets.get_value(section,"export_filter","") != "all_resources":
			return false
		var filters: String = presets.get_value(section,"exclude_filter","")
		var patterns := Array(filters.split(",",false))
		if section == "preset.1" and excluded != patterns:
			return false
		excluded = patterns
	if not scan("res://art") or not scan("res://sound") or sizes.is_empty():
		return false
	var all := total(sizes.keys())
	print("모바일 임포트 합계 %d개 %d bytes (%.2f MiB)" % [sizes.size(),all,all/1048576.0])
	for pattern in ["art/*.png","art/*.svg","art/*.ttf","sound/*.wav","sound/show*.ogg","sound/arcade/*.ogg","sound/menu*.wav"]:
		var group := sizes.keys().filter(func(path): return path.match(pattern))
		var label: String = "WAV 중 메뉴" if pattern == "sound/menu*.wav" else pattern
		print("  %s  %d개  %.2f MiB" % [label,group.size(),total(group)/1048576.0])
	# 오락실에서도 필요한 그림은 내장한다. 같은 원화는 한 번만 센다.
	var regular := Content.images(Catalog.Track.REMIX)
	regular.erase(Content.pose("penguin"))
	var studio := {}
	var songs := []
	for id in range(1,Catalog.CHANNELS+Catalog.DESKS):
		songs.append(Content.song(id))
		if id < Catalog.REGULAR:
			songs.append(Content.song(id,true))
		elif id >= Catalog.CHANNELS:
			studio.merge(Content.studio_files(id))
	var later := regular.duplicate()
	for path in studio.values()+songs:
		later[path] = true
	var options := {"후속 음원만":songs,"제작실 전용":studio.values(),"푸딩 외 무대와 음원":later.keys()}
	for option in options:
		var files := []
		for path in options[option]:
			var source: String = path.trim_prefix("res://")
			if not sizes.has(source):
				printerr("후보 파일 누락 ",source)
				return false
			files.append(source)
		var move := total(files)
		print("%s  분리 %.2f MiB (%.1f%%)  잔여 %.2f MiB" % [option,move/1048576.0,100.0*move/all,(all-move)/1048576.0])
	return true

func snapshot(label: String) -> void:
	var cached := sizes.keys().filter(func(path): return ResourceLoader.has_cached("res://"+path))
	var png := cached.filter(func(path): return path.ends_with(".png"))
	var ogg := cached.filter(func(path): return path.ends_with(".ogg"))
	var memory := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)
	var usage := "  텍스처 %.2f MiB" % (memory/1048576.0) if memory > 0 else ""
	print("%s  캐시 PNG %d장  OGG %d곡%s" % [label,png.size(),ogg.size(),usage])

func run() -> void:
	if not report():
		printerr("두 프리셋과 임포트 파일을 확인하세요.")
		quit(1)
		return
	var game = load("res://main.tscn").instantiate()
	var temp := "user://measure-content-%d" % Time.get_ticks_usec()
	game.records = Records.new(temp+".cfg")
	game.motion_file = temp+".motion"
	game.sponsor.path = temp+".sponsor"
	root.add_child(game)
	game.set_process(false)
	game.motion_mode = 2
	game.apply_motion()
	for frame in 10:
		await process_frame
	snapshot("타이틀")
	for id in Catalog.CHANNELS+Catalog.DESKS:
		game.home(id)
		for frame in 10:
			await process_frame
		snapshot("홈 %d" % id)
	game.home(0)
	for frame in 10:
		await process_frame
	snapshot("푸딩 복귀")
	game.begin(true)
	await process_frame
	snapshot("푸딩 자동 보기 시작")
	game.sound.stop()
	game.queue_free()
	# 마지막 재생을 정리할 믹싱 주기를 기다린다.
	await create_timer(0.25).timeout
	quit()
