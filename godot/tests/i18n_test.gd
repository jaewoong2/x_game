extends SceneTree

# 번역 파일, 글꼴, 실시간 언어 전환을 확인한다. 언어 목록은 locales.json에서 읽으므로 언어를 더해도 이 파일은 그대로다.
const I18n = preload("res://game/i18n.gd")
const Palette = preload("res://game/palette.gd")
const Motion = preload("res://game/motion_settings.gd")
const Records = preload("res://game/records.gd")
const CaptionDesk = preload("res://game/caption_desk.gd")
const SecretDesk = preload("res://game/secret_desk.gd")
const EditDesk = preload("res://game/edit_desk.gd")
const CutinDesk = preload("res://game/cutin_desk.gd")
# 코드가 아니라 iOS 내보내기에서 쓰는 문구
const OUTSIDE := ["APP_PHOTO_USAGE"]

class Watch extends Logger:
	var errors: Array[String] = []
	func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _editor: bool, kind: int, _traces: Array[ScriptBacktrace]) -> void:
		if kind!=ErrorType.ERROR_TYPE_WARNING:
			errors.append("%s:%d %s %s"%[file,line,code,rationale])

var checks := 0
var failed := 0
var books := {}   # 언어 → {문맥|키: 번역 목록}
var watch := Watch.new()

func check(ok: bool, title: String):
	checks += 1
	if not ok:
		failed += 1
		printerr("실패  ",title)

func files(dir: String, ends: Array) -> Array:
	var out := []
	for name in DirAccess.get_files_at(dir):
		if name.get_extension() in ends:
			out.append(dir.path_join(name))
	for name in DirAccess.get_directories_at(dir):
		out.append_array(files(dir.path_join(name),ends))
	return out

# 따옴표 안의 #은 두고 주석만 지운다.
func bare(line: String) -> String:
	var quote := ""
	var i := 0
	while i<line.length():
		var c := line[i]
		if quote:
			if c=="\\":
				i += 1
			elif c==quote:
				quote = ""
		elif c in ["\"","'"]:
			quote = c
		elif c=="#":
			return line.left(i)
		i += 1
	return line

func read_po(path: String) -> Dictionary:
	var out := {}
	for block in FileAccess.get_file_as_string(path).split("\n\n",false):
		var id := ""
		var context := ""
		var said := []
		var target := ""
		for line in block.split("\n",false):
			if line.begins_with("#,") and "fuzzy" in line:
				check(false,"%s 검토가 필요한(fuzzy) 번역: %s"%[path.get_file(),block.left(60)])
			if line.begins_with("#"):
				continue
			if not line.begins_with("\""):
				target = line.get_slice(" ",0)
				if target.begins_with("msgstr"):
					said.append("")
			var text: String = JSON.parse_string(line.substr(line.find("\"")))
			match target:
				"msgid": id += text
				"msgctxt": context += text
				"msgid_plural": pass
				_: said[-1] += text
		if id:
			out[context+"|"+id] = said
	return out

func slots(text: String) -> Array:
	var found := RegEx.create_from_string("\\{(\\w+)\\}").search_all(text).map(func(m): return m.get_string(1))
	found.sort()
	return found

func sources():
	var hangul := RegEx.create_from_string("[\\x{1100}-\\x{11FF}\\x{3130}-\\x{318F}\\x{AC00}-\\x{D7A3}]")
	var code := ""
	for path in files("res://game",["gd","json"]):
		var found := []
		var lines := FileAccess.get_file_as_string(path).split("\n")
		for i in lines.size():
			var line := bare(lines[i]) if path.ends_with(".gd") else lines[i]
			code += line+"\n"
			if hangul.search(line):
				found.append("%d행"%(i+1))
		check(found.is_empty(),"번역 키로 바꾸지 않은 한글  %s %s"%[path,", ".join(found)])
	check(RegEx.create_from_string("(if|match|elif)[^\\n]*(get_locale\\(|I18n\\.current)[^\\n]*[\"'](ko|en|ja|es|zh)").search(code)==null,"언어 코드로 갈라지는 분기가 없음")
	var ko: Dictionary = books.ko
	var ids := {}
	for key in ko:
		ids[key.get_slice("|",1)] = true
	var words := {}
	for m in RegEx.create_from_string("\\b[A-Z][A-Z0-9]*(?:_[A-Z0-9]+)+\\b").search_all(code):
		words[m.get_string()] = true
	var idle := ids.keys().filter(func(id): return not words.has(id) and id not in OUTSIDE)
	check(idle.is_empty(),"쓰지 않는 번역 키 %s"%[idle])
	var lost := {}
	for m in RegEx.create_from_string("(?:\\btr|\\btr_n|I18n\\.tn?|I18n\\.chunks)\\(&?\"([^\"]+)\"").search_all(code):
		if not ids.has(m.get_string(1)):
			lost[m.get_string(1)] = true
	check(lost.is_empty(),"번역 파일에 없는 키 %s"%[lost.keys()])

