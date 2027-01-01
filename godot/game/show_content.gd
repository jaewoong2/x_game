extends RefCounted

# 방송별로 분리 가능한 내장 파일. 공통 UI, 푸딩 무대, 타격음은 항상 앱에 둔다.
const I18n = preload("res://game/i18n.gd")
const Catalog = preload("res://game/show_catalog.gd")
const Track = Catalog.Track
const GUESTS := ["baseball", "penguin", "mochi"]
const POSES := [[], ["baseball","baseball_props"], ["rice","mochi"], ["penguin","props"], ["gimbap","props"]]
const EARS := "res://art/rabbit_cues.png"

static func song(track: int, continuous := false, cherry := false) -> String:
	if cherry:
		return "res://sound/show0_cherry.ogg"
	if continuous:
		return "res://sound/show4_solo_94.ogg" if track == Track.GIMBAP else "res://sound/show%d_solo.ogg" % track
	return "res://sound/show%d.ogg" % track

static func chart(track: int) -> String:
	if track < Catalog.REGULAR:
		return "res://game/shows.json"
	if track == Track.REMIX:
		return "res://game/remix.json"
	return "res://game/%s.json" % Catalog.DESK_FILES[Catalog.desk_index(track)]

# 채보 파일에서 사람이 읽는 칸. 번역 키로 적혀 있고, 읽을 때 지금 언어로 바꾼다.
const TEXTS := ["title","short","help","cue","ending","touch","subtitle"]

static func read(path: String) -> Variant:
	return dress(JSON.parse_string(FileAccess.get_file_as_string(path)))

static func dress(data: Variant) -> Variant:
	if data is Array:
		for item in data:
			dress(item)
	elif data is Dictionary:
		for key in data:
			if data[key] is String and key in TEXTS:
				data[key] = I18n.t(data[key])
			elif data[key] is Array or data[key] is Dictionary:
				dress(data[key])
	return data

static func tune(track: int, continuous := false, cherry := false) -> String:
	if cherry:
		return "res://sound/tune0_cherry.json"
	if continuous:
		return "res://sound/tune%d_solo.json" % track
	if track < Catalog.REGULAR:
		return "res://sound/tune.json"
	if track == Track.REMIX:
		return "res://sound/tune_remix.json"
	return "res://sound/%s.json" % Catalog.DESK_TUNES[Catalog.desk_index(track)]

static func pose(name: String) -> String:
	return "res://art/poses/%s.png" % name

static func room(track: int) -> String:
	return "res://art/sets/set%d.png" % track

# 같은 경로는 한 번만 센다. 리믹스와 앙코르는 정규 무대를 함께 쓴다.
static func images(track: int) -> Dictionary:
	var files := {}
	if track == Track.REMIX:
		for id in Catalog.REGULAR:
			files.merge(images(id))
	elif track >= Catalog.CHANNELS:
		for name in GUESTS:
			files[pose(name)] = true
		files[pose("console")] = true
		# 자막실과 카메라실도 버튼 그림에 있는 PD의 손을 쓴다.
		if track in [Track.BLEEP,Track.CAPTION,Track.CAMERA,Track.STUDIO_REMIX]:
			files[pose("buzzer")] = true
		if track in [Track.CAPTION,Track.STUDIO_REMIX]:
			files[pose("keycaps")] = true
		if track in [Track.CUTIN,Track.STUDIO_REMIX]:
			files[pose("lever")] = true
		if track in [Track.EDIT,Track.STUDIO_REMIX]:
			files[pose("scissors")] = true
		if track in [Track.CAMERA,Track.STUDIO_REMIX]:
			files[pose("camera")] = true
	elif track != Track.PUDDING:
		files[room(track)] = true
		for name in POSES[track]:
			files[pose(name)] = true
		if track == Track.MOCHI:
			files[EARS] = true
	return files

# 오락실이 키캡과 펭귄을 쓰므로 별도 설치 대상에서 제외한다.
static func studio_files(track: int) -> Dictionary:
	var paths := {}
	if track not in Catalog.DESK_TRACKS:
		return paths
	var art := images(track)
	for name in ["console","buzzer","lever","scissors","camera"]:
		if art.has(pose(name)):
			paths[name+".ctex"] = pose(name)
	paths[song(track).get_file()] = song(track)
	paths[song(track,true).get_file()] = song(track,true)
	paths["show_hard%d.ogg"%track] = "res://sound/show_hard%d.ogg"%track
	return paths

