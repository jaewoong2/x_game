extends RefCounted

const Toys = preload("res://game/arcade/toys.gd")
const Book = preload("res://game/achievement_book.gd")
const Shorts = preload("res://game/shorts_book.gd")
const Catalog = preload("res://game/show_catalog.gd")
const Records = preload("res://game/records.gd")
const Backup = preload("res://game/backup.gd")
const FILTERS := ["PHOTO_GROUP_ALL","PHOTO_GROUP_SHOW","PHOTO_GROUP_DARE","PHOTO_GROUP_ARCADE","PHOTO_GROUP_SECRET","PHOTO_GROUP_OOPS","PHOTO_GROUP_SETUP"]
const BASE := 12

# 사진 번호는 1부터 시작한다. 비밀 사진은 열기 전까지 힌트만 보여 준다.
static func photo(group: int, title: String, short: String, goal: String, memo: String, target := 1, hint := "") -> Dictionary:
	return {"group":group,"title":title,"short":short,"goal":goal,"memo":memo,"target":target,
		"hint":hint,"ios_id":"","android_id":""}

static var photos := {
	1:photo(1,"PHOTO_1_TITLE","PHOTO_1_SHORT","PHOTO_1_GOAL","PHOTO_1_MEMO"),
	2:photo(1,"PHOTO_2_TITLE","PHOTO_2_SHORT","PHOTO_2_GOAL","PHOTO_2_MEMO",30),
	3:photo(1,"PHOTO_3_TITLE","PHOTO_3_SHORT","PHOTO_3_GOAL","PHOTO_3_MEMO",5),
	4:photo(1,"PHOTO_4_TITLE","PHOTO_4_SHORT","PHOTO_4_GOAL","PHOTO_4_MEMO"),
	5:photo(3,"PHOTO_5_TITLE","PHOTO_5_SHORT","PHOTO_5_GOAL","PHOTO_5_MEMO",6),
	6:photo(1,"PHOTO_6_TITLE","PHOTO_6_SHORT","PHOTO_6_GOAL","PHOTO_6_MEMO",3),
	7:photo(2,"PHOTO_7_TITLE","PHOTO_7_SHORT","PHOTO_7_GOAL","PHOTO_7_MEMO"),
	8:photo(2,"PHOTO_8_TITLE","PHOTO_8_SHORT","PHOTO_8_GOAL","PHOTO_8_MEMO"),
	9:photo(2,"PHOTO_9_TITLE","PHOTO_9_SHORT","PHOTO_9_GOAL","PHOTO_9_MEMO"),
	10:photo(2,"PHOTO_10_TITLE","PHOTO_10_SHORT","PHOTO_10_GOAL","PHOTO_10_MEMO"),
	11:photo(4,"PHOTO_11_TITLE","PHOTO_11_SHORT","PHOTO_11_GOAL","PHOTO_11_MEMO",1,"PHOTO_11_HINT"),
	12:photo(4,"PHOTO_12_TITLE","PHOTO_12_SHORT","PHOTO_12_GOAL","PHOTO_12_MEMO",1,"PHOTO_12_HINT"),
	13:photo(2,"PHOTO_13_TITLE","PHOTO_13_SHORT","PHOTO_13_GOAL","PHOTO_13_MEMO"),
	14:photo(2,"PHOTO_14_TITLE","PHOTO_14_SHORT","PHOTO_14_GOAL","PHOTO_14_MEMO",20),
	15:photo(2,"PHOTO_15_TITLE","PHOTO_15_SHORT","PHOTO_15_GOAL","PHOTO_15_MEMO",80),
	16:photo(1,"PHOTO_16_TITLE","PHOTO_16_SHORT","PHOTO_16_GOAL","PHOTO_16_MEMO",85),
	17:photo(3,"PHOTO_17_TITLE","PHOTO_17_SHORT","PHOTO_17_GOAL","PHOTO_17_MEMO",Toys.LIST.size()),
	18:photo(3,"PHOTO_18_TITLE","PHOTO_18_SHORT","PHOTO_18_GOAL","PHOTO_18_MEMO",3),
	19:photo(3,"PHOTO_19_TITLE","PHOTO_19_SHORT","PHOTO_19_GOAL","PHOTO_19_MEMO"),
	20:photo(3,"PHOTO_20_TITLE","PHOTO_20_SHORT","PHOTO_20_GOAL","PHOTO_20_MEMO"),
	21:photo(2,"PHOTO_21_TITLE","PHOTO_21_SHORT","PHOTO_21_GOAL","PHOTO_21_MEMO",5),
	22:photo(4,"PHOTO_22_TITLE","PHOTO_22_SHORT","PHOTO_22_GOAL","PHOTO_22_MEMO",1,"PHOTO_22_HINT"),
	23:photo(4,"PHOTO_23_TITLE","PHOTO_23_SHORT","PHOTO_23_GOAL","PHOTO_23_MEMO",50,"PHOTO_23_HINT"),
	24:photo(4,"PHOTO_24_TITLE","PHOTO_24_SHORT","PHOTO_24_GOAL","PHOTO_24_MEMO",20,"PHOTO_24_HINT"),
	# 저장 키 25는 이전 앨범의 보너스다. 화면과 시트에서는 보너스를 건너뛴다.
	26:photo(2,"PHOTO_26_TITLE","PHOTO_26_SHORT","PHOTO_26_GOAL","PHOTO_26_MEMO"),
	27:photo(2,"PHOTO_27_TITLE","PHOTO_27_SHORT","PHOTO_27_GOAL","PHOTO_27_MEMO",3),
	28:photo(2,"PHOTO_28_TITLE","PHOTO_28_SHORT","PHOTO_28_GOAL","PHOTO_28_MEMO"),
	29:photo(3,"PHOTO_29_TITLE","PHOTO_29_SHORT","PHOTO_29_GOAL","PHOTO_29_MEMO",3),
	30:photo(5,"PHOTO_30_TITLE","PHOTO_30_SHORT","PHOTO_30_GOAL","PHOTO_30_MEMO"),
	31:photo(5,"PHOTO_31_TITLE","PHOTO_31_SHORT","PHOTO_31_GOAL","PHOTO_31_MEMO"),
	32:photo(5,"PHOTO_32_TITLE","PHOTO_32_SHORT","PHOTO_32_GOAL","PHOTO_32_MEMO"),
	33:photo(5,"PHOTO_33_TITLE","PHOTO_33_SHORT","PHOTO_33_GOAL","PHOTO_33_MEMO"),
	34:photo(6,"PHOTO_34_TITLE","PHOTO_34_SHORT","PHOTO_34_GOAL","PHOTO_34_MEMO"),
	35:photo(6,"PHOTO_35_TITLE","PHOTO_35_SHORT","PHOTO_35_GOAL","PHOTO_35_MEMO"),
	36:photo(6,"PHOTO_36_TITLE","PHOTO_36_SHORT","PHOTO_36_GOAL","PHOTO_36_MEMO"),
	37:photo(6,"PHOTO_37_TITLE","PHOTO_37_SHORT","PHOTO_37_GOAL","PHOTO_37_MEMO"),
	38:photo(3,"PHOTO_38_TITLE","PHOTO_38_SHORT","PHOTO_38_GOAL","PHOTO_38_MEMO",1,"PHOTO_38_HINT"),
	25:photo(1,"PHOTO_25_TITLE","PHOTO_25_SHORT","PHOTO_25_GOAL","PHOTO_25_MEMO",12)
}

