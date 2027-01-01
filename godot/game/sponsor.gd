extends RefCounted

# 광고와 '광고 없애기'를 언제 보여 줄지 정한다. 그리기는 ui/sponsor_view.gd, SDK는 store_link.gd가 맡는다.
# 광고는 결과를 다 읽고 다음 방송으로 갈 때만 나온다. 방송, 연습, 결과를 가리지 않는다.
const Catalog = preload("res://game/show_catalog.gd")
const Track = Catalog.Track
const Link = preload("res://game/store_link.gd")
const Rehearsal = preload("res://game/store_rehearsal.gd")
const Cutoff = preload("res://game/cutoff.gd")
const Session = preload("res://game/session.gd")
const Mode = Session.Mode
const FREE := 3          # 처음 세 판은 광고가 없다
const EVERY := 2         # 그 뒤로는 두 판에 한 번
const GAP_MS := 100000   # 짧은 앙코르를 반복할 때만 막는다. 가장 짧은 방송 두 판(112초)보다 짧아야 한다.
const NOTICE := 1.2      # 단추를 누른 뒤 광고가 뜰 때까지. 연달아 누르던 손가락이 광고에 닿지 않게 한다.
const OFFER_FROM := 2    # 두 번째 광고부터 가격을 적은 한 줄로 광고 없애기를 권한다
const QUIET := 4         # 권한 줄에서 "다음에"를 고르면 광고 네 번 동안 권하지 않는다
const WORTH := 4         # 앙코르를 이만큼은 넘겨야 이어하기를 권한다

var game: BroadcastGame
var link: Link
var path := "user://sponsor.cfg"
var owned := false
var plays := 0        # 지금까지 마친 방송
var since := 0        # 마지막 광고 뒤에 마친 방송
var planned := false  # 이번 결과의 큰 단추가 광고를 알리는지. 알린 광고만 띄운다.
var seen := 0         # 지금까지 본 방송 사이 광고
var hush := 0         # 권하지 않고 지나갈 광고 수
var last_ad := 0      # 앱을 켠 때도 광고를 본 때처럼 센다
var step := ""        # 광고 앞은 before, 뒤는 after
var showing := ""     # 지금 떠 있는 광고
var go := Callable()  # 광고 뒤에 이어 갈 일
var next_id := 0      # 광고 뒤에 이어질 방송
var shop_back := Mode.HOME
var busy := false
var note := ""        # 구매 화면에서 결과를 알리는 한 줄
var revived := false  # 이번 앙코르에서 이미 이어 했는지
var fall := {}        # 앙코르가 끝난 자리
var still: Control    # 끝나는 순간의 화면. 이어 하지 않으면 '강제 종영'에 쓴다.

func _init(owner: BroadcastGame) -> void:
	game = owner
	attach(Rehearsal.new(game) if OS.is_debug_build() and DisplayServer.get_name()!="headless" else Link.new())

func attach(driver: Link) -> void:
	link = driver
	link.ad_closed.connect(ad_closed)
	link.ad_failed.connect(ad_failed)
	link.purchase_done.connect(purchase_done)
	link.ownership.connect(set_owned)
	if link.keeps:
		load_state()

func load_state() -> void:
	var file := ConfigFile.new()
	if FileAccess.file_exists(path) and file.load(path)==OK:
		owned = file.get_value("ads","owned",false)==true
		plays = maxi(0,int(file.get_value("ads","plays",0)))
		since = maxi(0,int(file.get_value("ads","since",0)))
		seen = maxi(0,int(file.get_value("ads","seen",0)))
		hush = maxi(0,int(file.get_value("ads","hush",0)))

func save_state() -> void:
	# 광고도 결제도 없는 빌드에서는 파일을 만들지 않는다.
	if not link.keeps or not (link.sells() or link.ready(Link.BREAK)):
		return
	var file := ConfigFile.new()
	file.set_value("ads","owned",owned)
	file.set_value("ads","plays",plays)
	file.set_value("ads","since",since)
	file.set_value("ads","seen",seen)
	file.set_value("ads","hush",hush)
	file.save(path)

# 직접 마친 방송만 센다. 다섯 편 이어서는 다섯 판이다.
func finished() -> void:
	planned = false
	if game.play.watch:
		return
	plays += game.scores.size()
	since += game.scores.size()
	planned = due()
	save_state()

# 못 한 판, 새로 열린 것이 있는 판, 박자가 밀린 판 뒤에는 미루고 다음에 다시 본다.
func due() -> bool:
	if owned or plays<=FREE or since<EVERY or Time.get_ticks_msec()-last_ad<GAP_MS or not link.ready(Link.BREAK):
		return false
	return not (game.play.watch or game.play.fell_at>=0 or game.result_view.flopped() or game.offbeat or game.fresh!="" or game.show_finale)

# 누르기 전에 광고가 있다고 단추에 적는다. 결과를 그린 뒤에 차례가 돼도 적지 않은 광고는 띄우지 않는다.
func caption(action: String) -> String:
	if not planned or owned:
		return action
	return "광고 보고 다음 방송" if action.begins_with("다음 방송") else "광고 보고 "+action

