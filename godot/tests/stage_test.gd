extends SceneTree

# 무대 연출만 검사한다. 판정과 화면 전환은 test.gd에서 확인한다.
const Round = preload("res://game/round.gd")
const Stage = preload("res://game/stage.gd")
const Cast = preload("res://game/cast.gd")
const Title = preload("res://game/title_stage.gd")
const Stars = preload("res://game/stars.gd")
const Rewards = preload("res://game/rewards.gd")
var checks := 0
var failed := 0

func _initialize():
	run.call_deferred()

func check(ok: bool, title: String):
	checks += 1
	if not ok:
		failed += 1
		printerr("실패  ",title)

func check_cues(stage, shows):
	var title := Title.new()
	title.size = Vector2(420,800)
	root.add_child(title)
	for ms in [0,250,499,500,900,1000,1250,1500,2000,31500,32000]:
		title.refresh(ms)
		var phase: int = ms%1000
		var expected := Stage.Chef.NOD if phase==500 else (Stage.Chef.READY if phase>=250 and phase<500 else Stage.Chef.WAIT)
		check(title.chef_frame()==expected and (title.pose().age==0)==(phase==500),"타이틀 준비와 접촉 %dms"%ms)
	title.reduced = true
	title.refresh(1500)
	check(title.chef_frame()==Stage.Chef.WAIT and title.t==Round.INTRO,"동작 줄이기 타이틀 정지")
	title.free()
	var manual := Round.new(shows[0])
	stage.setup(0,manual,true)
	for ms in [4000,4250,4500,5000,5250,5500]:
		stage.refresh(ms,manual.result(ms))
		var expected := Stage.Chef.PASS if ms==4000 else (Stage.Chef.WAIT if ms==5000 else (Stage.Chef.NOD if ms%1000==500 else Stage.Chef.READY))
		check(stage.chef_frame()==expected,"첫 구간을 놓쳐도 정시에 예고 %dms"%ms)
	for show in shows+[JSON.parse_string(FileAccess.get_file_as_string("res://game/remix.json"))]:
		var play := Round.new(show)
		var targets := {}
		var matched := true
		for n in play.notes:
			targets[n.at] = true
			var cue := Cast.cue_at(play,n.at)
			var expected := Cast.Cue.RELEASE if n.kind=="up" else (Cast.Cue.HOLD if n.kind=="down" else Cast.Cue.BEAT)
			matched = matched and cue==expected
			if play.channel_of(n.at-100)==play.channel_of(n.at):
				matched = matched and Cast.cue_at(play,n.at-100)=={"up":Cast.Cue.RELEASE_READY,"down":Cast.Cue.HOLD_READY,"tap":Cast.Cue.READY}[n.kind]
		check(matched,show.title+" 시범과 응답의 준비·접촉·떼기")
		var rests := true
		for slot in range(play.patterns.size()*16):
			var ms := roundi(play.intro_ms+slot*play.step_ms)
			if not targets.has(ms):
				rests = rests and Cast.cue_at(play,ms) not in [Cast.Cue.BEAT,Cast.Cue.RELEASE]
		check(rests,show.title+" 쉼에서 가짜 접촉 없음")

func check_rewards(shows):
	var stars := Stars.new()
	for sample in [[49.9,0],[50.0,1],[69.9,1],[70.0,2],[89.9,2],[90.0,3]]:
		stars.update_rating(sample[0])
		check(stars.count==sample[1],"시청률 %.1f%% 별 경계"%sample[0])
	for delay in [0,100]:
		var play := Round.new(shows[0])
		for n in play.notes:
			if not n.demo:
				play.tap(n.at+delay,1)
		var r := play.result()
		stars.update_rating(r.rating)
		check(stars.count==3 and Stars.accuracy(r)==100-delay and Stars.perfect(r)==(delay==0),"별과 정확도를 구분 %dms"%delay)
		play.penalties.append(play.ending_ms-1)
		check(not Stars.perfect(play.result()),"헛친 탭이 있으면 왕관 없음")
	stars.free()
	var rabbit := Rewards.rabbit()
	var crown := Rewards.crown()
	check(not rabbit.region.intersects(crown.region) and Rect2(Vector2.ZERO,rabbit.atlas.get_size()).encloses(rabbit.region.merge(crown.region)),"떡메 스티커와 왕관 영역")