static func print_number(id: int) -> int:
	return id-1 if id>Book.BONUS else id

static func number(id: int) -> String:
	return "#EX" if id==Book.BONUS else "#%02d"%print_number(id)

static func count(records, unread_only := false) -> int:
	var n := 0
	for id in photos:
		if Book.date(records,id)>0 and (not unread_only or Book.unread(records,id)):
			n += 1
	return n

# 실제로 선택한 일반 정규 방송에서만 설정 조합을 기록한다.
# 일시정지에서 바꾼 뒤 되돌려도 처음부터 지킨 조건만 남는다.
static func options(game) -> Array[String]:
	var keys: Array[String] = []
	if game.session.kind!=Catalog.Kind.STANDARD or not game.clock.can_ease() or game.play.watch or game.play.practice>=0:
		return keys
	var cues: int = game.settings_view.cues()
	if cues==2 and game.clock.eased():
		keys.append("guided")
	if cues==0 and not game.clock.eased():
		keys.append("no_cues")
	if game.muted:
		keys.append("silent")
	if game.stage.reduced:
		keys.append("still")
	return keys

static func restrict_options(game) -> void:
	if not game.play or game.play.photo_options.is_empty():
		return
	var current := options(game)
	for key in game.play.photo_options.duplicate():
		if key not in current:
			game.play.photo_options.erase(key)

# 최고 기록만으로는 알 수 없는 순간을 기록한다. 미리 보기와 연습은 제외한다.
static func take(records, play, r: Dictionary, coop := false) -> void:
	if play.watch or play.practice>=0 or not play.lessons.is_empty():
		return
	rating(records,r.rating,play.fell_at>=0)
	Book.keep(records,"combo",r.longest)
	# 코인으로 목숨을 채운 판은 목숨으로 얻는 사진에서 뺀다.
	if play.hearts and play.fell_at<0 and r.lives>0 and not play.continued:
		# 인접한 헛탭을 같은 실수로 묶은 뒤의 tries와 원래 입력을 구분한다.
		if r.total-r.hits==1 and play.penalties.is_empty():
			Book.keep(records,"one_miss")
		if r.hits==r.total and r.tries==r.total+1:
			Book.keep(records,"one_extra")
		if r.healed>=0 or play.healed_before_pause:
			Book.keep(records,"recovery")
		if r.lives==1 and r.rating>=Records.NEXT:
			Book.keep(records,"last_heart")
		for key in play.photo_options:
			if r.rating>=(Records.STICKER if key=="no_cues" else Records.NEXT):
				Book.keep(records,key)
	if coop:
		Book.keep(records,"coop",roundi(r.rating*10))
	elif r.total>0 and r.exact==r.total and r.rating>=100:
		Book.keep(records,"perfect")

