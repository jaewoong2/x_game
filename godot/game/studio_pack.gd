extends Node

# 제작실 한 방의 설치와 복구. 서버 응답과 별도로 지정한 목록 해시를 신뢰한다.
const Content = preload("res://game/show_content.gd")
const Round = preload("res://game/round.gd")
const ROOMS := ["studio-bleep","studio-caption","studio-cutin","studio-remix"]
const LIMITS := {"ctex":4194304, "ogg":2097152}
signal completed(ok: bool)
var http: HTTPRequest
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

func fetch(url: String, path: String, limit: int) -> bool:
	http = HTTPRequest.new()
	http.timeout = 10.0
	http.max_redirects = 0
	http.accept_gzip = false
	http.body_size_limit = limit
	http.download_file = path
	add_child(http)
	requests += 1
	var ok := false
	http.request_completed.connect(on_response)
	if http.request(url)==OK:
		ok = await completed
	http.queue_free()
	http = null
	return ok

func on_response(result: int, status: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	completed.emit(result==HTTPRequest.RESULT_SUCCESS and status==200)

func cancel() -> void:
	if busy and http:
		canceled = true
		http.cancel_request()
		completed.emit(false)

func progress() -> int:
	return downloaded + (http.get_downloaded_bytes() if http else 0)

func obtain(base: String, root: String, pin: String, extension: String, size: int) -> String:
	var name := pin+"."+extension
	var path := root.path_join(name)
	if matches(path,pin,size):
		return path
	if base.is_empty():
		reason = "오프라인 캐시 누락 또는 손상"
		return ""
	var tmp := path+".part"
	if FileAccess.file_exists(tmp):
		DirAccess.remove_absolute(tmp)
	var received := await fetch(base+"/"+name,tmp,size if size>0 else MAX_MANIFEST)
	if not received or not matches(tmp,pin,size) or DirAccess.rename_absolute(tmp,path)!=OK:
		DirAccess.remove_absolute(tmp)
		reason = "파일 검증 또는 저장 실패" if received else "다운로드 실패"
		return ""
	downloaded += size
	return path

func install(base: String, root: String, pin: String, previous_pin := "") -> Dictionary:
	if busy:
		return {}
	busy = true
	requests = 0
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
			reason = error+" → 이전 설치본 사용"
		else:
			reason = error+" / 이전 설치본 "+reason
	busy = false
	return files

func resolve(base: String, root: String, pin: String) -> Dictionary:
	var local := base.begins_with("http://127.0.0.1:") and base.trim_prefix("http://127.0.0.1:").is_valid_int()
	var pinned := not local_files.is_empty() if room_id()=="lite" else digest(pin)
	if sources.is_empty() or not pinned or not (base.is_empty() or local or base.begins_with("https://")):
		reason = "배포 설정 오류"
		return {}
	if DirAccess.make_dir_recursive_absolute(root)!=OK:
		reason = "저장 공간을 열 수 없음"
		return {}
	var entries := local_files
	if entries.is_empty():
		var index := await obtain(base,root,pin,"json",0)
		if index.is_empty():
			return {}
		entries = read_manifest(index)
	if entries.is_empty():
		return {}
	var paths := {}
	for name in sources:
		var entry: Dictionary = entries[name]
		var file := await obtain(base,root,entry.sha256,name.get_extension(),int(entry.bytes))
		if file.is_empty():
			return {}
		paths[name] = file
	return verify(paths)

func read_manifest(index: String) -> Dictionary:
	var spec = JSON.parse_string(FileAccess.get_file_as_string(index))
	var platform := "etc2" if OS.has_feature("mobile") else "s3tc"
	if not (spec is Dictionary and spec.get("schema")==1 and spec.get("show_id")==room_id() and spec.get("format")==platform and spec.get("files") is Dictionary):
		reason = "호환되지 않는 배포 목록"
		return {}
	if spec.get("chart")!=FileAccess.get_sha256(Content.chart(track)) or spec.get("tune")!=FileAccess.get_sha256(Content.tune(track)):
		reason = "내장 박자표와 버전 불일치"
		return {}
	if spec.get("solo_tune")!=FileAccess.get_sha256(Content.tune(track,true)):
		reason = "내장 연속 방송 음높이 표와 버전 불일치"
		return {}
	return spec.files if valid_entries(spec.files) else {}

func valid_entries(entries: Dictionary) -> bool:
	if entries.size()!=sources.size() or not entries.has_all(sources.keys()):
		reason = "허용된 파일 목록과 불일치"
		return false
	for name in sources:
		var item = entries[name]
		if not (item is Dictionary and digest(item.get("sha256")) and typeof(item.get("bytes")) in [TYPE_FLOAT,TYPE_INT] and item.bytes>0 and item.bytes<=LIMITS[name.get_extension()] and item.bytes==int(item.bytes)):
			reason = "잘못된 파일 크기 또는 해시"
			return false
	return true

# 홈에서만 캐시를 조사한다. 다이얼을 돌려도 네트워크 요청은 생기지 않는다.
func inspect_cache(root: String, room: Dictionary) -> Dictionary:
	var paths := {}
	var remaining := 0
	if room_id()=="lite" and local_files.is_empty():
		return {"bytes":0,"paths":{}}
	for name in sources:
		var entry: Dictionary = room.files[name]
		var path := root.path_join(entry.sha256+"."+name.get_extension())
		if matches(path,entry.sha256,int(entry.bytes)):
			paths[name] = path
		else:
			remaining += int(entry.bytes)
	if not local_files.is_empty():
		return {"bytes":remaining,"paths":verify(paths) if remaining==0 else {}}
	var index := root.path_join(room.pin+".json")
	if remaining==0 and matches(index,room.pin,0) and read_manifest(index)==room.files:
		return {"bytes":0,"paths":verify(paths)}
	return {"bytes":remaining,"paths":{}}

func verify(paths: Dictionary) -> Dictionary:
	# 마지막 파일까지 검사한 다음에만 한 묶음으로 돌려준다.
	for name in sources:
		if not name.ends_with(".ctex"):
			continue
		var texture := CompressedTexture2D.new()
		var size := Vector2(1536,1024)
		if name.begins_with("set"):
			size = Vector2(941,1672)
		elif name=="rabbit_cues.ctex":
			size = Vector2(2172,724)
		elif name in ["desk.ctex","diner.ctex"]:
			size = Vector2(1024,1792)
		if texture.load(paths[name])!=OK or texture.get_size()!=size:
			reason = "무대 그림 형식 불일치"
			return {}
	if arcade_id:
		var charts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://sound/arcade/charts.json"))
		var audio := AudioStreamOggVorbis.load_from_file(paths[arcade_id+".ogg"])
		# 왁뿌볼은 채보가 끝난 뒤에 잔향이 이어진다.
		if not audio or audio.get_length()*1000+2<charts[arcade_id].end:
			reason = "오락실 음원 길이 부족"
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
		if id!=Content.Track.REMIX and not valid_song(paths[Content.song(id,true).get_file()],chart,Content.tune(id,true),true):
			return {}
	return paths

func valid_song(path: String, chart: Dictionary, pitches: String, solo: bool, row := -1) -> bool:
	var stream := AudioStreamOggVorbis.load_from_file(path)
	var play := Round.new(chart,false,-1,false,solo)
	var tune: Array = JSON.parse_string(FileAccess.get_file_as_string(pitches))
	if row>=0:
		tune = tune[row]
	if not stream or absf(stream.get_length()*1000-play.end)>=2 or tune.size()!=play.total:
		reason = "음원 길이 또는 응답 수 불일치"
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
