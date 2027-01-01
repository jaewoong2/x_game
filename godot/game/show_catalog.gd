extends RefCounted

# 트랙은 홈과 음원에서 공유한다. 저장 번호는 기존 백업과 호환해야 한다.
enum Kind { STANDARD, REMIX, ENCORE, STUDIO, CHERRY }
enum Track { PUDDING, OFFICE, MOCHI, PENGUIN, GIMBAP, REMIX, BLEEP, CAPTION, CUTIN, STUDIO_REMIX, EDIT, CAMERA }
const REGULAR := Track.REMIX
const CHANNELS := Track.BLEEP
const ENCORE := 6
const FIRST_DESK := 7
const GROUP_PHOTO := REGULAR
const REMIX_ART := GROUP_PHOTO + 1
const STUDIO_ART := REMIX_ART + 1
# 제작실 다이얼의 순서. 나중에 만든 방은 트랙 번호가 리믹스보다 크지만 리믹스가 늘 마지막 칸이다.
const DESK_TRACKS := [Track.BLEEP, Track.CAPTION, Track.CUTIN, Track.EDIT, Track.CAMERA, Track.STUDIO_REMIX]
const DESK_FILES := ["studio_show","caption_show","cutin_show","edit_show","camera_show","studio_remix"]
const DESK_TUNES := ["tune_studio","tune_caption","tune_cutin","tune_edit","tune_camera","tune_studio_remix"]
const DESKS := 6
const ROWS := FIRST_DESK + DESKS
const SPECIAL_TRACKS := [Track.REMIX, Track.BLEEP, Track.CAPTION, Track.CUTIN, Track.EDIT, Track.CAMERA, Track.STUDIO_REMIX]
const SPOTS := [Track.PUDDING,Track.OFFICE,Track.MOCHI,Track.PENGUIN,Track.GIMBAP,Track.OFFICE,Track.PENGUIN,Track.MOCHI]

static func desk_track(desk: int) -> int:
	return DESK_TRACKS[desk]

static func desk_index(track_id: int) -> int:
	return DESK_TRACKS.find(track_id)

# 저장 번호에는 앙코르가 따로 있고, 앨범에는 단체 사진이 따로 있다.
static func source_track(record_id: int) -> int:
	if record_id == ENCORE:
		return Track.REMIX
	return record_id - FIRST_DESK + CHANNELS if record_id >= FIRST_DESK else record_id

static func album_slot(track_id: int) -> int:
	return GROUP_PHOTO + 1 + SPECIAL_TRACKS.find(track_id)

static func album_track(slot: int) -> int:
	return SPECIAL_TRACKS[slot - GROUP_PHOTO - 1]

static func track(kind: Kind, channel: int, desk: int) -> int:
	if kind == Kind.CHERRY:
		return Track.PUDDING
	if kind == Kind.STUDIO:
		return desk_track(desk)
	return channel if kind == Kind.STANDARD else Track.REMIX

static func record(track_id: int) -> int:
	return FIRST_DESK + track_id - CHANNELS if track_id >= CHANNELS else track_id

static func prerequisite(record_id: int) -> int:
	if record_id == FIRST_DESK:
		return Track.MOCHI
	if record_id > FIRST_DESK:
		# 기존 해금 기록을 유지하도록 리믹스는 컷인실 다음에 연다.
		var id := source_track(record_id)
		return record(Track.CUTIN if id == Track.STUDIO_REMIX else desk_track(desk_index(id) - 1))
	return record_id - 1

static func previous_track(track_id: int) -> int:
	return source_track(prerequisite(record(track_id)))

static func art(track_id: int, ending: bool) -> int:
	if track_id < REGULAR:
		return track_id
	if not ending:
		return GROUP_PHOTO
	return REMIX_ART if track_id == Track.REMIX else STUDIO_ART

static func factory_layout(track_id: int) -> bool:
	return track_id == Track.GIMBAP
