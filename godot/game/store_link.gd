extends RefCounted

# 광고 SDK와 스토어 결제가 붙는 자리. 이 파일은 아무것도 팔지 않고 광고도 없는 기본형이다.
# 실제 플러그인은 이 파일을 이어받아 만들고, 게임은 아래 함수와 신호만 쓴다.
signal ad_closed(rewarded: bool)   # 광고를 닫았다. 보상형은 끝까지 봤을 때만 참이다.
signal ad_failed                   # 띄우지 못했다
signal purchase_done(state: String)   # owned, pending, cancelled, failed, none(복원할 구매 없음)
signal pack_done(state: String)       # granted, pending, cancelled, failed
signal coins_done(state: String, amount: int)   # granted, pending, cancelled, failed. 늦게 승인된 구매도 이 신호로 온다.
signal ownership(owned: bool)      # 스토어가 확실히 답했을 때만 보낸다. 연결이 안 되면 보내지 않는다.

const BREAK := "break"     # 방송 사이 광고
const REVIVE := "revive"   # 앙코르 이어하기 광고
const TICKET := "ticket"   # 시청권 충전 보상형 광고

var keeps := true   # 구매와 판 수를 파일에 남길지

func ready(_kind: String) -> bool:
	return false

func show_ad(_kind: String) -> void:
	ad_failed.emit()

# 이 기기에서 결제를 쓸 수 있는지. 가격은 스토어가 준 글자를 그대로 보여 준다.
func sells() -> bool:
	return false

func price() -> String:
	return ""

func pack_price() -> String:
	return ""

# 이어하기 코인 1개, 10개, 20개. 수량마다 소모성 상품이 하나씩 있다.
func sells_coins() -> bool:
	return false

func coin_price(_amount: int) -> String:
	return ""

func refresh() -> void:
	pass

func buy() -> void:
	purchase_done.emit("failed")

func buy_pack() -> void:
	pack_done.emit("failed")

func buy_coins(amount: int) -> void:
	coins_done.emit("failed",amount)

func restore() -> void:
	purchase_done.emit("failed")
