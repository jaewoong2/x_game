extends SceneTree

# 무대 연출만 검사한다. 판정과 화면 전환은 test.gd에서 확인한다.
const Round = preload("res://game/round.gd")
const Stage = preload("res://game/stage.gd")
const Kitchen = preload("res://game/kitchen.gd")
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
	var pudding := Round.new(shows[0])
	stage.setup(0,pudding,true)
	for i in pudding.patterns.size():
		var start := roundi(pudding.bar_starts[i])
		var end := roundi(pudding.bar_starts[i]+pudding.bar_spans[i])
		for at in [start,end-1]:
			stage.refresh(at,pudding.result(at))
			check(pudding.group_of(at)==i and stage.twins_on()==(i>=4 and i<10),"100 BPM %d구간 접시 경계 %dms"%[i+1,at])
		if i>=12:
			var handoff := roundi(pudding.bar_starts[i]+2*pudding.beat_ms)
			stage.refresh(handoff-340,pudding.result(handoff-340))
			check(stage.chef_frame()==Stage.Chef.PASS and pudding.is_responding(handoff) and not pudding.is_responding(handoff-1),"%d구간 2박 손짓과 차례"%[i+1])
	# 시각을 읽기 쉽게 120 BPM으로 본다. 방송마다 다른 빠르기는 아래에서 모든 박을 훑는다.
	var manual := Round.new(shows[0].merged({"bpm":120},true))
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
		for slot in range(roundi((play.ending_ms-play.intro_ms)/play.step_ms)):
			var ms := roundi(play.intro_ms+slot*play.step_ms)
			if not targets.has(ms):
				rests = rests and Cast.cue_at(play,ms) not in [Cast.Cue.BEAT,Cast.Cue.RELEASE]
		check(rests,show.title+" 쉼에서 가짜 접촉 없음")

func check_twists(stage, shows):
	var pudding := Round.new(shows[0],false,4)
	stage.setup(0,pudding,true)
	var hit: int = pudding.notes[2].at
	stage.t = hit
	var start: Vector2 = stage.cherry_at(400)
	pudding.tap(hit,1)
	stage.t += 105
	check(stage.cherry_at(400).y<start.y-60,"쌍둥이 푸딩을 치면 체리가 뜬다")
	stage.t += 105
	check(absf(stage.cherry_at(400).x-start.x)>100,"반 박 안에 건너편에 착지")
	pudding.rewind(pudding.start)
	check(stage.cherry_at(400).is_equal_approx(start),"되감기 후 놓친 박은 체리 이동 없음")
	var office := Round.new(shows[1])
	var fake := office.turn_at(4)+roundi(2*office.step_ms)
	check(Cast.twist(office,fake,1,false)==1 and Cast.cue_at(office,fake)==Cast.Cue.REST and Cast.twist(office,fake,1,true)==0,"눈만 감는 박은 쉼, 동작 줄이기에서는 생략")
	var penguins := Round.new(shows[3])
	var at := penguins.turn_at(4)
	for i in 5:
		var when := at+roundi((i-2)*penguins.step_ms*0.32)
		check(Cast.relay(penguins,when)[i]==1 and (i!=2 or Cast.cue_at(penguins,when)==Cast.Cue.BEAT),"펭귄 %d번째 박수 순서"%(i+1))
	var knife := Round.new(shows[4])
	var rest := knife.turn_at(9)+roundi(4*knife.step_ms)
	check(Cast.twist(knife,rest,4,false)==1 and Cast.cue_at(knife,rest)==Cast.Cue.REST and Cast.twist(knife,rest+235,4,false)==0,"김밥은 연타 뒤 쉼표에서만 칼을 눕힌다")

