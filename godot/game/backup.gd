extends RefCounted

const Photos = preload("res://game/achievement_book.gd")
const Book = preload("res://game/shorts_book.gd")
const Catalog = preload("res://game/show_catalog.gd")

# 이동용 기록에는 기기별 음향 지연과 설정을 담지 않는다.
const FIELDS := ["score","longest","rating","exact","crown","solo_score","solo_longest","solo_exact"]
const PRO_FIELDS := ["pro_rating","pro_exact","pro_crown"]
const LIMIT := 16384
const ROWS := Catalog.ROWS   # 본편 5, 리믹스, 앙코르, 제작실 6. 제작실이 한 칸이던 8줄, 네 칸이던 11줄 파일도 읽는다.

# 정규 저장 번호는 그대로 둔다. 도전은 원래 트랙 번호 또는 특집 이름으로 구별한다.
static func edition_fields(id: String) -> Array:
	var fields := ["clears100","clears108","clears116"]
	for prefix in ["live","hard"]:
		for rate in preload("res://game/records.gd").RATES:
			var slot: String = prefix+str(rate)
			fields.append(slot)
			if id=="boss":
				fields.append(slot+"_win")
	return fields

static func edition_ids() -> Array:
	var ids := ["wake","dub","boss"]
	for i in Catalog.CHANNELS+Catalog.DESKS:
		ids.append(str(i))
	return ids

static func encode(records) -> String:
	var rows := []
	var pro := []
	var has_pro := false
	for i in ROWS:
		var row := {}
		var strict := {}
		for key in (["bars","wave"] if i==Catalog.ENCORE else FIELDS):
			if records.best(i,key):
				row[key] = records.best(i,key)
		if i!=Catalog.ENCORE:
			for key in PRO_FIELDS:
				if records.best(i,key):
					strict[key] = records.best(i,key)
		rows.append(row)
		pro.append(strict)
		has_pro = has_pro or not strict.is_empty()
	var doc := {"hanip":1,"records":rows}
	if has_pro:
		doc.pro = pro
	var editions := {}
	for id in edition_ids():
		var values := {}
		for field in edition_fields(id):
			var value: float = records.edition_best(id,field)
			if value>0:
				values[field] = value
		if not values.is_empty():
			editions[id] = values
	if not editions.is_empty():
		doc.editions = editions
	var shorts := Book.pack(records)
	if not shorts.is_empty():
		doc.shorts = shorts
	var photos := Photos.pack(records)
	if not photos.is_empty():
		doc.achievements = photos
	return JSON.stringify(doc)

static func valid_row(row: Variant, fields: Array) -> bool:
	if not row is Dictionary:
		return false
	for key in row:
		if key not in fields:
			return false
		var value = row[key]
		if key in ["crown","pro_crown"]:
			if not value is bool:
				return false
		elif not (value is float or value is int) or not is_finite(value) or value<0 or value>100000000:
			return false
		elif key in ["score","solo_score","rating","pro_rating"] and value>100:
			return false
		elif key not in ["rating","pro_rating"] and value!=int(value):
			return false
	return true

static func merge(records, text: String) -> bool:
	if text.length()>LIMIT:
		return false
	var doc = JSON.parse_string(text)
	if not doc is Dictionary or doc.get("hanip")!=1 or not doc.get("records") is Array or doc.records.size() not in [8,11,ROWS]:
		return false
	if doc.has("pro") and (not doc.pro is Array or doc.pro.size()!=doc.records.size()):
		return false
	if doc.has("shorts") and not Book.valid(doc.shorts):
		return false
	if not Photos.valid(doc.get("achievements",{})):
		return false
	var editions = doc.get("editions",{})
	if not editions is Dictionary:
		return false
	for id in editions:
		var row = editions[id]
		if id not in edition_ids() or not row is Dictionary:
			return false
		var fields := edition_fields(id)
		for field in row:
			var v = row[field]
			if field not in fields or typeof(v) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(v) or v<0 or v>100:
				return false
			if field.begins_with("clears") and (v!=int(v) or v>3):
				return false
			if field.ends_with("_win") and (v!=1 or row.get(field.trim_suffix("_win"),0)<70):
				return false
	# 모든 항목을 검증한 뒤에만 저장소에 반영한다.
	for i in doc.records.size():
		var row = doc.records[i]
		if not valid_row(row,["bars","wave"] if i==Catalog.ENCORE else FIELDS):
			return false
		if not doc.has("pro"):
			continue
		var strict = doc.pro[i]
		if not valid_row(strict,[] if i==Catalog.ENCORE else PRO_FIELDS):
			return false
		# 프로 성적은 같은 방송의 일반 최고 기록에도 포함된다.
		if strict.get("pro_rating",0)>row.get("rating",0) or strict.get("pro_exact",0)>maxi(row.get("exact",0),row.get("solo_exact",0)):
			return false
		if strict.get("pro_crown",false) and (strict.get("pro_rating",0)!=100 or not strict.get("pro_exact",0) or not row.get("crown",false)):
			return false
		row.merge(strict)
	Photos.merge(records,doc.get("achievements",{}))
	if doc.has("shorts"):
		for key in doc.shorts.size():
			Book.keep(records,key,int(doc.shorts[key]))
	for id in editions:
		for field in editions[id]:
			if editions[id][field]>records.edition_best(id,field):
				records.data.set_value("edition_"+id,field,editions[id][field])
	for i in doc.records.size():
		for key in doc.records[i]:
			var value = doc.records[i][key]
			if key in ["crown","pro_crown"]:
				if value:
					records.data.set_value(str(i),key,true)
			elif value>records.best(i,key):
				records.data.set_value(str(i),key,value if key in ["rating","pro_rating"] else int(value))
	return true