func catalogs():
	var tool := ""
	for path in ["/opt/homebrew/bin/msgfmt","/usr/local/bin/msgfmt","/usr/bin/msgfmt"]:
		if FileAccess.file_exists(path):
			tool = path
	if tool=="":
		print("msgfmt가 없어 형식 검사는 건너뜀")
	var ko: Dictionary = books.ko
	var pot := read_po("res://locale/messages.pot")
	check(pot.keys()==ko.keys(),"messages.pot이 ko.po와 같은 키 목록을 가짐 (scripts/sync_locale.sh)")
	for code in books:
		var book: Dictionary = books[code]
		if tool:
			var said := []
			check(OS.execute(tool,["--check","-o","/dev/null",ProjectSettings.globalize_path("res://locale/%s.po"%code)],said,true)==0,"%s msgfmt --check %s"%[code,said])
		var gap := ko.keys().filter(func(key): return not book.has(key))+book.keys().filter(func(key): return not ko.has(key))
		check(gap.is_empty(),"%s 키가 원본과 모두 같음 %s"%[code,gap])
		for key in book:
			if not ko.has(key):
				continue
			for text in book[key]:
				check(text.strip_edges()!="","%s %s 번역이 비지 않음"%[code,key])
				check(slots(text)==slots(ko[key][0]),"%s %s 자리표시자 %s"%[code,key,text])
				check(text.count("|")==ko[key][0].count("|"),"%s %s 조각 수 %s"%[code,key,text])
	check(ProjectSettings.get_setting("internationalization/locale/translations")==PackedStringArray(I18n.codes().map(func(code): return "res://locale/%s.po"%code)),"project.godot의 번역 목록이 locales.json과 같음")

# 제작실은 음표 하나에 글 한 조각을 쓴다. 조각 수가 다르면 글이 밀린다.
func rooms():
	for code in I18n.codes():
		I18n.set_locale(code)
		for book in [CaptionDesk.WORDS]+SecretDesk.SECRETS+EditDesk.TAKES:
			for taps in book:
				for key in book[taps]:
					var parts := I18n.t(key).split("|")
					var notes: int = 1 if taps is String else taps   # "long"은 꾹 한 번에 쓰는 글
					check(parts.size()==notes and not parts.has(""),"%s %s 음표 %d개와 조각 수 같음: %s"%[code,key,notes,parts])
		for item in [[CaptionDesk.LAST,4],[CaptionDesk.REPEAT,3],[CaptionDesk.TYPOS,4],[SecretDesk.PRAISE,3],[EditDesk.LAST,3],[CutinDesk.LAST_JOKE,2]]+CutinDesk.JOKES.map(func(key): return [key,2]):
			check(I18n.t(item[0]).split("|").size()==item[1],"%s %s 조각 %d개"%[code,item[0],item[1]])

func fonts():
	check(is_same(I18n.FONT,Palette.FONT),"화면과 언어 전환이 같은 글꼴을 씀")
	for item in I18n.locales():
		I18n.set_locale(item.code)
		check(I18n.FONT.base_font.resource_path==I18n.table.fonts[item.font[0]],"%s 첫 글꼴은 %s (%s)"%[item.code,item.font[0],I18n.FONT.base_font.resource_path])
		var lost := {}
		for text in books[item.code].values()+I18n.locales().map(func(other): return [other.native]):
			for part in text:
				for i in part.length():
					var c: int = part.unicode_at(i)
					if c>=32 and not Palette.FONT.has_char(c):
						lost[String.chr(c)] = true
		check(lost.is_empty(),"%s 글꼴에 없는 글자 %s"%[item.code,"".join(lost.keys())])

func resolving():
	for pair in [["ko_KR","ko"],["en_AU","en"],["zh_Hant_TW","zh_TW"],["zh-HK","zh_TW"],["zh_Hans_CN","zh_CN"],["zh","zh_CN"],["ja_JP.UTF-8","ja"],["es_419","es"],["es_AR","es"],["fr_FR","en"],["","en"]]:
		check(I18n.resolve_locale(pair[0])==pair[1],"기기 언어 %s → %s"%pair)
	I18n.set_locale("xx")
	check(I18n.chosen=="" and I18n.current==I18n.resolve_locale(I18n.device),"모르는 저장값은 기기 언어를 따름")
	I18n.set_locale("ko")
	check(I18n.t("NO_SUCH_KEY")=="NO_SUCH_KEY" and I18n.t("SET_TITLE",&"nowhere")==I18n.t("SET_TITLE"),"문맥 번역이 없으면 기본 번역")
	var said := []
	for count in [1,2]:
		I18n.set_locale("en")
		said.append(I18n.tn("PHOTO_NEW_A11Y",count))
	check(said[0]!=said[1],"영어 단수와 복수를 나눔")