func check_impact(stage, shows):
	var regular: Array = shows + [JSON.parse_string(FileAccess.get_file_as_string("res://game/remix.json"))]
	for show in regular:
		var play := Round.new(show)
		var last: Dictionary = play.notes.back()
		check(play.bar_steps.size()==16 and play.bar_steps.slice(0,12).count(8)==12
			and play.bar_steps.slice(12).count(4)==4 and absf(play.end-120*play.beat_ms)<2,
			show.short+" 4박 열두 구간과 2박 네 구간, 총 120박")
		check(play.finish_ms==last.at and last.kind=="tap" and not last.demo
			and last.at-play.notes[-2].at>300 and not play.quiet(last.at-290,30),
			show.short+" 피니시 300ms 안에 다른 박과 대사 없음")
		var part := Round.new(show,false,15)
		check(part.finish_ms==last.at and part.notes.back().order==last.order
			and Round.new(show,false,14).finish_ms<0,show.short+" 피니시는 마지막 구간 연습에만 유지")

	var play := Round.new({"patterns":"02"})
	stage.setup(0,play,true)
	var note: Dictionary = play.notes[2]
	var at: int = note.at
	for delay in [-56,-55,0,55,56]:
		play.rewind(0)
		var hit: int = at+delay
		var exact := absi(delay)<=55
		play.tap(hit,1)
		var p := Cast.motion(play,hit+20)
		stage.refresh(hit+20,play.result(hit+20))
		check(p.exact==exact and stage.pose().exact==exact and p.age==20 and p.held==(60 if exact else 20)
			and play.result(hit+20).exact==int(exact),"칼박 경계 %dms와 두 무대의 실제 반동 시각"%delay)
		check(not Cast.motion(play,hit+20,true).exact and Cast.motion(play,hit+20,true).held==20,
			"동작 줄이기에서 자세 유지와 섬광 끄기 %dms"%delay)
	check(Cast.pose_age(0,true)==60 and Cast.pose_age(41,true)==60 and Cast.pose_age(65,true)>60
		and Cast.pose_age(110,true)==110,"칼박은 정점 42ms 유지 후 110ms에 실제 시각으로 복귀")
	play.rewind(0)
	check(not note.has("exact") and not Cast.motion(play,at).exact and not Cast.motion(play,2000).exact
		and not Cast.motion(Round.new({"patterns":"02"},true),at).exact,"되감기, 시범, 자동 보기에는 칼박 효과 없음")
	stage.mistake_ms = at+121
	stage.refresh(at+140,play.result(at+140))
	check(stage.reaction(Cast.Cue.REST)==-1 and stage.reaction(Cast.Cue.READY)==0,"쉬는 때만 당황하고 다음 예고는 보존")
	play.tap(at+500,1)
	stage.refresh(at+640,play.result(at+640))
	check(stage.reaction(Cast.Cue.REST)==1,"실수 다음 박 성공 시 안도")
	stage.refresh(at+801,play.result(at+801))
	check(stage.reaction(Cast.Cue.REST)==0,"복귀 후 300ms에 평소 모습으로")
	stage.mistake_ms = -10000
	for count in [0,10,14,15,24,25,35,0]:
		var r := play.result(at)
		r.combo = count
		stage.refresh(at,r)
		check(stage.light_level()==(2 if count>=25 else (1 if count>=15 else 0)),"조명 전환과 초기화 %d콤보"%count)
	var full := Round.new(shows[0])
	var recent := -10000
	for n in full.notes:
		if n.demo:
			continue
		full.tap(n.at,1)
		if n.order+1 in [15,25]:
			recent = n.at
		if n.order+1 in [14,15,16,24,25,26]:
			check(full.result(n.at).fever==recent,"피버 진입 시각 %d콤보"%(n.order+1))
	var fever := play.result(at)
	fever.combo = 35
	stage.refresh(at,fever)
	check(stage.beat_pulse()==1.0,"조명은 정박에서 가장 밝음")
	stage.refresh(at+375,fever)
	check(stage.beat_pulse()==0.0,"조명은 다음 정박 전 가라앉음")
	stage.refresh(play.ending_ms,fever)
	check(stage.light_level()==0,"결말에서는 조명 종료")