func run():
	var shows = JSON.parse_string(FileAccess.get_file_as_string("res://game/shows.json"))
	var stage = Stage.new()
	stage.size = Vector2(420,800)
	root.add_child(stage)
	check_cues(stage,shows)
	check_rewards(shows)
	for name in ["office","penguin","rice","props","gimbap","mochi"]:
		var sheet = stage.cast.poses.get(name)
		check(sheet != null and sheet.tex != null and sheet.boxes.size() == 6 and sheet.feet.size() == 6,"원화 여섯 칸 "+name)
	for channel in 5:
		var play = Round.new(shows[channel],true)
		stage.setup(channel,play,true)
		if stage.cast.scenery:
			var tex: Texture2D = stage.cast.scenery
			var m: Array = stage.cast.marks
			var tall := tex.get_height()*420.0/tex.get_width()
			check(tall > 700 and m[0] > tex.get_height()*0.25 and m[0] < m[1] and m[1] < tex.get_height()*0.45,"%d번 배경의 비율과 가로선"%(channel+1))
		# 자동 보기의 60초를 4ms 간격으로 훑어 자세가 한 번에 튀지 않는지 본다.
		var before := Cast.motion(play,0)
		var worst := 0.0
		for t in range(4,60000,4):
			var now := Cast.motion(play,t)
			for key in ["lift","contact","w","miss"]:
				worst = maxf(worst,absf(now[key]-before[key]))
			before = now
		check(worst < 0.16,"%d번 방송의 자세가 이어진다 (최대 %.2f)"%[channel+1,worst])
		var hits := 0
		for n in play.notes:
			var p := Cast.motion(play,n.at)
			hits += int(p.contact > 0.99 and p.age == 0 or n.kind == "up" and p.age == 0)
		check(hits == play.notes.size(),"%d번 방송의 접점이 모든 박과 맞는다"%(channel+1))
		for still in [false,true]:
			stage.reduced = still
			for t in [0,4500,40500,55000,59000]:
				stage.refresh(t,play.result(t))
				await process_frame
	# 배경 소품에 쓴 위치가 남으면 바닥이 엉뚱한 곳에 그려진다. 그리기 중에만 부를 수 있어 신호로 확인한다.
	var probe := Control.new()
	root.add_child(probe)
	var cast = Cast.new(probe)
	var left := []
	probe.draw.connect(func():
		for channel in range(1,5):
			cast.use(channel)
			cast.backdrop(channel,55,256)
			left.append(cast.frame == Transform2D.IDENTITY))
	probe.queue_redraw()
	await process_frame
	await process_frame
	check(left.size() >= 4 and not left.has(false),"배경을 그린 뒤 바닥 위치로 돌아온다")
	probe.free()
	var manual = Round.new(shows[1])
	check(Cast.motion(manual,5240).miss > 0.9 and Cast.motion(manual,5000).miss == 0,"놓친 뒤에만 실패 자세")
	check(is_equal_approx(Cast.motion(manual,4875).lift,1),"반 박 전부터 예고")
	manual.tap(4920,1)
	check(Cast.motion(manual,4920).contact > 0.99 and Cast.motion(manual,5000).miss == 0,"일찍 맞혀도 누른 순간 반응")
	var pudding = Round.new(shows[0])
	stage.setup(0,pudding,true)
	stage.refresh(4730,pudding.result(4730))
	check(stage.pose().miss > 0.9,"푸딩도 놓치면 반응한다")
	stage.refresh(20730,pudding.result(20730))
	check(stage.pose(0).miss != stage.pose(1).miss,"두 접시는 놓친 쪽만 반응한다")
	var rice = Round.new(shows[2])
	var frame := func(play, ms): return Cast.mochi_frame(Cast.motion(play,ms))
	check(frame.call(rice,4880) == 1,"떡메는 박자 전에 들려 있다")
	check(frame.call(rice,4240) == 5,"놓치면 떡이 얼굴에 붙는다")
	rice.tap(5000,1)
	check(frame.call(rice,5050) == 2 and frame.call(rice,5200) == 4,"탭하면 쿵 치고 바로 튄다")
	check(Cast.toss_at(Cast.motion(rice,5115)) == 0 and Cast.toss_at(Cast.motion(rice,5188)) > 0.4 and Cast.toss_at(Cast.motion(rice,5262)) == 1,"튄 떡은 다음 떡메를 들기 전에 절구로 돌아온다")
	check(Cast.motion(rice,5200).stretch < 0,"탭에서는 떡이 늘어나지 않는다")
	# 6번째 묶음의 응답은 24~25초에 1초 동안 누른다.
	rice.tap(24000,1)
	check(absf(Cast.motion(rice,24500).stretch-0.5) < 0.01 and frame.call(rice,24500) == 3,"떡은 누른 시간만큼 늘어난다")
	rice.tap(24500,1,true)
	check(Cast.motion(rice,24510).stretch < 0,"일찍 떼면 늘어남이 멈춘다")
	var watched = Round.new(shows[2],true)
	check(frame.call(watched,24950) == 3 and frame.call(watched,25060) == 4,"떼는 박자에 떡이 떨어져 튄다")
	stage.free()
	print("무대 검사 %d개 중 %d개 실패"%[checks,failed])
	quit(1 if failed else 0)