# 키캡, 심야 방송국, 김밥펭귄은 내장한다. 리믹스는 말랑쇼와 버거 그림, 전용 음원만 받는다.
const DESK_ART := ["desk","squish1","squish2","squish3"]
const BURGER_ART := ["diner","burger"]

static func arcade_files(id: String) -> Dictionary:
	var paths := {}
	if id=="claw":
		for name in ["squish1","squish2"]:
			paths[name+".ctex"] = "res://art/arcade/%s.png"%name
		return paths
	if id not in ["wax","toy","burger","remix"]:
		return paths
	if id in ["wax","toy","remix"]:
		for name in DESK_ART:
			paths[name+".ctex"] = "res://art/arcade/%s.png"%name
	if id in ["burger","remix"]:
		for name in BURGER_ART:
			paths[name+".ctex"] = "res://art/arcade/%s.png"%name
	paths[id+".ogg"] = "res://sound/arcade/%s.ogg"%id
	return paths

# 경량판에서도 제작실 손님과 키캡은 내장한다.
static func lite_files(track: int, edition: String, series: bool) -> Dictionary:
	var paths := {}
	if series:
		for id in range(1,Catalog.REGULAR):
			paths.merge(lite_files(id,"",false))
		return paths
	for path in images(track):
		if path==pose("keycaps") or path.get_file().get_basename() in GUESTS:
			continue
		paths[path.get_file().get_basename()+".ctex"] = path
	if edition:
		var file := "show%s.ogg"%edition
		paths[file] = "res://sound/"+file
	elif track>Track.PUDDING:
		paths[song(track).get_file()] = song(track)
		paths[song(track,true).get_file()] = song(track,true)
	return paths

# 홈은 같은 밴드의 직전 한 편까지 유지한다. 본방·밴드 전환 때 이전 묶음을 놓는다.
var current := -1
var previous := -1
var textures := {}
var installed := {}  # 검증한 내장 경로 → 캐시 경로. 일반 실행에서는 비어 있다.
var pending := {}
var next_preview := -1
var hinted: Array[String] = []

func prepare(track: int, live: bool, rotating: bool) -> void:
	hinted.clear()  # 아래에서 실제 선택에 필요한 것만 남긴다.
	next_preview = -1
	var needed := images(track)
	if rotating:
		# 특집 미리보기에서 이미 본 무대는 다음 순환에도 다시 쓴다.
		var regular := images(Track.REMIX)
		for path in textures:
			if regular.has(path):
				needed[path] = true
	if live or rotating or track in [Track.REMIX,Track.STUDIO_REMIX]:
		current = -1
		previous = -1
	elif track != current:
		previous = current if (track < Catalog.CHANNELS) == (current < Catalog.CHANNELS) else -1
		current = track
	if previous >= 0:
		needed.merge(images(previous))
	for path in pending:
		pending[path] = false
	for path in needed:
		if pending.has(path):
			collect(path,true)
		if not textures.has(path):
			textures[path] = load(installed.get(path,path))
	for path in textures.keys():
		if not needed.has(path):
			textures.erase(path)

# 특집 TV의 다음 출연 순서는 정해져 있다. 선택이 바뀌면 늦게 온 결과는 버린다.
func prefetch(track: int, tentative := false) -> void:
	next_preview = track
	for path in images(track):
		if textures.has(path):
			continue
		if pending.has(path) or ResourceLoader.load_threaded_request(installed.get(path,path)) == OK:
			pending[path] = true
			if tentative:
				hinted.append(path)

# 탭이 취소된 경우 이번에 추가한 그림만 놓는다. 진행 중인 요청은 poll에서 회수한다.
func cancel_hint() -> void:
	if hinted.is_empty():
		return
	for path in hinted:
		if pending.has(path):
			pending[path] = false
		textures.erase(path)
	hinted.clear()
	next_preview = -1

func collect(path: String, keep: bool) -> void:
	var texture := ResourceLoader.load_threaded_get(installed.get(path,path))
	pending.erase(path)
	if keep and texture:
		textures[path] = texture

func poll(exiting := false) -> void:
	for path in pending.keys():
		if exiting or ResourceLoader.load_threaded_get_status(installed.get(path,path)) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			collect(path,not exiting and pending[path])
