extends SceneTree

const Difficulty = preload("res://game/difficulty.gd")
const Round = preload("res://game/round.gd")
const BeatGuide = preload("res://game/beat_guide.gd")
const Records = preload("res://game/records.gd")
const Catalog = preload("res://game/show_catalog.gd")
var checks := 0
var failed := 0

func check(ok: bool, title: String):
	checks += 1
	if not ok:
		failed += 1
		printerr("실패  ",title)

func _initialize():
	run.call_deferred()

func charts(game: BroadcastGame):
	for i in Catalog.CHANNELS+Catalog.DESKS:
		var show := game.show_data(i)
		var info := Difficulty.analyze(show)
		print("%s %.2f Lv.%d "%[show.short,info.score,info.level],info.tags)
		check(is_finite(info.score) and info.score>=0 and info.score<=100 and info.level in range(1,6),show.short+" 점수와 등급")
		check(info.name==Difficulty.NAMES[info.level] and info.tags.size() in [1,2],show.short+" 등급명과 태그")
		check(info.metrics.total==Round.new(show).total,show.short+" 응답 동작 수")
		game.home(i)
		check(game.hud.level.size.y==28 and game.hud.level.get_rect().end.x<=game.dial.position.x,"잠금과 무관한 난이도 배지 "+show.short)
		var other: Control = game.hud.get("tip",game.hud.get("goals"))
		check(not game.hud.level.get_rect().intersects(other.get_rect()),show.short+" 별·안내와 분리")
	var pudding := game.show_data(0)
	var base := Difficulty.analyze(pudding)
	var solo := Difficulty.analyze(pudding,{"solo":true})
	var cherry := Difficulty.analyze(pudding,{"cherry":true,"solo":true})
	check(base.metrics.total==42 and is_equal_approx(base.metrics.peak_nps,2.8) and base.metrics.bursts==1,"푸딩 피크와 연타")
	check(solo.metrics.total==68 and solo.level==1 and solo.tags[0]=="가림" and is_equal_approx(solo.score,10.826190476),"연속판 양쪽 입력과 가림 6점")
	check(cherry.metrics.total==88 and cherry.level==4 and cherry.tags[0]=="제스처" and cherry.metrics.gestures==5 and cherry.score>=60 and cherry.score<=65,"체리 원곡과 5제스처 24점")
	check(Difficulty.analyze(game.show_data(2)).metrics.holds==6,"홀드 쌍 수")
	var mix := Difficulty.analyze(game.show_data(5))
	check(mix.metrics.switches==12 and mix.metrics.answers==6 and mix.tags[0]=="전환","리믹스 시범 전환 및 응답자 교대")
	for sign in [-1,1]:
		var adjusted := Difficulty.analyze(pudding.merged({"difficulty_offset":sign*20},true))
		check(is_equal_approx(adjusted.score,base.score+4+sign*5),"미세 보정 한계 %d"%sign)

func curves(game: BroadcastGame):
	var levels := [1,2,3,4,5,5,2,3,4,5,1,2,3,4,4,4]
	var counts := [42,41,41,50,50,42,40,42,42,43,68,76,74,84,90,88]
	var previous := 0.0
	for i in counts.size():
		var show := game.show_data(i if i<10 else i%5)
		var play := Round.new(show,false,-1,i==15,i>=10)
		var info := Difficulty.analyze(show,{"solo":i>=10,"cherry":i==15})
		var m: Dictionary = info.metrics
		var title := "%d번 %s "%[i,show.short]
		check(play.total==counts[i] and m.total==play.total and info.level==levels[i],title+"동작 수와 레벨")
		check(play.patterns.size()==16 and play.bar_steps.count(8)==12 and play.bar_steps.slice(12).count(4)==4 and absf(play.end-120*play.beat_ms)<2,title+"30마디")
		check(play.notes[-1].kind==("flick" if i==15 else "tap") and play.finish_ms-play.notes[-2].at>300 and not play.quiet(play.finish_ms-290,30),title+"마지막 한 타와 정적")
		check(m.act_notes[0]+m.act_notes[1]+m.act_notes[2]+m.act_notes[3]==play.total and m.act_nps[3]>m.act_nps[0],title+"4막 동작 수와 밀도")
		if i not in [0,6,10,15]:
			check(info.score>previous,title+"난이도 상승")
		previous = info.score
		if i<10:
			check(play.patterns[0]==play.patterns[1] and play.patterns.slice(4,8)!=play.patterns.slice(8,12),title+"도입 반복과 중반 변주")
		if i>=6 and i<10:
			check(play.bpm==[116,120,122,126][i-6] and Catalog.record(i)==i+1,title+"제작실 순서와 저장 ID")
		if i==4:
			check(play.patterns[14]=="0123","김밥 피날레 네 타")
		if i==5:
			check(m.holds==4 and roundi(m.offbeat_ratio*play.total)==6 and show.answers.size()==6,"리믹스 홀드와 엇박 및 교대")
		if i==Catalog.Track.STUDIO_REMIX:
			check(m.switches==15 and play.bar_channels.has(Catalog.Track.EDIT) and play.bar_channels.has(Catalog.Track.CAMERA),"제작실 리믹스 16구간 교대")
		if i==15:
			check(m.gestures==5 and m.act_notes==PackedInt32Array([20,26,26,16]),"체리 동작 다섯 종류와 4막")
	var pudding := game.show_data(0)
	var normal := Round.new(pudding,false,-1,false,true)
	var pro := Difficulty.profile(Difficulty.Tier.PRO)
	var strict := Round.new(pudding,false,-1,false,true,pro)
	var practice := Round.new(pudding,false,1,false,true,pro)
	var at := normal.turn_at(1)+100
	check(normal.note_times==strict.note_times and BeatGuide.cover(normal,at)==0 and BeatGuide.cover(strict,at)==1,"실수 후 생방송만 가림 해제")
	check(BeatGuide.cover(practice,at)==0,"프로 연습 가림 해제")
	for n in normal.notes:
		if n.at>at:
			break
		normal.tap(n.at,1)
	check(BeatGuide.cover(normal,at)==1,"무실수 반복은 가림 유지")
	normal.penalties.append(at)
	check(BeatGuide.cover(normal,at+ceili(normal.beat_ms/2))==0,"헛침 후 반 박 안에 복귀")

