extends Node

# 제작실 한 방의 설치와 복구. 서버 응답과 별도로 지정한 목록 해시를 신뢰한다.
const Content = preload("res://game/show_content.gd")
const Round = preload("res://game/round.gd")
const ROOMS := ["studio-bleep","studio-caption","studio-cutin","studio-edit","studio-camera","studio-remix"]   # 다이얼 순서
const LIMITS := {"ctex":4194304, "ogg":2097152}
# 목록은 먼저 확인하고, 본문은 독립된 요청 세 개까지만 동시에 쓴다.
const MAX_REQUESTS := 3
signal completed(http: HTTPRequest, ok: bool)
var active: Dictionary[HTTPRequest, Dictionary] = {}
var peak_requests := 0
var reading_art := false
var cache_worker := Thread.new()
var pending_art: Array[String] = []
var ready_art := {}
var track: int
var sources: Dictionary
var downloaded := 0
var canceled := false
const MAX_MANIFEST := 4096
var busy := false
var reason := ""
var requests := 0
var active_pin := ""
var edition := ""
var edition_chart := {}
var arcade_id := ""
var series := false
var local_files := {}

func _init(id := Content.Track.BLEEP) -> void:
	track = id
	sources = Content.studio_files(track)

func room_id() -> String:
	if arcade_id or track<Content.Catalog.CHANNELS or edition:
		return "lite"
	return ROOMS[Content.Catalog.desk_index(track)]

# 정규 방송과 도전 편성은 앱에 고정된 파일 목록에서 필요한 항목만 고른다.
func configure_lite(catalog: Dictionary, audio: String, chart: Dictionary, marathon: bool) -> void:
	edition = audio
	edition_chart = chart
	series = marathon
	sources = Content.lite_files(track,edition,series)
	select_files(catalog)

func configure_arcade(catalog: Dictionary, id: String) -> void:
	arcade_id = id
	sources = Content.arcade_files(id)
	select_files(catalog)

func select_files(catalog: Dictionary) -> void:
	var platform := "etc2" if OS.has_feature("mobile") else "s3tc"
	# 오락실은 플랫폼별 압축 텍스처를 쓰지 않는다. 두 목록에 같은 파일을 넣는다.
	var compatible: bool = catalog.format in ["s3tc","etc2"] if arcade_id else catalog.format==platform
	if not compatible or not catalog.files.has_all(sources.keys()):
		return
	for name in sources:
		local_files[name] = catalog.files[name]
	if not valid_entries(local_files):
		local_files.clear()

static func digest(value: Variant) -> bool:
	return value is String and value.length()==64 and value.is_valid_hex_number(false) and value==value.to_lower()

static func matches(path: String, pin: String, size: int) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var file := FileAccess.open(path,FileAccess.READ)
	if not file:
		return false
	var length := file.get_length()
	var valid := length==size if size>0 else length>0 and length<=MAX_MANIFEST
	return valid and FileAccess.get_sha256(path)==pin

func start_file(base: String, job: Dictionary) -> bool:
	var http := HTTPRequest.new()
	http.timeout = 10.0
	http.max_redirects = 0
	http.accept_gzip = false
	http.body_size_limit = job.size if job.size>0 else MAX_MANIFEST
	http.download_file = job.path+".part"
	add_child(http)
	active[http] = job
	peak_requests = maxi(peak_requests,active.size())
	requests += 1
	http.request_completed.connect(on_response.bind(http))
	return http.request(base+"/"+job.path.get_file())==OK

func on_response(result: int, status: int, _headers: PackedStringArray, _body: PackedByteArray, http: HTTPRequest) -> void:
	if active.has(http):
		completed.emit(http,result==HTTPRequest.RESULT_SUCCESS and status==200)

func cancel() -> void:
	if busy or reading_art:
		canceled = true
		if not active.is_empty():
			completed.emit(null,false)

func discard_requests() -> void:
	for http in active.keys():
		var job: Dictionary = active[http]
		active.erase(http)
		http.cancel_request()
		http.queue_free()
		DirAccess.remove_absolute(job.path+".part")

func _exit_tree() -> void:
	discard_requests()
	if cache_worker.is_started():
		cache_worker.wait_to_finish()
	# 앱 종료 시에도 시작한 로드마다 결과를 한 번씩 회수한다.
	for path in pending_art:
		ResourceLoader.load_threaded_get(path)
	pending_art.clear()

func progress() -> int:
	var total := downloaded
	for http in active:
		total += http.get_downloaded_bytes()
	return total

