extends RefCounted

# 기기 시계를 읽어 시간대별 방송국 편성 분위기(모닝·점심·심야)를 돌려준다. 서버 없이 동작한다.
static func slot(hour := -1) -> Dictionary:
	var h: int = Time.get_datetime_dict_from_system().hour if hour < 0 else posmod(hour, 24)
	if h >= 7 and h <= 9:
		return {
			"id": "morning",
			"badge": "모닝 생방송",
			"picks": [1, 3],
			"tint": Color(1.0, 0.96, 0.86, 0.0),
			"chats": ["출근길 화이팅!", "모닝커피 한 잔!", "오늘도 칼퇴 기원!"]}
	if h >= 12 and h <= 13:
		return {
			"id": "lunch",
			"badge": "점심 특선",
			"picks": [4, 0],
			"tint": Color(1.0, 0.98, 0.90, 0.0),
			"chats": ["점심 뭐 먹지ㅋㅋ", "김밥 한 줄 땡긴다", "디저트는 푸딩!"]}
	if h >= 22 or h <= 1:
		return {
			"id": "night",
			"badge": "심야 야식 방송",
			"picks": [0, 2],
			"tint": Color(0.10, 0.13, 0.34, 0.24),
			"chats": ["이 시간에 푸딩 반칙ㅋㅋ", "야식 시켰다!", "잠 다 깼네ㅋㅋ"]}
	return {"id": "normal", "badge": "", "picks": [], "tint": Color(0, 0, 0, 0), "chats": []}