# 결과의 큰 단추만 여기를 지난다. 작은 글자인 다시 하기와 방송 선택에는 광고가 없다.
func leave(action: Callable) -> void:
	var promised := planned and not owned and link.ready(Link.BREAK)
	planned = false
	if not promised:
		action.call()
		return
	go = action
	next_id = upcoming(action)
	step = "before"
	game.sound.stop()
	game.screen = Mode.BREAK
	game.refresh_ui()
	await game.get_tree().create_timer(NOTICE).timeout
	if game.screen==Mode.BREAK and step=="before" and showing=="":
		showing = Link.BREAK
		link.show_ad(Link.BREAK)

func upcoming(action: Callable) -> int:
	if action.get_method()==&"next_desk":
		return game.picked()+1
	if game.remix_mode or game.studio_mode:
		return game.picked()
	var next := (game.channel+1)%Catalog.REGULAR
	if action.get_method()==&"retry":
		return next if game.scores.size()>1 else game.channel
	if game.channel==Track.GIMBAP and game.scores.size()==1 and game.records.unlocked(Track.REMIX):
		return Track.REMIX
	return next if game.records.unlocked(next) else game.channel

func upcoming_name() -> String:
	return "무한 앙코르" if game.encore_mode else game.show_data(next_id).short+(" 편" if next_id<Catalog.REGULAR else "")

func rest() -> void:
	since = 0
	last_ad = Time.get_ticks_msec()
	save_state()

func ad_closed(rewarded: bool) -> void:
	var kind := showing
	showing = ""
	if kind==Link.BREAK:
		seen += 1
		hush = maxi(0,hush-1)
		rest()
		if game.screen==Mode.BREAK:
			step = "after"
			game.refresh_ui()
	elif kind==Link.REVIVE and game.screen==Mode.OFFER:
		if rewarded:
			rest()
			revive()
		else:
			note = "끝까지 봐야 이어 할 수 있어요"
			game.refresh_ui()

# 광고를 띄우지 못한 것은 사용자의 잘못이 아니다. 기다리게 하지 않고 하던 일을 이어 간다.
func ad_failed() -> void:
	var kind := showing
	showing = ""
	if kind==Link.BREAK and game.screen==Mode.BREAK:
		resume()
	elif kind==Link.REVIVE and game.screen==Mode.OFFER:
		revive()

func resume() -> void:
	step = ""
	go.call()

# --- 앙코르 이어하기 ---

func can_revive(passed: int) -> bool:
	return not revived and passed>=WORTH and (owned or link.ready(Link.REVIVE))

func offer(passed: int, group: int, close: Callable) -> void:
	fall = {"passed":passed,"group":group,"close":close}
	note = ""
	still = Cutoff.new()
	still.setup(game)
	still.hide()
	still.set_process(false)
	game.add_child(still)
	game.effects.clear()
	game.sound.stop()
	game.screen = Mode.OFFER
	game.refresh_ui()

func accept() -> void:
	if showing!="":
		return
	if owned:
		revive()
		return
	showing = Link.REVIVE
	link.show_ad(Link.REVIVE)

# 틀린 구간의 시범부터 목숨 하나로 다시 한다.
func revive() -> void:
	revived = true
	drop_still()
	game.encore_lives = 1
	game.start_ms = roundi(game.play.bar_starts[fall.group])
	game.play.rewind(game.start_ms)
	game.count_in()

func decline() -> void:
	if showing!="":
		return
	game.screen = Mode.PLAY
	fall.close.call()

func take_still() -> Control:
	var shot := still
	still = null
	if shot:
		game.remove_child(shot)
		shot.show()
		shot.set_process(true)
	return shot

func drop_still() -> void:
	if still:
		still.queue_free()
		still = null

# --- 광고 없애기 ---

func on_sale() -> bool:
	return owned or link.sells()

# 첫 광고 뒤에는 고맙다고만 한다. 겪어 본 다음부터 가격과 함께 권하고, 거절하면 한동안 쉰다.
func suggests() -> bool:
	return not owned and link.sells() and link.price()!="" and seen>=OFFER_FROM and hush==0

func shop() -> void:
	shop_back = game.screen
	note = ""
	if link.price()=="":
		link.refresh()
	game.screen = Mode.SHOP
	game.refresh_ui()

func close_shop() -> void:
	if busy:
		return
	if shop_back==Mode.BREAK and not owned:
		hush = QUIET+1   # 다음 광고를 닫을 때 하나 준다
		save_state()
	game.screen = shop_back
	game.refresh_ui()

func buy() -> void:
	if busy or owned:
		return
	if link.price()=="":
		link.refresh()
		note = "스토어에 연결하고 있어요"
		game.refresh_ui()
		return
	wait_store(link.buy)

func restore() -> void:
	if not busy:
		wait_store(link.restore)

func wait_store(ask: Callable) -> void:
	busy = true
	note = ""
	game.refresh_ui()
	ask.call()

func purchase_done(state: String) -> void:
	busy = false
	# 취소는 사용자의 선택이므로 아무 말도 하지 않는다.
	note = {"pending":"결제가 승인되면 바로 광고가 사라져요","failed":"결제를 마치지 못했어요","none":"이 계정에는 구매 기록이 없어요"}.get(state,"")
	if state=="owned":
		set_owned(true)
	elif game.screen==Mode.SHOP:
		game.refresh_ui()

func set_owned(value: bool) -> void:
	owned = value
	if owned:
		note = ""   # 승인을 기다린다는 안내가 남지 않게 한다.
	save_state()
	if game.screen in [Mode.SHOP,Mode.SETTINGS] or game.screen==Mode.BREAK and step=="after" or game.screen==Mode.OFFER and showing=="":
		game.refresh_ui()
