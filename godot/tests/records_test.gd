extends SceneTree

const Records = preload("res://game/records.gd")
const Round = preload("res://game/round.gd")
const Backup = preload("res://game/backup.gd")
const Extras = preload("res://game/extras.gd")
var checks := 0
var failed := 0

func check(ok: bool, title: String):
	checks += 1
	if not ok:
		failed += 1
		printerr("실패  ",title)

func _initialize():
	var path := "user://records-%d.cfg"%Time.get_ticks_usec()
	var rec := Records.new(path)
	var play := Round.new({"patterns":"0"})
	play.tap(play.notes[1].at,1)
	rec.path = path+"/missing.cfg"
	rec.record(0,play)
	check(rec.save_error and rec.best(0)==100,"쓰지 못한 기록은 메모리에서 보존")
	rec.path = path
	rec.record(0,play)
	check(not rec.save_error and Records.new(path).best(0)==100,"다음 방송에서 다시 저장")
	rec.path = path+"/missing.cfg"
	rec.record_encore(17,2)
	check(rec.save_error,"앙코르 저장 실패 표시")
	rec.path = path
	rec.record_encore(1,1)
	check(not rec.save_error and Records.new(path).best(6,"bars")==17,"신기록이 없어도 앙코르 저장 재시도")
	rec.data.clear()
	rec.load_error = ERR_FILE_CANT_READ
	rec.record(7,play)
	check(not rec.save_error and rec.best(0)==100 and rec.best(7)==100,"읽기 오류 복구 시 이전 기록과 합치기")
	var game := {"records":rec}
	var copy := path+".json"
	check(Extras.transfer(game,"backup",copy).contains("백업했어요"),"기록 파일 내보내기")
	rec.data.clear()
	rec.data.set_value("6","bars",25)
	check(Extras.transfer(game,"restore",copy).contains("반영했어요"),"기록 파일 가져오기")
	check(rec.best(0,"crown") and rec.best(6,"bars")==25 and Records.new(path).best(7)==100,"왕관과 특집 기록 복원, 높은 점수 유지")
	var doc = JSON.parse_string(Backup.encode(rec))
	check(not doc.has("pro") and doc.hanip==1 and doc.records.size()==Backup.ROWS,"일반 기록은 전체 행을 pro 키 없이 내보내기")
	var restored := Records.new(path+".pro")
	var previous := {"hanip":1,"records":doc.records.slice(0,11)}
	check(not restored.pro_unlocked() and Backup.merge(restored,JSON.stringify(previous)) and restored.pro_unlocked(),"일반 11줄 복원과 프로 해금")
	restored.data.clear()
	var old := {"hanip":1,"records":doc.records.slice(0,8)}
	old.records[0] = {}
	old.records[7] = {"rating":89.9}
	check(Backup.merge(restored,JSON.stringify(old)) and not restored.pro_unlocked(),"8줄 제작실 89.9%는 잠김")
	old.records[7].rating = 90
	check(Backup.merge(restored,JSON.stringify(old)) and restored.pro_unlocked(),"제작실 별 셋으로도 해금")
	restored.data.clear()
	restored.record(0,Round.new({"patterns":"0"},true),true)
	restored.record(0,Round.new({"patterns":"0"},false,0),true)
	check(not JSON.parse_string(Backup.encode(restored)).has("pro"),"시범과 연습은 프로 기록 없음")
	restored.record(0,play,true)
	var copy_pro := Backup.encode(restored)
	var exported = JSON.parse_string(copy_pro)
	check(exported.pro.size()==Backup.ROWS and exported.pro[0].pro_rating==100 and exported.pro[0].pro_crown and not exported.records[0].has("pro_rating"),"일반 행을 바꾸지 않고 프로 성적 별도 저장")
	check(Records.new(restored.path).best(0,"pro_exact")==1 and restored.best(0,"crown") and restored.best(0)==100,"프로와 기본 기록 함께 저장")
	restored.data.clear()
	check(Backup.merge(restored,copy_pro) and restored.best(0,"pro_crown") and restored.best(0,"pro_exact")==1,"프로 백업 복원")
	check(Backup.merge(restored,JSON.stringify(old)) and restored.best(0,"pro_crown"),"8줄 백업이 프로 기록 보존")
	restored.data.set_value("0","pro_exact",2)
	restored.data.set_value("0","exact",2)
	check(Backup.merge(restored,copy_pro) and restored.best(0,"pro_exact")==2,"프로 항목별 최댓값 병합")
	for bad in [{"pro_rating":101},{"pro_rating":-1},{"pro_rating":"90"},{"pro_exact":0.5},{"pro_exact":2},{"pro_crown":1},{"pro_crown":true,"pro_rating":99},{"rating":100}]:
		var invalid = JSON.parse_string(copy_pro)
		invalid.records[1].rating = 90
		invalid.pro[0].merge(bad,true)
		check(not Backup.merge(restored,JSON.stringify(invalid)) and restored.best(1)==0,"위조 거부 및 일반 기록 원자성 "+str(bad))
	for value in [null,{},[],[1]]:
		exported.pro = value
		check(not Backup.merge(restored,JSON.stringify(exported)),"pro 배열 형식과 길이 검사 "+str(value))
	exported = JSON.parse_string(copy_pro)
	exported.pro[6] = {"pro_rating":80}
	check(not Backup.merge(restored,JSON.stringify(exported)),"앙코르 행에 프로 기록 금지")
	doc.records[1].rating = 90
	doc.records[7].rating = 101
	check(not Backup.merge(rec,JSON.stringify(doc)) and rec.best(1)==0,"잘못된 파일은 일부도 반영하지 않음")
	for file in [path,copy,restored.path]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("저장·복원 검사 %d개 중 %d개 실패"%[checks,failed])
	quit(1 if failed else 0)