func words(node: Node) -> String:
	var out := ""
	for child in node.get_children():
		if (child is Label or child is Button) and child.visible:
			out += child.text+"\n"
		out += words(child)
	return out

func live():
	var temp := "user://i18n-%d.cfg"%Time.get_ticks_usec()
	var motion := temp+".motion"
	var old := ConfigFile.new()
	old.set_value("screen","guide",true)
	old.set_value("sound","shift",20)
	old.save(motion)
	I18n.set_locale("ko")
	var game = preload("res://main.tscn").instantiate()
	game.records = Records.new(temp)
	game.motion_file = motion
	root.add_child(game)
	await process_frame
	var hangul := RegEx.create_from_string("[가-힣]")
	var screens := {
		"설정": func(): game.settings(),
		"홈": func(): game.home(0),
		"제작실 홈": func(): game.home(7),
		"앨범": func(): game.album(-1),
		"사진": func(): game.photos.open(),
		"난이도": func(): game.editions.open(),
		"체리": func(): game.cherry_view.open(),
		"단편": func(): game.shorts.open(),
		"오락실": func(): game.arcade.open(0),
	}
	var before := 0
	for turn in 3:   # 첫 바퀴는 글꼴과 그림을 읽으므로 둘째 바퀴부터 노드 수를 견준다.
		for name in screens:
			game.home(0)
			screens[name].call()
			await process_frame
			var said := {}
			for code in I18n.codes():
				game.settings_view.set_language(code)
				await process_frame
				said[code] = words(game.ui)
				if turn==0:
					check(I18n.current==code and TranslationServer.get_locale()==code,"%s %s로 전환"%[name,code])
					# 언어 이름과 저작권 줄은 어느 언어에서나 제 글자로 둔다.
					if code!="ko":
						check(not hangul.search(said[code].replace("한국어","")),"%s %s 화면에 한글이 남지 않음: %s"%[name,code,said[code].replace("\n"," / ").left(160)])
			if turn==0:
				check(said.ko!=said.en and said.en!=said.ja and said.zh_TW!=said.zh_CN,"%s 화면 글이 언어마다 바뀜"%name)
		game.settings_view.set_language("ko")
		game.home(0)
		for i in 4:
			await process_frame
		var now := get_node_count()
		if turn>0:
			check(now<=before,"언어를 바꿔도 노드가 쌓이지 않음 %d → %d"%[before,now])
		before = now
	# 방송 중에도 멈추지 않고 바뀐다.
	game.home(0)
	game.begin(true)
	await create_timer(0.5).timeout
	var show = game.play
	for code in I18n.codes():
		game.settings_view.set_language(code)
		await process_frame
	check(game.play==show,"방송 중에 언어를 바꿔도 같은 방송이 이어짐")
	for name in game.sound.VOICES:
		check(game.sound.voice_streams[name] is AudioStream and game.sound.voice_streams[name].get_length()>0.1,"더빙이 없는 언어의 %s는 한국어 목소리"%name)
	game.settings_view.set_language("ja")
	var saved := ConfigFile.new()
	saved.load(motion)
	check(Motion.locale(saved)=="ja","고른 언어를 설정 파일에 저장")
	game.settings_view.set_language("")
	saved.load(motion)
	check(Motion.locale(saved)=="" and saved.get_value("sound","shift",-1)==20 and saved.get_value("screen","guide",false)==true,"자동은 빈 값으로 저장하고 다른 설정은 그대로")
	I18n.pseudo_mode = true
	game.settings()
	await process_frame
	I18n.pseudo_mode = false
	# 더미 오디오도 마지막 믹싱이 끝난 뒤 재생 객체를 놓는다.
	var playbacks: Array[WeakRef] = []
	for player in game.sound.get_children():
		if player is AudioStreamPlayer and player.has_stream_playback():
			playbacks.append(weakref(player.get_stream_playback()))
	game.sound.stop()
	game.queue_free()
	await process_frame
	await process_frame
	var deadline := Time.get_ticks_msec()+2000
	for playback in playbacks:
		while playback.get_ref()!=null and Time.get_ticks_msec()<deadline:
			await process_frame
		check(playback.get_ref()==null,"언어 전환 후 재생 객체 해제")
	for file in [temp,motion]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(file))

func _initialize():
	OS.add_logger(watch)
	for code in I18n.codes():
		books[code] = read_po("res://locale/%s.po"%code)
	check(books.ko.size()>1000,"원본 문구 %d개"%books.ko.size())
	sources()
	catalogs()
	rooms()
	fonts()
	resolving()
	await live()
	I18n.set_locale("ko")
	check(watch.errors.is_empty(),"검사하는 동안 오류 없음 %s"%["\n".join(watch.errors.slice(0,5))])
	OS.remove_logger(watch)
	print("번역 검사 %d개 중 %d개 실패 · 언어 %d개 · 문구 %d개"%[checks,failed,books.size(),books.ko.size()])
	quit(1 if failed else 0)
