extends RefCounted

# 시청권이 다 차면 휴대폰 알림으로 알린다. 차는 시각을 기기가 미리 알 수 있어서 서버 푸시(APNs) 대신 로컬 알림을 쓴다.
# 앱을 벗어날 때 예약하고 돌아오면 지우므로, 게임을 하는 동안에는 울리지 않는다.
const NATIVE := &"TelebeatNotices"   # scripts/ios/TelebeatNotices.h
const ID := "tickets_full"
const QUIET_FROM := 23   # 이 시각부터
const QUIET_TO := 8      # 이 시각까지는 울리지 않고 아침으로 미룬다

var game: BroadcastGame
var on := false
var native := Callable()   # (메서드, 인자 목록). 알림을 쓸 수 없는 기기에서는 비어 있다.

func _init(owner: BroadcastGame) -> void:
	game = owner
	if ClassDB.class_exists(NATIVE):
		native = func(method: StringName, args: Array): ClassDB.callv(&"class_call_static",[NATIVE,method]+args)
	elif OS.is_debug_build() and OS.has_feature("pc") and DisplayServer.get_name()!="headless":
		native = rehearse

# 맥 미리 보기용. 실제로 울리지 않고 예약 내용만 적는다.
func rehearse(method: StringName, args: Array) -> void:
	if method==&"ask":
		args[1].call_deferred("granted")
	elif method==&"plan":
		print("notice +%ds  %s / %s"%[args[3],args[1],args[2]])

func available() -> bool:
	return native.is_valid()

# 시청권 창의 스위치. 권한은 여기서 직접 켤 때만 묻는다.
func row(parent: Container) -> void:
	if not available():
		return
	var line := game.kit.menu_row(game.kit.row_group(parent),game.kit.MenuRow.Kind.SWITCH,tr("NOTICE_ROW"),"",toggle)
	line.turn(on)
	game.hud.ticket_notice = line
	if on:
		native.call(&"ask",[false,verify])

func toggle() -> void:
	if on:
		turn(false)
	else:
		native.call(&"ask",[true,answer])

func answer(state: String) -> void:
	if state=="granted":
		game.sponsor.ticket_note = ""
		turn(true)
		return
	game.sponsor.ticket_note = tr("NOTICE_DENIED")
	game.sponsor.ticket_note_ok = false
	game.tickets.update_modal()
	if state=="blocked":
		OS.shell_open("app-settings:")   # 한 번 거절하면 iOS가 다시 묻지 않는다. 설정 앱의 테레비트 화면을 연다.

# 그사이 휴대폰 설정에서 알림을 껐다면 스위치도 끈다.
func verify(state: String) -> void:
	if on and state!="granted":
		turn(false)

func turn(value: bool) -> void:
	on = value
	game.settings_view.save_settings()
	if game.hud.has("ticket_notice") and is_instance_valid(game.hud.ticket_notice):
		game.hud.ticket_notice.turn(on,game.stage.reduced)

# 앱을 벗어날 때마다 부른다. 같은 이름으로 예약하면 앞의 예약을 바꾼다.
func plan(now := int(Time.get_unix_time_from_system())) -> void:
	if not available() or not on:
		return
	var full := game.tickets.full_at(now)
	if full<=now:
		return
	var bias: int = Time.get_time_zone_from_system().bias*60
	var title := tr("NOTICE_FULL").format({"n":game.tickets.CAPACITY})
	native.call(&"plan",[ID,title,tr("NOTICE_FULL_BODY"),float(daytime(full,bias)-now)])

func clear() -> void:
	if available():
		native.call(&"clear",[ID])

# 밤이면 다음 아침 시각으로 옮긴다. bias는 협정 세계시와의 차이(초)다.
static func daytime(at: int, bias: int) -> int:
	var clock := posmod(at+bias,86400)
	if clock>=QUIET_FROM*3600:
		return at+86400-clock+QUIET_TO*3600
	if clock<QUIET_TO*3600:
		return at-clock+QUIET_TO*3600
	return at