# 같은 해시와 확장자를 가리키는 항목은 하나의 임시 파일만 쓴다.
func obtain(base: String, root: String, entries: Dictionary) -> Dictionary:
	var paths := {}
	var pending := {}
	for name in entries:
		var entry: Dictionary = entries[name]
		var path := root.path_join(entry.sha256+"."+name.get_extension())
		paths[name] = path
		if pending.has(path):
			if pending[path].size!=int(entry.bytes):
				reason = "conflicting file sizes"
				return {}
		elif not matches(path,entry.sha256,int(entry.bytes)):
			if base.is_empty():
				reason = "offline cache missing or damaged"
				return {}
			pending[path] = {"path":path,"pin":entry.sha256,"size":int(entry.bytes)}
	var jobs := pending.values()
	var next := 0
	while next<jobs.size() or not active.is_empty():
		while next<jobs.size() and active.size()<MAX_REQUESTS:
			if not start_file(base,jobs[next]):
				discard_requests()
				reason = "download failed"
				return {}
			next += 1
		var response: Array = await completed
		if not response[1]:
			discard_requests()
			reason = "download failed"
			return {}
		var http: HTTPRequest = response[0]
		var job: Dictionary = active[http]
		var tmp: String = job.path+".part"
		if not matches(tmp,job.pin,job.size) or DirAccess.rename_absolute(tmp,job.path)!=OK:
			discard_requests()
			reason = "file failed verification or could not be saved"
			return {}
		downloaded += job.size
		active.erase(http)
		http.queue_free()
	return paths

func install(base: String, root: String, pin: String, previous_pin := "") -> Dictionary:
	if busy:
		return {}
	busy = true
	requests = 0
	peak_requests = 0
	downloaded = 0
	canceled = false
	reason = ""
	active_pin = ""
	var files := await resolve(base,root,pin)
	if not files.is_empty():
		active_pin = pin
	elif not canceled and previous_pin!=pin and digest(previous_pin):
		# 호출자가 신뢰한 직전 버전만 허용한다. 복구 시에는 서버에 접속하지 않는다.
		var error := reason
		files = await resolve("",root,previous_pin)
		if not files.is_empty():
			active_pin = previous_pin
			reason = error+" -> using the previous install"
		else:
			reason = error+" / previous install: "+reason
	busy = false
	return files

func resolve(base: String, root: String, pin: String) -> Dictionary:
	var local := base.begins_with("http://127.0.0.1:") and base.trim_prefix("http://127.0.0.1:").is_valid_int()
	var pinned := not local_files.is_empty() if room_id()=="lite" else digest(pin)
	if sources.is_empty() or not pinned or not (base.is_empty() or local or base.begins_with("https://")):
		reason = "delivery settings are invalid"
		return {}
	if DirAccess.make_dir_recursive_absolute(root)!=OK:
		reason = "cannot open storage"
		return {}
	var entries := local_files
	if entries.is_empty():
		var index := await obtain(base,root,{"manifest.json":{"sha256":pin,"bytes":0}})
		if index.is_empty():
			return {}
		entries = read_manifest(index["manifest.json"])
	if entries.is_empty():
		return {}
	var paths := await obtain(base,root,entries)
	if paths.is_empty():
		return {}
	return await verify(paths)

func read_manifest(index: String) -> Dictionary:
	var spec = JSON.parse_string(FileAccess.get_file_as_string(index))
	var platform := "etc2" if OS.has_feature("mobile") else "s3tc"
	if not (spec is Dictionary and spec.get("schema")==1 and spec.get("show_id")==room_id() and spec.get("format")==platform and spec.get("files") is Dictionary):
		reason = "incompatible delivery manifest"
		return {}
	if spec.get("chart")!=FileAccess.get_sha256(Content.chart(track)) or spec.get("tune")!=FileAccess.get_sha256(Content.tune(track)):
		reason = "version differs from the bundled chart"
		return {}
	if spec.get("hard_tune")!=FileAccess.get_sha256("res://sound/tune_hard%d.json"%track):
		reason = "version differs from the bundled hard pitch table"
		return {}
	if spec.get("solo_tune")!=FileAccess.get_sha256(Content.tune(track,true)):
		reason = "version differs from the bundled marathon pitch table"
		return {}
	return spec.files if valid_entries(spec.files) else {}