# 조명은 결과를 읽기만 하고, 피버에서 켜지고 끊기면 돌아온다. 동작 줄이기에서는 색만 바꾼다.
func check_lighting(stage, shows):
	var play := Round.new(shows[0])
	for n in play.notes:
		if not n.demo:
			play.tap(n.at,1,n.kind=="up")
	stage.setup(0,play,true)
	check(stage.material==stage.lighting.material,"정규 방송은 조명 셰이더 사용")
	var before := JSON.stringify(play.result())
	var at: int = play.result().fever-2000
	var calm := play.result(at)
	calm.combo = 0
	var hot := calm.duplicate()
	hot.combo = 15
	hot.fever = at+100
	var value := func(name): return stage.lighting.material.get_shader_parameter(name)
	stage.refresh(at,calm)
	stage.lighting.update(stage)
	check(value.call("night")==0.0 and value.call("gold")==0.0,"평소에는 밝은 무대")
	stage.refresh(at+100,hot)
	stage.lighting.update(stage)
	check(value.call("night")==1.0 and value.call("spread")==0.0 and not stage.lighting.dark(),"15콤보에 주인공부터 밤이 퍼짐")
	stage.refresh(at+400,hot)
	stage.lighting.update(stage)
	check(value.call("spread")>400 and stage.lighting.dark(),"0.3초 뒤 글자를 밝게 전환")
	hot.combo = 25
	for step in range(500,900,100):
		stage.refresh(at+step,hot)
		stage.lighting.update(stage)
	check(value.call("gold")==1.0,"25콤보에 황금시간대")
	for step in range(900,1300,100):
		stage.refresh(at+step,calm)
		stage.lighting.update(stage)
	check(value.call("night")==0.0 and value.call("gold")==0.0,"끊기면 0.3초 안에 평소 무대")
	stage.reduced = true
	stage.refresh(at+1300,hot)
	stage.lighting.update(stage)
	check(value.call("bounce")==0.0 and value.call("beat")==0.0 and value.call("pulse")==0.0 and value.call("ripple").w==0.0
		and value.call("spread")==stage.lighting.FAR and value.call("ring")==stage.lighting.FAR,"동작 줄이기에서는 흔들림, 점멸, 출렁임 없음")
	stage.reduced = false
	stage.refresh(at-3000,calm)
	stage.lighting.update(stage)
	check(value.call("night")==0.0,"되감으면 조명도 바로 되돌림")
	check(JSON.stringify(play.result())==before,"조명은 판정과 점수를 바꾸지 않음")
	stage.refresh(at,hot)
	stage.lighting.update(stage)
	stage.refresh(at+50,calm)
	stage.lighting.update(stage)
	check(stage.lighting.broke_at==at+50 and stage.lighting.broke_many==8 and value.call("dip")==1.0,"콤보가 끊기면 조명이 나가고 소품이 떨어짐")
	stage.refresh(at+350,calm)
	stage.lighting.update(stage)
	check(value.call("dip")==0.0,"나간 조명은 0.3초 안에 돌아옴")
	stage.refresh(at-3000,calm)
	stage.lighting.update(stage)
	check(stage.lighting.broke_at<0,"되감으면 떨어지던 소품도 지움")
	var desk: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/caption_show.json"))
	var fresh := Stage.new()
	fresh.size = Vector2(420,800)
	root.add_child(fresh)
	fresh.setup(Stage.StudioCast.Track.CAPTION,Round.new(desk),true)
	check(fresh.studio_cast.buzzer!=null and fresh.material==fresh.lighting.material,"자막실에 바로 들어가도 손 그림과 조명 준비")
	fresh.free()
	stage.setup(0,Round.new(shows[0],true),true)
	stage.refresh(20000,stage.play.result(20000))
	stage.lighting.update(stage)
	check(value.call("show")==0.0 and value.call("night")==0.0,"자동 보기에는 차례 조명과 피버 없음")

