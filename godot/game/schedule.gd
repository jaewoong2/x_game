extends RefCounted

const I18n = preload("res://game/i18n.gd")
# 기기 시계를 읽어 시간대별 방송국 편성 분위기(모닝·점심·심야)를 돌려준다. 서버 없이 동작한다.
static func slot(hour := -1) -> Dictionary:
	var h: int = Time.get_datetime_dict_from_system().hour if hour < 0 else posmod(hour, 24)
	if h >= 7 and h <= 9:
		return {
			"id": "morning",
			"badge": I18n.t("SLOT_MORNING"),
			"picks": [1, 3],
			"tint": Color(1.0, 0.96, 0.86, 0.0),
			"chats": [I18n.t("CHAT_MORNING_1"), I18n.t("CHAT_MORNING_2"), I18n.t("CHAT_MORNING_3")]}
	if h >= 12 and h <= 13:
		return {
			"id": "lunch",
			"badge": I18n.t("SLOT_LUNCH"),
			"picks": [4, 0],
			"tint": Color(1.0, 0.98, 0.90, 0.0),
			"chats": [I18n.t("CHAT_LUNCH_1"), I18n.t("CHAT_LUNCH_2"), I18n.t("CHAT_LUNCH_3")]}
	if h >= 22 or h <= 1:
		return {
			"id": "night",
			"badge": I18n.t("SLOT_NIGHT"),
			"picks": [0, 2],
			"tint": Color(0.10, 0.13, 0.34, 0.24),
			"chats": [I18n.t("CHAT_NIGHT_1"), I18n.t("CHAT_NIGHT_2"), I18n.t("CHAT_NIGHT_3")]}
	return {"id": "normal", "badge": "", "picks": [], "tint": Color(0, 0, 0, 0), "chats": []}
