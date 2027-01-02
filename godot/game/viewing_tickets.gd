extends RefCounted

const Balance = preload("res://game/ticket_balance.gd")
const CAPACITY := Balance.CAPACITY
const INTERVAL := Balance.INTERVAL
const AD_REWARD := 1
const PACK_COUNT := 10
const AirButton = preload("res://game/air_button.gd")

var game: BroadcastGame
var last_second := -1
var modal_reason := ""
var modal_screen := -1
var prompt_token := 0
var dial_was_visible := false

func _init(owner: BroadcastGame) -> void:
	game = owner

func unlimited() -> bool:
	return game.sponsor!=null and game.sponsor.owned

func left(now := int(Time.get_unix_time_from_system())) -> int:
	return Balance.new(game.records.data,now).count

func can_play(now := int(Time.get_unix_time_from_system())) -> bool:
	return unlimited() or left(now)>0

func can_offer() -> bool:
	return game.sponsor!=null and game.sponsor.can_offer_tickets()

func next_in(now: int) -> int:
	if unlimited():
		return 0
	return maxi(0,Balance.new(game.records.data,now).next_at-now)

func full_at(now: int) -> int:
	return 0 if unlimited() else Balance.new(game.records.data,now).full_at()

func clock_text(seconds: int) -> String:
	return "%d:%02d"%[floori(seconds/60.0),seconds%60]

func summary_text(now := int(Time.get_unix_time_from_system())) -> String:
	if unlimited():
		return tr("TICKET_UNLIMITED")
	return tr("TICKET_COUNT").format({"n":int(left(now))})

# 잠금과 다운로드 검사를 마친 새 판에서만 호출한다. 자동 전환과 이어하기는 같은 판이다.
func spend() -> bool:
	var started := unlimited() or _change(-1)
	if started:
		game.coins.used = 0
	return started

func grant(amount: int) -> bool:
	return amount>0 and _change(amount)

func _change(amount: int) -> bool:
	var now := int(Time.get_unix_time_from_system())
	var records := game.records
	if records.load_error!=OK:
		records.save() # 읽기가 복구된 경우 디스크 잔액부터 확인한다.
		if records.save_error:
			game.hud.ticket_save_error = true
			refresh(now)
			return false
	var balance := Balance.new(records.data,now)
	var previous_count := balance.count
	var previous_due := balance.next_at
	if not balance.change(amount,now):
		refresh(now)
		return false
	balance.write(records.data)
	records.save()
	if records.save_error:
		balance.count = previous_count
		balance.next_at = previous_due
		balance.write(records.data)
		game.hud.ticket_save_error = true
		refresh(now)
		return false
	game.hud.erase("ticket_save_error")
	if amount>0:
		refresh(now)
	return true

# 같은 화면의 보조 링크는 큰 단추와 함께 잠그고 화면 읽기에도 비용을 알린다.
func guard(button: Button, action: Callable, note: Label = null, detail := "", show_balance := true) -> Button:
	if not game.hud.has("ticket_buttons"):
		game.hud.ticket_buttons = []
	game.hud.ticket_buttons.append({"button":button,"note":note,"detail":detail,"show_balance":show_balance})
	button.pressed.connect(start.bind(button,action))
	refresh()
	return button

func attach(button: Button, action: Callable, icon := AirButton.Icon.RETRY, detail := "") -> Button:
	var note := game.kit.button_note(button,"")
	if detail.is_empty():
		game.kit.button_icon(button,icon,-9)
	return guard(button,action,note,detail)

func replay_link(button: Button, action: Callable) -> Button:
	var note := game.kit.button_note(button,"")
	note.add_theme_font_size_override("font_size",13)
	note.offset_top = -21
	note.offset_bottom = -5
	return guard(button,action,note,"",false)