# 푸딩 편의 결말은 음악의 마지막 네 음에 맞춘다.
func check_pudding_end(shows):
	var stage := Stage.new()
	stage.size = Vector2(420,800)
	root.add_child(stage)
	var play = Round.new(shows[0],true)
	stage.setup(0,play,true)
	var at := func(beats: float):
		stage.refresh(play.ending_ms+roundi(beats*play.beat_ms),play.result(play.ending_ms))
		stage.lighting.update(stage)
	var value := func(key): return stage.lighting.material.get_shader_parameter(key)
	stage.refresh(play.ending_ms-1,play.result(play.ending_ms-1))
	check(not stage.pudding_end(),"마지막 응답까지는 결말이 아님")
	at.call(1.7)
	check(value.call("dip")>0.5 and stage.lighting.gold==0.0,"짠! 앞의 한 박은 어두움")
	at.call(2.05)
	check(value.call("dip")==0.0 and value.call("ring")<200.0,"짠! 하고 조명이 퍼짐")
	at.call(2.6)
	at.call(3.0)
	check(stage.lighting.gold==1.0 and stage.lighting.turn==1.0,"황금 조명이 탑을 비춤")
	var center := Vector2(210,500)
	# tower는 실제로 그리므로 무대의 draw 신호 안에서만 호출한다.
	var positions: Array[Transform2D] = []
	stage.draw.connect(func():
		positions.append(Kitchen.tower(stage,1.0,false,center,1.0))
		positions.append(Kitchen.tower(stage,4.0,true,center,1.0)),CONNECT_ONE_SHOT)
	stage.queue_redraw()
	await process_frame
	await process_frame
	check(positions.size()==2 and positions[0].origin.distance_to(center+Vector2(141,-8))<1.0,"체리는 접시에서 출발")
	var seat := positions[1] if positions.size()==2 else Transform2D.IDENTITY
	check(absf(seat.origin.x-(center.x-16))<1.0 and seat.origin.y<center.y-250,"체리는 탑 꼭대기에 앉음")
	check(Kitchen.TOWER[0]<242*0.65 and Kitchen.TOWER[1]<Kitchen.TOWER[0]*0.65,"푸딩은 아래 캐러멜 윗면보다 좁음")
	stage.free()

# 모든 방송이 마지막 네 음에 맞춰 끝난다.
func check_closing(shows):
	var Cast = preload("res://game/cast.gd")
	var stage := Stage.new()
	stage.size = Vector2(420,800)
	root.add_child(stage)
	for channel in shows.size():
		var play = Round.new(shows[channel],true)
		stage.setup(channel,play,true)
		stage.refresh(play.ending_ms-1,play.result(play.ending_ms-1))
		check(not stage.closing(),"%d번 방송의 마지막 응답은 결말이 아님"%channel)
		var at := func(beats: float) -> Dictionary:
			stage.refresh(play.ending_ms+ceili(beats*play.beat_ms),play.result(play.ending_ms))
			stage.lighting.update(stage)
			return Cast.closing(play,stage.end_beats(),false)
		check(stage.closing()==false and at.call(0.0).age<=1 and stage.closing(),"%d번 방송의 첫 음에 동작"%channel)
		for knock in Kitchen.KNOCKS:
			check(at.call(knock).age<=1,"%d번 방송의 %.1f박에 동작"%[channel,knock])
		var rest: Dictionary = at.call(1.7)
		check(rest.cue==Cast.Cue.READY and rest.lift>0.3 and stage.lighting.material.get_shader_parameter("dip")>0.5,"%d번 방송은 짠! 앞에서 숨을 죽임"%channel)
		at.call(2.6)
		at.call(3.0)
		check(stage.lighting.gold==1.0,"%d번 방송의 마지막은 황금 조명"%channel)
	var still: Dictionary = Cast.closing(Round.new(shows[1],true),4.0,true)
	check(still.lift==0.0 and still.contact==0.0 and not still.exact,"동작 줄이기는 다 끝난 모습")
	stage.free()

