extends RefCounted

const Catalog = preload("res://game/show_catalog.gd")

# 이동용 기록에는 기기별 음향 지연과 설정을 담지 않는다.
const FIELDS := ["score","longest","rating","exact","crown","solo_score","solo_longest","solo_exact"]
const PRO_FIELDS := ["pro_rating","pro_exact","pro_crown"]
const LIMIT := 16384
const ROWS := Catalog.ROWS   # 본편 5, 리믹스, 앙코르, 제작실 4. 제작실이 하나이던 때의 8줄 파일도 읽는다.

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
	if not doc is Dictionary or doc.get("hanip")!=1 or not doc.get("records") is Array or doc.records.size() not in [8,ROWS]:
		return false
	if doc.has("pro") and (not doc.pro is Array or doc.pro.size()!=doc.records.size()):
		return false
	# 두 배열을 끝까지 검증한 뒤에만 저장소에 반영한다.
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
	for i in doc.records.size():
		for key in doc.records[i]:
			var value = doc.records[i][key]
			if key in ["crown","pro_crown"]:
				if value:
					records.data.set_value(str(i),key,true)
			elif value>records.best(i,key):
				records.data.set_value(str(i),key,value if key in ["rating","pro_rating"] else int(value))
	return true
