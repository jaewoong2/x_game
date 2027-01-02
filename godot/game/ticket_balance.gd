extends RefCounted

# 모든 시청권을 한 잔액으로 관리한다. 5장은 자동 충전이 멈추는 수량이다.
const CAPACITY := 5
const INTERVAL := 10*60
var count: int
var next_at: int

# 마지막 저장 이후 지난 충전 횟수를 반영한다. 조회만으로는 저장 파일을 바꾸지 않는다.
func _init(data: ConfigFile, now: int) -> void:
	count = maxi(0,int(data.get_value("tickets","count",CAPACITY)))
	next_at = 0
	if count>=CAPACITY:
		return
	next_at = int(data.get_value("tickets","next_at",0))
	if next_at<=0:
		next_at = now+INTERVAL
	elif now>=next_at:
		var gained := 1+floori(float(now-next_at)/INTERVAL)
		count = mini(CAPACITY,count+gained)
		next_at = 0 if count==CAPACITY else next_at+gained*INTERVAL

# 5장이 모두 차는 시각. 이미 찼으면 0이다.
func full_at() -> int:
	return 0 if count>=CAPACITY else next_at+(CAPACITY-count-1)*INTERVAL

func change(amount: int, now: int) -> bool:
	if count+amount<0:
		return false
	count += amount
	if count>=CAPACITY:
		next_at = 0
	elif next_at==0:
		next_at = now+INTERVAL
	return true

func write(data: ConfigFile) -> void:
	data.set_value("tickets","count",count)
	data.set_value("tickets","next_at",next_at)

# 이전 버전의 완충 시각과 별도 적립분은 최초 변환 때만 읽는다.
static func migrate(data: ConfigFile, now: int) -> bool:
	if not data.has_section_key("retry","full_at") and not data.has_section_key("retry","bonus"):
		return false
	if not data.has_section_key("tickets","count"):
		var full_at := int(data.get_value("retry","full_at",0))
		var missing := clampi(ceili(float(full_at-now)/INTERVAL),0,CAPACITY)
		var count_before := CAPACITY-missing+maxi(0,int(data.get_value("retry","bonus",0)))
		var due := full_at-(missing-1)*INTERVAL if count_before<CAPACITY else 0
		data.set_value("tickets","count",count_before)
		data.set_value("tickets","next_at",due)
	for key in ["full_at","bonus"]:
		if data.has_section_key("retry",key):
			data.erase_section_key("retry",key)
	return true
