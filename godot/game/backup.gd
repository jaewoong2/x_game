extends RefCounted

const Catalog = preload("res://game/show_catalog.gd")

# 이동용 기록에는 기기별 음향 지연과 설정을 담지 않는다.
const FIELDS := ["score","longest","rating","exact","crown","solo_score","solo_longest","solo_exact"]
const LIMIT := 16384
const ROWS := Catalog.ROWS   # 본편 5, 리믹스, 앙코르, 제작실 4. 제작실이 하나이던 때의 8줄 파일도 읽는다.

static func encode(records) -> String:
	var rows := []
	for i in ROWS:
		var row := {}
		for key in (["bars","wave"] if i==Catalog.ENCORE else FIELDS):
			if records.best(i,key):
				row[key] = records.best(i,key)
		rows.append(row)
	return JSON.stringify({"hanip":1,"records":rows})

static func merge(records, text: String) -> bool:
	if text.length()>LIMIT:
		return false
	var doc = JSON.parse_string(text)
	if not doc is Dictionary or doc.get("hanip")!=1 or not doc.get("records") is Array or doc.records.size() not in [8,ROWS]:
		return false
	# 파일 전체를 검사한 뒤에만 더 높은 기록을 반영한다.
	for i in doc.records.size():
		var row = doc.records[i]
		if not row is Dictionary:
			return false
		for key in row:
			if key not in (["bars","wave"] if i==Catalog.ENCORE else FIELDS):
				return false
			var value = row[key]
			if key=="crown":
				if not value is bool:
					return false
			elif not (value is float or value is int) or not is_finite(value) or value<0 or value>100000000:
				return false
			elif key in ["score","solo_score","rating"] and value>100:
				return false
			elif key!="rating" and value!=int(value):
				return false
	for i in doc.records.size():
		for key in doc.records[i]:
			var value = doc.records[i][key]
			if key=="crown":
				if value:
					records.data.set_value(str(i),key,true)
			elif value>records.best(i,key):
				records.data.set_value(str(i),key,value if key=="rating" else int(value))
	return true