# 방송을 시작할 수 없고 충전 수단도 없을 때만 같은 자리에 구간 연습을 올린다.
# 충전 순간에는 새로 그리지 않고 원래 버튼들을 복원한다.
func offer_practice(rect: Rect2, group: int, paid: Array, alternate: Button = null) -> void:
	if alternate:
		paid.append(alternate)
		game.hud.watch_free = game.kit.small_link(tr("MENU_DEMO"),alternate.get_rect(),game.begin.bind(true))
	var caption := tr("TICKET_PRACTICE").format({"n":group+1})
	var free := game.kit.button(caption,rect,game.review_view.practice.bind(group),game.RED,23)
	game.hud.free_practice = free
	game.hud.replaced = paid
	game.hud.refill = game.kit.button_note(free,"")
	game.kit.button_icon(free,AirButton.Icon.PLAY,-9)
	refresh()

func refresh(now := int(Time.get_unix_time_from_system())) -> void:
	last_second = now
	var inf := unlimited()
	var count := left(now)
	var wait := next_in(now)
	var time := clock_text(wait)
	var countdown := time.lpad(5,"0") if wait>0 else ""
	var offer := can_offer()
	var empty := not inf and count==0
	var failed: bool = game.hud.get("ticket_save_error",false)
	var has_clock := game.hud.has("ticket_clock")
	if has_clock:
		var clock: Label = game.hud.ticket_clock
		clock.visible = wait>0
		clock.text = countdown
		game.hud.settings.accessibility_description = tr("TICKET_NEXT_A11Y").format({"time":time}) if wait>0 else ""
	if game.hud.has("free_practice"):
		var show_practice := empty and not offer
		game.hud.free_practice.visible = show_practice
		if game.hud.has("watch_free"):
			game.hud.watch_free.visible = show_practice
		game.hud.refill.text = tr("TICKET_CHARGING") if has_clock else tr("TICKET_ZERO_AFTER").format({"time":time})
		game.hud.free_practice.accessibility_name = game.hud.free_practice.text+" · "+game.hud.refill.text
		for item in game.hud.replaced:
			item.visible = not show_practice
	for item in game.hud.get("ticket_buttons",[]):
		var b: Button = item.button
		var detail: String = item.detail
		var note: Label = item.note
		b.disabled = empty and not offer
		b.self_modulate.a = 0.65 if b.disabled else (0.72 if empty else 1.0)
		var cost := ""
		if inf:
			cost = tr("TICKET_PASS") if b.size.x==0 or b.size.x>=150 else tr("TICKET_UNLIMITED")
		elif empty and has_clock:
			cost = tr("TICKET_ZERO_TAP") if offer else tr("TICKET_CHARGING")
			if not offer and game.screen in [game.Mode.ARCADE,game.Mode.CINEMA]:
				cost = tr("TICKET_AUTO_FREE").format({"cost":cost})
		elif empty:
			if offer:
				if b.size.x>=240:
					cost = tr("TICKET_ZERO_TAP_TIME").format({"time":time})
				elif b.size.x==0 or b.size.x>=150:
					cost = tr("TICKET_ZERO_REFILL").format({"time":time})
				else:
					cost = tr("TICKET_REFILL").format({"time":time})
			else:
				if b.size.x>=240:
					cost = tr("TICKET_ZERO_WAIT").format({"time":time})
				elif b.size.x==0 or b.size.x>=150:
					cost = tr("TICKET_ZERO_REFILL").format({"time":time})
				else:
					cost = tr("TICKET_REFILL").format({"time":time})
		elif failed:
			cost = tr("TICKET_SAVE_FAIL") if b.size.x==0 or b.size.x>=150 else tr("TICKET_SAVE_FAIL_SHORT")
		elif not item.show_balance:
			cost = tr("TICKET_COST")
		else:
			cost = tr("TICKET_COST_LEFT").format({"n":count})
			if not has_clock and wait>0 and b.size.x>=240:
				cost = tr("TICKET_NEXT_REFILL").format({"cost":cost, "time":time})
		if note:
			if inf:
				if detail:
					note.add_theme_font_size_override("font_size",14)
					note.text = detail
				else:
					note.text = cost
			elif detail and not empty and not failed:
				note.add_theme_font_size_override("font_size",14)
				note.text = detail+" · "+(cost if has_clock else tr("TICKET_COST"))
			else:
				note.text = cost
		b.accessibility_name = b.text+" · "+(detail+" · " if detail else "")+cost
	if game.hud.has("ticket_row"):
		var title := tr("TICKET_MANAGE")
		if wait>0:
			title += " (%s)"%countdown
		game.hud.ticket_row.show_state(summary_text(now),title)
	if modal_open():
		game.sponsor_view.refresh_ticket_modal(now)

