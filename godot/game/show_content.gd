extends RefCounted

# 방송별로 분리 가능한 내장 파일. 공통 UI, 푸딩 무대, 타격음은 항상 앱에 둔다.
const Catalog = preload("res://game/show_catalog.gd")
const Track = Catalog.Track
const GUESTS := ["office", "penguin", "mochi"]
const POSES := [[], ["office","props"], ["rice","mochi"], ["penguin"], ["gimbap","props"]]
const EARS := "res://art/rabbit_cues.png"

static func song(track: int, continuous := false) -> String:
	if continuous and track < Catalog.REGULAR:
		return "res://sound/show%d_solo.ogg" % track
	return "res://sound/show%d.ogg" % track

static func chart(track: int) -> String:
	if track < Catalog.REGULAR:
		return "res://game/shows.json"
	if track == Track.REMIX:
		return "res://game/remix.json"
	return "res://game/%s.json" % Catalog.DESK_FILES[Catalog.desk_index(track)]

static func tune(track: int, continuous := false) -> String:
	if continuous and track < Catalog.REGULAR:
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
		# 자막실도 버튼 그림에 있는 PD의 손을 쓴다.
		if track in [Track.BLEEP,Track.CAPTION,Track.STUDIO_REMIX]:
			files[pose("buzzer")] = true
		if track in [Track.CAPTION,Track.STUDIO_REMIX]:
			files[pose("keycaps")] = true
		if track in [Track.CUTIN,Track.STUDIO_REMIX]:
			files[pose("lever")] = true
	elif track != Track.PUDDING:
		files[room(track)] = true
		for name in POSES[track]:
			files[pose(name)] = true
		if track == Track.MOCHI:
			files[EARS] = true
	return files

# 홈은 같은 밴드의 직전 한 편까지 유지한다. 본방·밴드 전환 때 이전 묶음을 놓는다.
var current := -1
var previous := -1
var textures := {}
var installed := {}  # 검증한 내장 경로 → 캐시 경로. 일반 실행에서는 비어 있다.
var pending := {}
var next_preview := -1

func prepare(track: int, live: bool, rotating: bool) -> void:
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
func prefetch(track: int) -> void:
	next_preview = track
	for path in images(track):
		if textures.has(path):
			continue
		if pending.has(path) or ResourceLoader.load_threaded_request(installed.get(path,path)) == OK:
			pending[path] = true

func collect(path: String, keep: bool) -> void:
	var texture := ResourceLoader.load_threaded_get(installed.get(path,path))
	pending.erase(path)
	if keep and texture:
		textures[path] = texture

func poll(exiting := false) -> void:
	for path in pending.keys():
		if exiting or ResourceLoader.load_threaded_get_status(installed.get(path,path)) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			collect(path,not exiting and pending[path])