func boundaries():
	var pro := Difficulty.profile(Difficulty.Tier.PRO)
	for sign in [-1,1]:
		for diff in [42,43,92,93,140,141]:
			var play := Round.new({"patterns":"2"},false,-1,false,false,pro)
			var due: int = play.notes[1].at
			var events := play.tap(due+sign*diff,1)
			events.append_array(play.advance(play.end))
			var r := play.result()
			var report := play.timing_report()
			check(r.hits==int(diff<=92) and r.exact==int(diff<=42) and r.tries==1+int(diff>140),"프로 ±42/92/140 경계 %d"%[sign*diff])
			check(report.early==int(sign<0 and diff in [43,92]) and report.late==int(sign>0 and diff in [43,92]),"박자 리포트 %d"%[sign*diff])
			check(events.size()==1 and r.lives==(5 if diff<=92 else 4),"프로에서 한 박은 한 번만 판정 %d"%[sign*diff])
	var play := Round.new({"patterns":"01","bpm":128})
	var first: int = play.notes[2].at
	play.tap(first+120,1)
	check(play.notes[2].hit==first+120 and play.notes[3].hit<0,"128 BPM 겹치는 창에서 앞 응답 우선")
	play = Round.new({"patterns":"23","bpm":136})
	check(play.notes[3].at-play.notes[2].at==220 and play.notes[2].window_ms==120,"간격 220ms는 상한 제외")
	for bpm in [136,137,150,156]:
		play = Round.new({"patterns":"014","bpm":bpm})
		first = play.notes[3].at
		var gap: int = play.notes[4].at-first
		var cap := 120 if gap>=220 else int(gap*0.48)
		check(play.notes[3].window_ms==cap and play.notes[4].window_ms==cap and play.notes[5].window_ms==120,"인접 응답 두 쪽만 제한 %dms"%gap)
		play.tap(first+cap,1)
		check(play.result().hits==1 and play.notes[3].hit>=0,"동적 상한 포함 %dms"%cap)
		play.rewind(0)
		check(play.advance(first+cap).is_empty() and play.advance(first+cap+1).size()==1,"동적 놓침 경계 %dms"%cap)
		if bpm==156:
			play.rewind(0)
			play.tap(first+100,1)
			check(play.notes[3].hit<0,"156 BPM 100ms 지연은 첫 박 창 밖")
		play.apply_profile(pro)
		check(play.notes[3].window_ms==92 and play.window_ms==92,"좁은 프로 창 보존")
	for offset in [-93,-92,92,93]:
		play = Round.new({"patterns":"(04)"},false,-1,false,false,pro)
		play.tap(play.notes[2].at,1)
		var release := play.tap(play.notes[3].at+offset,1,true)
		check(play.result().hits==(2 if absi(offset)<=92 else 1),"프로 떼기 판정 %dms"%offset)
		if offset==-93:
			check(release.back().why=="early","프로 떼기 조기 실패")
	play.apply_profile({})
	check(play.exact_ms==55 and play.window_ms==120 and play.near_ms==180 and play.allow_guide,"기본 프로파일 복구")