func valid_entries(entries: Dictionary) -> bool:
	if entries.size()!=sources.size() or not entries.has_all(sources.keys()):
		reason = "file list is not allowed"
		return false
	for name in sources:
		var item = entries[name]
		if not (item is Dictionary and digest(item.get("sha256")) and typeof(item.get("bytes")) in [TYPE_FLOAT,TYPE_INT] and item.bytes>0 and item.bytes<=LIMITS[name.get_extension()] and item.bytes==int(item.bytes)):
			reason = "invalid file size or hash"
			return false
	return true

# 홈에서만 캐시를 조사한다. 다이얼을 돌려도 네트워크 요청은 생기지 않는다.
func scan_cache(root: String, room: Dictionary) -> Dictionary:
	if room_id()=="lite" and local_files.is_empty():
		return {"bytes":0,"paths":{}}
	return scan_files(root,room.files,sources.keys())

# 작업 스레드는 선택한 파일 목록만 읽고 화면이나 노드에 접근하지 않는다.
static func scan_files(root: String, entries: Dictionary, names: Array) -> Dictionary:
	var paths := {}
	var remaining := 0
	for name in names:
		var entry: Dictionary = entries[name]
		var path := root.path_join(entry.sha256+"."+name.get_extension())
		if matches(path,entry.sha256,int(entry.bytes)):
			paths[name] = path
		else:
			remaining += int(entry.bytes)
	return {"bytes":remaining,"paths":paths if remaining==0 else {}}

func missing_bytes(root: String, room: Dictionary) -> int:
	return scan_cache(root,room).bytes

func inspect_cache(root: String, room: Dictionary) -> Dictionary:
	var state: Dictionary
	if arcade_id and is_inside_tree() and not local_files.is_empty() and cache_worker.start(scan_files.bind(root,local_files,sources.keys()))==OK:
		reading_art = true
		await get_tree().process_frame
		while cache_worker.is_alive():
			await get_tree().process_frame
		state = cache_worker.wait_to_finish()
		reading_art = false
		if canceled:
			return {"bytes":0,"paths":{}}
	else:
		state = scan_cache(root,room)
	if state.paths.is_empty():
		return state
	if local_files.is_empty():
		var index := root.path_join(room.pin+".json")
		if not matches(index,room.pin,0) or read_manifest(index)!=room.files:
			return {"bytes":0,"paths":{}}
	return {"bytes":0,"paths":await verify(state.paths)}

# 해시까지 확인된 경로만 읽는다. 돌아온 그림은 무대가 같은 경로를 잡을 때까지 보유한다.
func read_arcade_art(paths: Dictionary) -> void:
	reading_art = true
	for name in paths:
		var path: String = paths[name]
		if name.ends_with(".ctex") and path not in pending_art:
			if ResourceLoader.load_threaded_request(path)==OK:
				pending_art.append(path)
	while not pending_art.is_empty():
		await get_tree().process_frame
		for path in pending_art.duplicate():
			if ResourceLoader.load_threaded_get_status(path)!=ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				var art := ResourceLoader.load_threaded_get(path)
				pending_art.erase(path)
				if not canceled:
					ready_art[path] = art
	reading_art = false

func verify(paths: Dictionary) -> Dictionary:
	# 마지막 파일까지 검사한 다음에만 한 묶음으로 돌려준다.
	ready_art.clear()
	if arcade_id and is_inside_tree():
		await read_arcade_art(paths)
		if canceled:
			return {}
	for name in sources:
		if not name.ends_with(".ctex"):
			continue
		var path: String = paths[name]
		if not arcade_id or not is_inside_tree():
			ready_art[path] = load(path)
		var texture := ready_art.get(path) as Texture2D
		var size := Vector2(1536,1024)
		if name.begins_with("set"):
			size = Vector2(941,1672)
		elif name=="rabbit_cues.ctex":
			size = Vector2(2172,724)
		elif name=="squish3.ctex":
			size = Vector2(1774,887)
		elif name in ["desk.ctex","diner.ctex"]:
			size = Vector2(1024,1792)
		if not texture or texture.get_size()!=size:
			reason = "stage art has the wrong format"
			return {}
	if arcade_id=="claw":
		return paths  # 인형 두 시트만 공유하고 전용 곡은 내장한다.
	if arcade_id:
		var charts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://sound/arcade/charts.json"))
		var audio := AudioStreamOggVorbis.load_from_file(paths[arcade_id+".ogg"])
		# 왁뿌볼은 채보가 끝난 뒤에 잔향이 이어진다.
		if not audio or audio.get_length()*1000+2<charts[arcade_id].end:
			reason = "arcade audio is too short"
			return {}
		return paths
	if edition:
		if not valid_song(paths["show%s.ogg"%edition],edition_chart,"res://sound/tune%s.json"%edition,true):
			return {}
		return paths
	for id in (range(1,Content.Catalog.REGULAR) if series else [track]):
		var chart = JSON.parse_string(FileAccess.get_file_as_string(Content.chart(id)))
		var regular: bool = id<Content.Catalog.REGULAR
		if regular:
			chart = chart[id]
		if not valid_song(paths[Content.song(id).get_file()],chart,Content.tune(id),false,id if regular else -1):
			return {}
		if not valid_song(paths[Content.song(id,true).get_file()],chart,Content.tune(id,true),true):
			return {}
		if id>=Content.Catalog.CHANNELS:
			var editions: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/editions.json"))
			chart.patterns = editions.hard[id].patterns
			if not valid_song(paths["show_hard%d.ogg"%id],chart,"res://sound/tune_hard%d.json"%id,true):
				return {}
	return paths

