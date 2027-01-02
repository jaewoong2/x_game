extends RefCounted

const Difficulty = preload("res://game/difficulty.gd")
const Catalog = preload("res://game/show_catalog.gd")

# 앙코르는 리믹스 음원을 쓴다. 제작실은 음원 6~11, 기록 7~12이고 다이얼 순서는 Catalog.DESK_TRACKS를 따른다.
enum Mode { HOME, TITLE, OPTIONS, SETTINGS, PLAY, PAUSE, COUNTDOWN, REVIEW, RESULT, TIMING, NEWS, ALBUM, TEMPO, BREAK, OFFER, SHOP, CHERRY, ARCADE, EDITIONS, SHORTS, CINEMA }
const MODE_NAMES := ["home", "title", "options", "settings", "play", "pause", "countdown", "review", "result", "timing", "news", "album", "tempo", "break", "offer", "shop", "cherry", "arcade", "editions", "shorts", "cinema"]
const Kind = Catalog.Kind
var tier := Difficulty.Tier.NORMAL
var kind := Kind.STANDARD
var relay := false
var series := false
var desk := 0   # 제작실에서 고른 방송: 0 음향실, 1 자막실, 2 컷인실, 3 편집실, 4 카메라실, 5 제작실 리믹스

func track(channel: int) -> int:
	return Catalog.track(kind,channel,desk)

func record_id(channel: int) -> int:
	return Catalog.ENCORE if kind == Kind.ENCORE else Catalog.record(track(channel))

func coop() -> bool:
	return relay and kind not in [Kind.ENCORE,Kind.CHERRY]


func is_pro() -> bool:
	return tier == Difficulty.Tier.PRO
