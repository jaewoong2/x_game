extends SceneTree

const Difficulty = preload("res://game/difficulty.gd")
const Round = preload("res://game/round.gd")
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
		check(game.hud.level.size.y==22 and game.hud.level.get_rect().end.x<=game.dial.position.x,"잠금과 무관한 난이도 배지 "+show.short)
		var other: Control = game.hud.get("tip",game.hud.get("goals"))
		check(not game.hud.level.get_rect().intersects(other.get_rect()),show.short+" 별·안내와 분리")
	var pudding := game.show_data(0)
	var base := Difficulty.analyze(pudding)
	var solo := Difficulty.analyze(pudding,{"solo":true})
	var cherry := Difficulty.analyze(pudding,{"cherry":true,"solo":true})
	check(base.metrics.total==47 and is_equal_approx(base.metrics.peak_nps,2.85) and base.metrics.bursts==3,"푸딩 피크와 연타")
	check(solo.metrics.total==64 and solo.level==1 and solo.tags[0]=="가림" and is_equal_approx(solo.score,13.2),"연속판 양쪽 입력과 가림 6점")
	check(cherry.metrics.total==47 and cherry.level==4 and cherry.tags[0]=="제스처" and is_equal_approx(cherry.score,base.score+24),"체리 원곡과 5제스처 24점")
	check(Difficulty.analyze(game.show_data(2)).metrics.holds==7,"홀드 쌍 수")
	var mix := Difficulty.analyze(game.show_data(5))
	check(mix.metrics.switches==12 and mix.metrics.answers==6 and mix.tags[0]=="전환","리믹스 시범 전환 및 응답자 교대")
	for sign in [-1,1]:
		var adjusted := Difficulty.analyze(pudding.merged({"difficulty_offset":sign*20}))
		check(is_equal_approx(adjusted.score,base.score+sign*5),"미세 보정 한계 %d"%sign)

func boundaries():
	var pro := Difficulty.profile(Difficulty.Tier.PRO)
	for sign in [-1,1]:
		for diff in [38,39,85,86,140,141]:
			var play := Round.new({"patterns":"2"},false,-1,false,false,pro)
			var due: int = play.notes[1].at
			var events := play.tap(due+sign*diff,1)
			events.append_array(play.advance(play.end))
			var r := play.result()
			var report := play.timing_report()
			check(r.hits==int(diff<=85) and r.exact==int(diff<=38) and r.tries==1+int(diff>140),"프로 ±38/85/140 경계 %d"%[sign*diff])
			check(report.early==int(sign<0 and diff in [39,85]) and report.late==int(sign>0 and diff in [39,85]),"박자 리포트 %d"%[sign*diff])
			check(events.any(func(ev):return ev.has("same"))==(diff in [86,140]),"같은 실수 %d"%[sign*diff])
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
		check(play.notes[3].window_ms==85 and play.window_ms==85,"좁은 프로 창 보존")
	play = Round.new({"patterns":"(04)"},false,-1,false,false,pro)
	play.tap(play.notes[2].at,1)
	check(play.tap(play.notes[3].at-86,1,true).back().why=="early","프로 떼기 판정")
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
	boundaries()
	game.home(0)
	game.options()
	check(game.hud.tiers[1].disabled and game.hud.tier_tip.text=="아무 편 별 셋에 열려요","프로 잠금")
	game.settings_view.set_tier(1)
	check(not game.session.is_pro(),"잠금 우회 차단")
	game.records.data.set_value("5","rating",90)
	game.options()
	game.hud.tiers[1].pressed.emit()
	check(game.session.is_pro() and game.hud.tier_tip.text=="판정이 엄격하고 박자 점이 꺼져요","리믹스 해금과 엄격 안내")
	game.guide = true
	game.begin(false)
	check(game.play.exact_ms==38 and game.play.near_ms==140 and not game.hud.beats.visible and game.hud.pro.text=="PRO","프로 본방 점 숨김")
	game.refresh_ui()
	check(game.guide and not game.hud.beats.visible,"화면 재배치 후에도 설정 유지")
	for n in game.play.notes:
		game.play.tap(n.at,1)
	game.finish()
	check(game.hud.pro.text=="PRO 왕관" and game.records.best(0,"pro_exact")==64 and game.records.best(0,"solo_exact")==64,"연속판 프로 왕관")
	game.practice(0)
	game.resume()
	check(game.hud.beats.visible and game.play.window_ms==85,"프로 연습 점 유지")
	game.home(0)
	game.guide = false
	game.begin(false)
	game.finish()
	check(not game.hud.has("guide_retry"),"프로 실패에는 가이드 제안 없음")
	game.home(0)
	game.options()
	game.hud.tiers[0].pressed.emit()
	game.begin(false)
	game.finish()
	check(game.hud.guide_retry.text=="박자 점 켜고 다시 하기 >","생방송 실패 원탭 링크")
	game.hud.guide_retry.pressed.emit()
	var cfg := ConfigFile.new()
	check(game.mode=="play" and game.hud.beats.visible and cfg.load(game.motion_file)==OK and cfg.get_value("screen","guide"),"가이드 저장 후 재도전")
	game.finish()
	check(not game.hud.has("guide_retry"),"이미 켠 가이드 중복 제안 없음")
	game.guide = false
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