func run():
	var path := "user://difficulty-%d.cfg"%OS.get_process_id()
	var game: BroadcastGame = preload("res://main.tscn").instantiate()
	game.records = Records.new(path)
	game.motion_file = path+".motion"
	root.add_child(game)
	game.set_process(false)
	charts(game)
	curves(game)
	boundaries()
	game.home(0)
	game.editions.open()
	game.hud.edition_types[2].pressed.emit()
	check(not game.session.is_pro() and game.hud.level_tip.text=="아무 편 별 셋에 열려요","잠긴 프로는 여는 법만 안내")
	game.records.data.set_value("5","rating",90)
	game.editions.open()
	game.hud.edition_types[2].pressed.emit()
	check(game.session.is_pro() and not game.hud.has("rates") and game.hud.level_tip.text=="판정이 엄격하고 박자 점이 꺼져요","리믹스 해금과 엄격 안내")
	game.guide = true
	game.begin(false)
	check(game.play.exact_ms==42 and game.play.near_ms==140 and not game.hud.beats.visible and game.hud.pro.text=="PRO","프로 본방 점 숨김")
	game.refresh_ui()
	check(game.guide and not game.hud.beats.visible,"화면 재배치 후에도 설정 유지")
	for n in game.play.notes:
		game.play.tap(n.at,1)
	game.finish()
	check(game.hud.pro.text=="PRO 왕관" and game.records.best(0,"pro_exact")==68 and game.records.best(0,"solo_exact")==68,"연속판 프로 왕관")
	game.practice(0)
	game.resume()
	check(game.hud.beats.visible and game.play.window_ms==92,"프로 연습 점 유지")
	game.home(0)
	game.guide = false
	game.begin(false)
	game.finish()
	check(not game.hud.has("guide_retry"),"프로 실패에는 가이드 제안 없음")
	game.home(0)
	game.editions.open()
	game.hud.edition_types[0].pressed.emit()
	game.begin(false)
	game.finish()
	check(game.hud.guide_retry.text=="박자 넉넉히 다시 하기 >","생방송 실패 원탭 링크")
	game.hud.guide_retry.pressed.emit()
	var cfg := ConfigFile.new()
	check(game.mode=="play" and not game.hud.beats.visible and cfg.load(game.motion_file)==OK and cfg.get_value("screen","easy_timing"),"넉넉한 판정만 저장 후 재도전")
	check(game.play.hearts and game.hud.has("hearts") and game.play.window_ms==Difficulty.EASY_WINDOW and game.play.exact_ms==55,"넉넉한 판정에도 목숨은 그대로")
	game.pause()
	var running = game.play
	game.hud.timing.pressed.emit()
	check(game.hud.list_items[1].on and not game.hud.list_items[0].on,"목록에 지금 고른 판정 표시")
	game.hud.list_items[0].pressed.emit()
	check(game.play==running and running.window_ms==120 and not game.easy_timing and game.hud.timing.state=="보통","멈춘 판도 그 자리부터 보통 판정")
	game.hud.timing.pressed.emit()
	game.hud.list_items[1].pressed.emit()
	check(running.window_ms==Difficulty.EASY_WINDOW and running.hearts,"멈춘 판도 그 자리부터 넉넉한 판정")
	game.resume()
	game.finish()
	check(not game.hud.has("guide_retry"),"이미 넉넉하면 중복 제안 없음")
	check(game.hud.demo.text=="시범 먼저 보기 >","넉넉히 봐줘도 막히면 시범 권하기")
	game.hud.demo.pressed.emit()
	check(game.play.watch,"시범으로 바로 이동")
	game.finish()
	check(not game.hud.has("demo") and game.ui.find_children("*","Button",true,false).any(func(b): return "직접 하기" in b.text),"시범 뒤에는 직접 하기")
	game.session.tier = Difficulty.Tier.PRO
	game.begin(false)
	check(game.play.hearts and game.play.window_ms==92,"프로 PD에는 넉넉한 판정 없음")
	game.session.tier = Difficulty.Tier.NORMAL
	game.guide = false
	game.easy_timing = false
	game.records.data.set_value("tickets","count",5)
	game.session.relay = true
	game.home(0)
	game.begin(false)
	game.finish()
	check(game.hud.has("guide_retry") and game.hud.has("line") and not game.hud.line.get_rect().intersects(game.hud.guide_retry.get_rect()),"2인 결과와 재도전 링크 분리")
	game.sound.stop()
	game.free()
	await create_timer(0.6).timeout
	for file in [path,path+".motion"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("난이도 검사 %d개 중 %d개 실패"%[checks,failed])
	quit(1 if failed else 0)