# 결과가 나타나는 순서. 다 끝난 모습은 연출이 없을 때와 같아야 한다.
func check_reveal():
	var file := "user://reveal-test-%d.cfg"%Time.get_ticks_usec()
	var game = preload("res://main.tscn").instantiate()
	game.records = preload("res://game/records.gd").new(file)
	game.motion_file = file+".motion"
	root.add_child(game)
	game.set_process(false)
	game.motion_mode = 2
	game.apply_motion()
	var play := func(share: float):
		game.home(0)
		game.begin(false)
		var mine: Array = game.play.notes.filter(func(n): return not n.demo)
		for n in mine.slice(0,floori(mine.size()*share)):
			game.play.tap(n.at,1,n.kind=="up")
		game.finish()
	play.call(1.0)
	var show = game.hud.reveal
	show.set_process(false)
	check(game.hud.score.text=="0" and game.hud.stars.stars==3 and game.hud.line.visible_ratio==0.0,"숫자는 0부터, 별과 한 줄은 나중에")
	show.age = 600.0
	show.show_at()
	check(int(game.hud.score.text)>=70 and game.hud.stars.ages[1]>=0 and game.hud.stars.ages[2]<0,"70%를 지나면 별 두 개까지")
	var tap := InputEventScreenTouch.new()
	tap.pressed = true
	show._input(tap)
	check(show.landed and game.hud.score.text=="100" and game.hud.stars.ages[3]>=0,"누르면 끝 숫자와 왕관으로 넘어감")
	show.age = 9000.0
	show.show_at()
	check(game.hud.score.scale.is_equal_approx(Vector2.ONE) and game.hud.line.visible_ratio==1.0 and game.hud.prize.modulate==Color.WHITE,"끝나면 모두 제 모습")
	game.result_view.toggle_details()
	game.result_view.toggle_details()
	check(not game.hud.has("reveal") and game.hud.score.text=="100" and game.hud.stars.ages[0]>700,"기록 보기에서 돌아오면 다시 재생하지 않음")
	play.call(0.3)
	game.hud.reveal.age = 100.0
	game.hud.reveal._input(tap)
	check(not game.hud.reveal.landed,"치던 손가락이 바로 넘기지 않음")
	game.motion_mode = 1
	game.apply_motion()
	play.call(1.0)
	check(not game.hud.has("reveal") and game.hud.score.text=="100","동작 줄이기는 바로 결과")
	game.queue_free()
	for path in [file,file+".motion"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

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
	check_twists(stage,shows)
	check_impact(stage,shows)
	check_lighting(stage,shows)
	await check_pudding_end(shows)
	check_closing(shows)
	check_reveal()
	for name in ["office","penguin","rice","props","gimbap","mochi","baseball","baseball_props"]:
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
		# 자동 보기 전체를 4ms 간격으로 훑어 자세가 한 번에 튀지 않는지 본다.
		var before := Cast.motion(play,0)
		var worst := 0.0
		for t in range(4,play.end,4):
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
			for t in [0,4500,40500,play.ending_ms-1500,play.ending_ms+500]:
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
	var manual = Round.new(shows[1].merged({"bpm":120},true))
	check(Cast.motion(manual,5240).miss > 0.9 and Cast.motion(manual,5000).miss == 0,"놓친 뒤에만 실패 자세")
	check(is_equal_approx(Cast.motion(manual,4875).lift,1),"반 박 전부터 예고")
	manual.tap(4920,1)
	check(Cast.motion(manual,4920).contact > 0.99 and Cast.motion(manual,5000).miss == 0,"일찍 맞혀도 누른 순간 반응")
	var pudding = Round.new(shows[0].merged({"bpm":120},true))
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
