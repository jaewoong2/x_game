extends RefCounted

# 이어하기 코인. 목숨이 다 됐을 때 1개를 쓰면 틀린 구간부터 목숨을 가득 채우고 이어 한다.
# 시청권과 따로 세고 저절로 늘지 않는다. 무제한 시청권을 산 사람도 코인은 따로 쓴다.
const COST := 1
const LIMIT := 2   # 한 판에 쓸 수 있는 횟수. 시청권 한 장으로 시작한 것이 한 판이다.
const PACKS := [1,10,20]
const Session = preload("res://game/session.gd")
const Mode = Session.Mode

var game: BroadcastGame
var used := 0         # 이번 판에서 이어 한 횟수. 새 판에 시청권을 쓸 때 0으로 돌린다.
var opened := false   # 코인 충전 창
var note := ""
var note_ok := false

func _init(owner: BroadcastGame) -> void:
	game = owner

func count() -> int:
	return maxi(0,int(game.records.data.get_value("coins","count",0)))

func sells() -> bool:
	return game.sponsor.link.sells_coins()

func left() -> int:
	return maxi(0,LIMIT-used)

# 횟수를 다 썼거나, 코인도 없고 살 수도 없으면 이어하기를 묻지 않는다.
func can_offer() -> bool:
	return left()>0 and (count()>=COST or sells())

# 저장이 끝났을 때만 참이다. 실패하면 잔액을 되돌린다.
func change(amount: int) -> bool:
	var records := game.records
	if records.load_error!=OK:
		records.save()   # 읽기가 복구된 경우 디스크 잔액부터 확인한다.
		if records.save_error:
			return false
	var before := count()
	if before+amount<0:
		return false
	records.data.set_value("coins","count",before+amount)
	records.save()
	if records.save_error:
		records.data.set_value("coins","count",before)
		return false
	return true

# 이어하기 단추. 코인이 없으면 충전 창을 열고, 산 뒤에는 직접 한 번 더 눌러야 쓴다.
func use() -> void:
	var sponsor := game.sponsor
	if sponsor.fall.is_empty() or left()==0 or sponsor.busy or sponsor.showing!="" or opened:
		return
	if count()<COST:
		open()
	elif change(-COST):
		used += 1
		sponsor.rest()   # 방금 코인을 쓴 사람에게 바로 광고를 띄우지 않는다.
		sponsor.revive(true)
	else:
		sponsor.note = tr("STORE_SAVE_FAIL")
		game.refresh_ui()

# --- 코인 충전 창 ---

func open() -> void:
	if opened or not sells() or game.sponsor.busy or game.sponsor.showing!="":
		return
	opened = true
	note = ""
	note_ok = false
	if PACKS.any(func(n): return game.sponsor.link.coin_price(n)==""):
		game.sponsor.link.refresh()
	game.coin_view.shop(true)

func close() -> bool:
	if not opened:
		return false
	if not game.sponsor.busy:
		opened = false
		game.refresh_ui()   # 아래 화면의 보유 수량도 함께 새로 그린다.
	return true

func update() -> void:
	if opened:
		game.coin_view.shop(false)

func buy(amount: int, displayed_price: String) -> void:
	var sponsor := game.sponsor
	if sponsor.busy or sponsor.showing!="" or not sells() or amount not in PACKS:
		return
	note = ""
	note_ok = false
	# 보고 누른 가격과 다르면 새 가격부터 보여 준다.
	if sponsor.link.coin_price(amount)!=displayed_price:
		update()
		return
	if displayed_price=="":
		sponsor.link.refresh()
		note = tr("STORE_CONNECTING")
		update()
		return
	sponsor.busy = true
	update()
	sponsor.link.buy_coins(amount)

# 승인이 늦은 구매는 창을 닫은 뒤에 올 수도 있다. 그때도 잔액에는 바로 넣는다.
func done(state: String, amount: int) -> void:
	game.sponsor.busy = false
	note_ok = false
	if state=="granted":
		note_ok = change(amount)
		note = tr("COIN_FILLED").format({"n":amount}) if note_ok else tr("STORE_SAVE_FAIL")
		if note_ok and not game.sponsor.fall.is_empty():
			# 이어하기를 기다리던 화면으로 돌아간다. 사자마자 저절로 쓰지는 않는다.
			opened = false
			game.refresh_ui()
			game.sponsor_view.notice(tr("COIN_TOAST").format({"n":amount, "total":count()}))
			return
	else:
		note = {"pending":tr("COIN_PENDING").format({"n":amount}),"failed":tr("STORE_FAILED")}.get(state,"")
	update()
