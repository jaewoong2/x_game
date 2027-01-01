extends RefCounted

# 저장 번호는 그림 순서와 함께 고정한다. 25는 기본 12장의 완성 보너스.
const BONUS := 25
const LAST_ID := 38
const SECTION := "achievements"
const CAPS := {
	"flop":1,"near_miss":1,"hat":1,"clean_burger":1,"squish":50,
	"one_miss":1,"one_extra":1,"recovery":1,"last_heart":1,
	"guided":1,"no_cues":1,"silent":1,"still":1,
	"series":1000,"coop":1000,"combo":30,"perfect":1,
	"wax":1,"keys":1,"burger":1,"backrooms":1,"bird":1,"claw":1,"double_catch":1,"remix":1,"toy":1
}

static func read(records, key: String) -> int:
	return int(records.data.get_value(SECTION,key,0))

static func date(records, id: int) -> int:
	return read(records,"unlock_"+str(id))

static func unread(records, id: int) -> bool:
	return date(records,id)>0 and not read(records,"seen_"+str(id))

static func seen(records, id: int) -> void:
	if unread(records,id):
		records.data.set_value(SECTION,"seen_"+str(id),1)
		records.save()

static func stat(records, key: String) -> int:
	return read(records,"stat_"+key)

static func keep(records, key: String, n := 1) -> bool:
	var value := mini(n,CAPS[key])
	if value<=stat(records,key):
		return false
	records.data.set_value(SECTION,"stat_"+key,value)
	return true

static func today() -> int:
	var d := Time.get_date_dict_from_system()
	return d.year*10000+d.month*100+d.day

static func valid_date(n: int) -> bool:
	if n<10000101 or n>99991231:
		return false
	var y := n/10000
	var m := n/100%100
	var leap := y%4==0 and (y%100!=0 or y%400==0)
	var days := [0,31,29 if leap else 28,31,30,31,30,31,31,30,31,30,31]
	return m in range(1,13) and n%100>0 and n%100<=days[m]

static func pack(records) -> Dictionary:
	var doc := {}
	if records.data.has_section(SECTION):
		for key in records.data.get_section_keys(SECTION):
			doc[key] = read(records,key)
	return doc

static func valid(doc: Variant) -> bool:
	if not doc is Dictionary:
		return false
	for key in doc:
		var n = doc[key]
		if typeof(n) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(n) or n<1 or n>99991231 or n!=int(n):
			return false
		var name: String = key.get_slice("_",0)
		var suffix: String = key.trim_prefix(name+"_")
		match name:
			"stat":
				if not CAPS.has(suffix) or n>CAPS[suffix]:
					return false
			"unlock","seen":
				if suffix.length()>2 or str(int(suffix))!=suffix or int(suffix) not in range(1,LAST_ID+1):
					return false
				if name=="unlock" and not valid_date(int(n)):
					return false
				if name=="seen" and (n!=1 or not doc.has("unlock_"+suffix)):
					return false
			_:
				return false
	return true

static func merge(records, doc: Dictionary) -> void:
	for key in doc:
		var old := read(records,key)
		var n := int(doc[key])
		if old==0 or (n<old if key.begins_with("unlock_") else n>old):
			records.data.set_value(SECTION,key,n)