func tick() -> void:
	var now := int(Time.get_unix_time_from_system())
	if now!=last_second:
		refresh(now)

func start(button: Button, action: Callable) -> void:
	# 같은 프레임에 들어온 이전 화면의 두 번째 입력도 무시한다.
	if not button.is_inside_tree() or not game.ui.is_ancestor_of(button):
		return
	refresh()
	if can_play():
		if not button.disabled:
			action.call()
	elif can_offer():
		open_modal("empty")

# --- 시청권 충전·관리 모달 ---

func modal_open() -> bool:
	return modal_reason!="" and game.hud.has("ticket_modal") and is_instance_valid(game.hud.ticket_modal)

func on_ui_refresh(screen: int) -> void:
	prompt_token += 1
	if modal_reason!="" and modal_screen!=screen:
		modal_reason = ""
		modal_screen = -1
		dial_was_visible = false
		game.sponsor.ticket_note = ""
		game.sponsor.ticket_note_ok = false

func restore_modal() -> void:
	if modal_reason!="" and modal_screen==game.screen:
		mount_modal(false)

func open_modal(reason := "empty") -> void:
	if reason=="empty" and (can_play() or not can_offer()):
		return
	if game.sponsor.showing!="":
		return
	# 직접 연 창을 닫은 직후 예약된 자동 안내가 다시 뜨지 않게 한다.
	prompt_token += 1
	game.kit.close_list()
	modal_reason = reason
	modal_screen = game.screen
	game.sponsor.ticket_note = ""
	game.sponsor.ticket_note_ok = false
	mount_modal(true)

func mount_modal(animate := true) -> void:
	clear_modal_view()
	if not dial_was_visible and game.dial.visible:
		dial_was_visible = true
		game.dial.let_go()
		game.dial.hide()
	game.sponsor_view.ticket_modal(modal_reason,animate)
	refresh()

func update_modal() -> void:
	if modal_reason!="" and modal_screen==game.screen:
		mount_modal(false)
	else:
		refresh()

func close_modal(force := false) -> bool:
	if modal_reason=="":
		return false
	if not force and (game.sponsor.busy or game.sponsor.showing!=""):
		return true
	modal_reason = ""
	modal_screen = -1
	game.sponsor.ticket_note = ""
	game.sponsor.ticket_note_ok = false
	clear_modal_view()
	if dial_was_visible:
		dial_was_visible = false
		game.dial.visible = game.has_dial()
	refresh()
	return true

func clear_modal_view() -> void:
	if game.hud.has("ticket_modal"):
		if is_instance_valid(game.hud.ticket_modal):
			game.hud.ticket_modal.hide()
			game.hud.ticket_modal.queue_free()
		for key in ["ticket_modal","ticket_card","ticket_ad","ticket_pack","ticket_remove_ads","ticket_close","ticket_count","ticket_timer","ticket_meter","ticket_preview","ticket_note","ticket_notice"]:
			game.hud.erase(key)

# 결과 화면에 시청권 0장으로 들어오면 점수를 잠깐 보여 준 뒤 충전 창을 띄운다.
func prompt_if_empty(delay := 0.55) -> void:
	if can_play() or not can_offer() or modal_open() or game.sponsor.busy or game.sponsor.showing!="":
		return
	var token := prompt_token
	var target_screen := game.screen
	if delay<=0.0 or game.stage.reduced:
		open_modal("empty")
		return
	game.get_tree().create_timer(delay).timeout.connect(func():
		if not is_instance_valid(game) or not game.is_inside_tree():
			return
		if prompt_token==token and game.screen==target_screen and not can_play() and can_offer() and not modal_open() and not game.sponsor.busy and game.sponsor.showing=="":
			open_modal("empty"))
