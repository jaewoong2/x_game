extends RefCounted

# 0~7은 회차별 최고 시청률(0.1% 단위). 더 좋은 쪽으로만 합칠 수 있는 값만 저장한다.
const LANDING := 8
const DAY := 9
const CAPS := [1000,1000,1000,1000,1000,1000,1000,1000,3,99991231]

static func read(records, key: int) -> int:
	return clampi(int(records.data.get_value("shorts",str(key),0)),0,CAPS[key])

static func keep(records, key: int, value: int) -> void:
	if value>read(records,key):
		records.data.set_value("shorts",str(key),value)

static func pack(records) -> Array:
	var row := []
	for key in CAPS.size():
		row.append(read(records,key))
	return row if row.max()>0 else []

static func valid(row: Variant) -> bool:
	if not row is Array or row.size()!=CAPS.size():
		return false
	for key in row.size():
		var n = row[key]
		if typeof(n) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(n) or n<0 or n>CAPS[key] or n!=int(n):
			return false
	return true
