extends Node

# 음향실 배포 시험. 서버 응답과 별도로 지정한 목록 해시를 신뢰한다.
const Content = preload("res://game/show_content.gd")
const Round = preload("res://game/round.gd")
const TRACK = Content.Track.BLEEP
const LIMITS := {"console.ctex":4194304, "buzzer.ctex":4194304, "show6.ogg":2097152}
const MAX_MANIFEST := 4096
var busy := false
var reason := ""
var requests := 0
var active_pin := ""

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
	var http := HTTPRequest.new()
	http.timeout = 10.0
	http.max_redirects = 0
	http.accept_gzip = false
	http.body_size_limit = limit
	http.download_file = path
	add_child(http)
	requests += 1
	var ok := false
	if http.request(url)==OK:
		var reply: Array = await http.request_completed
		ok = reply[0]==HTTPRequest.RESULT_SUCCESS and reply[1]==200
	http.queue_free()
	return ok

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
	return path

func install(base: String, root: String, pin: String, previous_pin := "") -> Dictionary:
	if busy:
		return {}
	busy = true
	requests = 0
	reason = ""
	active_pin = ""
	var files := await resolve(base,root,pin)
	if not files.is_empty():
		active_pin = pin
	elif previous_pin!=pin and digest(previous_pin):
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
	if not digest(pin) or not (base.is_empty() or local or base.begins_with("https://")):
		reason = "배포 설정 오류"
		return {}
	if DirAccess.make_dir_recursive_absolute(root)!=OK:
		reason = "저장 공간을 열 수 없음"
		return {}
	var index := await obtain(base,root,pin,"json",0)
	if index.is_empty():
		return {}
	var spec = JSON.parse_string(FileAccess.get_file_as_string(index))
	var platform := "etc2" if OS.has_feature("mobile") else "s3tc"
	if not (spec is Dictionary and spec.get("schema")==1 and spec.get("show_id")=="studio-bleep" and spec.get("format")==platform and spec.get("files") is Dictionary):
		reason = "호환되지 않는 배포 목록"
		return {}
	if spec.get("chart")!=FileAccess.get_sha256(Content.chart(TRACK)) or spec.get("tune")!=FileAccess.get_sha256(Content.tune(TRACK)):
		reason = "내장 박자표와 버전 불일치"
		return {}
	var entries: Dictionary = spec.files
	if entries.size()!=LIMITS.size() or not entries.has_all(LIMITS.keys()):
		reason = "허용된 파일 목록과 불일치"
		return {}
	for name in LIMITS:
		var item = entries[name]
		if not (item is Dictionary and digest(item.get("sha256")) and typeof(item.get("bytes")) in [TYPE_FLOAT,TYPE_INT] and item.bytes>0 and item.bytes<=LIMITS[name] and item.bytes==int(item.bytes)):
			reason = "잘못된 파일 크기 또는 해시"
			return {}
	var paths := {}
	for name in LIMITS:
		var entry: Dictionary = entries[name]
		var file := await obtain(base,root,entry.sha256,name.get_extension(),int(entry.bytes))
		if file.is_empty():
			return {}
		paths[name] = file
	# 마지막 파일까지 검사한 다음에만 한 묶음으로 돌려준다.
	for name in ["console.ctex","buzzer.ctex"]:
		var texture := CompressedTexture2D.new()
		if texture.load(paths[name])!=OK or texture.get_size()!=Vector2(1536,1024):
			reason = "무대 그림 형식 불일치"
			return {}
	var stream := AudioStreamOggVorbis.load_from_file(paths["show6.ogg"])
	var play := Round.new(JSON.parse_string(FileAccess.get_file_as_string(Content.chart(TRACK))))
	var tune: Array = JSON.parse_string(FileAccess.get_file_as_string(Content.tune(TRACK)))
	if not stream or absf(stream.get_length()*1000-play.end)>=2 or tune.size()!=play.total:
		reason = "음원 길이 또는 응답 수 불일치"
		return {}
	return paths

# 새 게임 인스턴스에만 연결한다. 재생 중인 세션은 건드리지 않는다.
static func attach(game: BroadcastGame, files: Dictionary) -> bool:
	if game.is_inside_tree() or not files.has_all(LIMITS.keys()):
		return false
	for name in ["console","buzzer"]:
		game.stage.cast.content.installed[Content.pose(name)] = files[name+".ctex"]
	game.sound.installed_songs[Content.song(TRACK)] = files["show6.ogg"]
	return true