func valid_song(path: String, chart: Dictionary, pitches: String, solo: bool, row := -1) -> bool:
	var stream := AudioStreamOggVorbis.load_from_file(path)
	var play := Round.new(chart,false,-1,false,solo)
	var tune: Array = JSON.parse_string(FileAccess.get_file_as_string(pitches))
	if row>=0:
		tune = tune[row]
	if not stream or absf(stream.get_length()*1000-play.end)>=2 or tune.size()!=play.total:
		reason = "audio length or response count differs"
		return false
	return true

# 게임 시작 전 또는 미설치 방송의 안내 화면에서만 연결한다.
func attach(game: BroadcastGame, files: Dictionary) -> bool:
	if sources.is_empty() or not files.has_all(sources.keys()):
		return false
	if arcade_id:
		var arcade = game.arcade
		if game.mode!="arcade" or not arcade.in_menu() or arcade.GAMES[arcade.pick].id!=arcade_id:
			return false
		for name in sources:
			arcade.installed[sources[name]] = files[name]
		return true
	if edition:
		if game.mode!="editions" or game.editions.track!=track or game.editions.audio!=edition:
			return false
	elif game.is_inside_tree() and (game.mode!="home" or game.picked()!=track or game.stage.play!=null):
		return false
	var art: Dictionary = game.stage.cast.content.installed
	for name in sources:
		if art.has(sources[name]) and art[sources[name]]!=files[name]:
			return false
	for name in sources:
		if name.ends_with(".ctex"):
			art[sources[name]] = files[name]
		else:
			game.sound.installed_songs[sources[name]] = files[name]
	return true

# 기기에서 첫 제작실을 열 때 한 번만 실행한다. 현재와 직전 목록의 파일은 보존한다.
static func maintain_cache(root: String, rooms: Dictionary) -> void:
	var keep := {}
	for room in rooms.values():
		if room.has("pin"):
			keep[room.pin+".json"] = true
		for name in room.files:
			keep[room.files[name].sha256+"."+name.get_extension()] = true
	var current := keep.keys()
	current.sort()
	if current.is_empty() or DirAccess.make_dir_recursive_absolute(root)!=OK:
		return
	var marker := root.path_join("revisions.json")
	var last := {}
	if FileAccess.file_exists(marker):
		var parsed := JSON.new()
		if parsed.parse(FileAccess.get_file_as_string(marker))==OK and parsed.data is Dictionary:
			last = parsed.data
	var previous: Array = last.get("current",[]) if last.get("current") is Array else []
	var older: Array = last.get("previous",[]) if last.get("previous") is Array else []
	var changed := previous!=current
	if not changed:
		previous = older
	for name in previous:
		if name is String:
			keep[name] = true
	# 목록에 기록했던 해시 파일과 중단된 다운로드만 지운다.
	for file in DirAccess.get_files_at(root):
		var name := file.trim_suffix(".part")
		if name.get_extension() not in ["ctex","ogg","json"] or not digest(name.get_basename()):
			continue
		if file!=name or (not keep.has(file) and older.has(file)):
			DirAccess.remove_absolute(root.path_join(file))
	if not changed:
		return
	var tmp := marker+".tmp"
	var out := FileAccess.open(tmp,FileAccess.WRITE)
	if out:
		var saved := out.store_string(JSON.stringify({"current":current,"previous":previous}))
		out.close()
		if saved:
			DirAccess.rename_absolute(tmp,marker)