static func rating(records, value: float, fell: bool) -> void:
	if value<20 or fell:
		Book.keep(records,"flop")
	if (value>=48 and value<50) or (value>=88 and value<90):
		Book.keep(records,"near_miss")

static func arcade_result(records, key: String, judge) -> void:
	if judge.watch or judge.lesson:
		return
	Book.keep(records,key)
	if key=="claw" and judge.double_catch():
		Book.keep(records,"double_catch")
	rating(records,judge.rating(),judge.lives==0)
	if key=="burger" and judge.rating()>=90 and not judge.notes.any(func(n): return n.kind=="trap" and n.hit>=0):
		Book.keep(records,"clean_burger")

static func progress(records, arcade, spins := 0) -> Dictionary:
	var toys: int = arcade.shelf.count()
	var burger: bool = Book.stat(records,"clean_burger")>0 or arcade.best(arcade.BURGER,"crown")>0 or arcade.best(arcade.BURGER)>=100
	var bird: bool = arcade.shelf.best("bird/2")>=70 or arcade.best(arcade.BIRD,"combo")>=50
	var p := {1:0,2:Book.stat(records,"combo"),3:0,4:0,5:toys,6:0,
		7:0,8:0,9:0,10:Book.stat(records,"perfect"),11:Book.stat(records,"flop"),12:Book.stat(records,"near_miss"),
		13:0,14:int(records.best(Catalog.ENCORE,"bars")),15:Book.stat(records,"series")/10,16:Book.stat(records,"coop")/10,
		17:toys,18:int(arcade.best(arcade.MAZE,"tapes")),19:int(burger),20:int(bird),21:0,
		22:int(Shorts.read(records,Shorts.LANDING)==2 or Book.stat(records,"hat")>0),
		23:Book.stat(records,"squish"),24:spins,25:0,26:0,27:0,28:0,29:0,
		30:Book.stat(records,"one_miss"),31:Book.stat(records,"one_extra"),
		32:Book.stat(records,"recovery"),33:Book.stat(records,"last_heart"),
		34:Book.stat(records,"guided"),35:Book.stat(records,"no_cues"),
		36:Book.stat(records,"silent"),37:Book.stat(records,"still"),38:Book.stat(records,"double_catch")}
	for i in Catalog.ROWS:
		if i==Catalog.ENCORE:
			continue
		var cleared := int(records.best(i)>=Records.NEXT)
		var crown := int(records.best(i,"crown"))
		if i<Catalog.REGULAR:
			p[3] += cleared
			p[21] += crown
		elif i>=Catalog.FIRST_DESK:
			p[4] += cleared
		p[2] = maxi(p[2],maxi(records.best(i,"longest"),records.best(i,"solo_longest")))
		p[10] += crown
		p[13] += int(records.best(i,"pro_rating")>=90)
	p[1] = p[3]
	for id in Backup.edition_ids():
		var hard_clear := false
		for rate in Records.RATES:
			var hard: bool = records.edition_best(id,"hard"+str(rate))>=70
			hard_clear = hard_clear or hard
			if rate==92:
				p[26] += int(hard or records.edition_best(id,"live92")>=Records.STICKER)
			if rate==124:
				p[8] += int(hard or records.edition_best(id,"live124")>=Records.STICKER)
				p[28] += int(records.edition_best(id,"hard124")>=Records.ENDING)
			if id=="boss":
				for prefix in ["live","hard"]:
					p[9] += int(records.edition_best(id,prefix+str(rate)+"_win")>0)
		p[27] += int(hard_clear)
	p[7] = p[27]
	for i in Shorts.LANDING:
		p[6] += int(Shorts.read(records,i)>=500)
	var played := 0
	for index in arcade.GAMES.size():
		var key: String = arcade.GAMES[index].id
		if index==arcade.KEYS or index in arcade.VARIABLE:
			var difficult := key+"2" if index==arcade.KEYS else key+"/2"
			p[29] += int(arcade.shelf.best(difficult)>=Records.STICKER)
		played += int(Book.stat(records,key)>0 or arcade.best(index)>0 or arcade.best(index,"combo")>0)
	p["played"] = mini(played,3)
	if played>=3:
		p[5] = 6
	for id in photos:
		var target: int = photos[id].target
		p[id] = target if Book.date(records,id)>0 else mini(p[id],target)
	for id in range(1,BASE+1):
		if p[id]==photos[id].target:
			p[Book.BONUS] += 1
	p[Book.BONUS] = mini(BASE,p[Book.BONUS])
	return p

static func evaluate(records, arcade, spins := 0) -> Array[int]:
	var p := progress(records,arcade,spins)
	var fresh: Array[int] = []
	for id in photos:
		if p[id]>=photos[id].target and not Book.date(records,id):
			records.data.set_value(Book.SECTION,"unlock_"+str(id),Book.today())
			fresh.append(id)
	if not fresh.is_empty():
		records.save()
	return fresh
