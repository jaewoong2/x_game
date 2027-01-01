extends SceneTree

# 처음 하는 사람이 헤매지 않게 정한 흐름을 확인한다. 결과의 큰 단추, 시범 안내, 구간 고르기, 멈춘 자리에서 고치기.
const Records = preload("res://game/records.gd")
const Difficulty = preload("res://game/difficulty.gd")
const LevelBadge = preload("res://game/ui/level_badge.gd")
const Catalog = preload("res://game/show_catalog.gd")
const Track = Catalog.Track
const FONT = preload("res://game/palette.gd").FONT
var game: BroadcastGame
var failed := 0
var checks := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		printerr("실패  ",label)

func _initialize() -> void:
	run.call_deferred()

func button(text: String) -> Button:
	for node in game.ui.get_children():
		if node is Button and node.text==text:
			return node
	return null

func play(good: bool) -> void:
	if good:
		for n in game.play.notes:
			if not n.demo:
				game.play.tap(n.at,1,n.kind=="up")
	game.play.advance(game.play.end)
	game.finish()

func reset(ratings := {}) -> void:
	game.records.data.clear()
	for id in ratings:
		game.records.data.set_value(str(id),"rating",ratings[id])

func results() -> void:
	# 다음 편이 이미 열려 있어도 망친 판에서는 다시 도전이 먼저다.
	reset({0:75.0,1:75.0})
	game.home(0)
	game.begin(false)
	play(false)
	check(button("다시 도전")!=null and button("다음 방송")!=null and button("다시 하기")==null,"0% 뒤에는 다시 도전이 큰 단추")
	check(button("레벨업")==null,"이미 하드가 열려 있어도 실패한 판에서는 권하지 않음")
	button("다시 도전").pressed.emit()
	check(game.mode=="play" and game.channel==0,"다시 도전은 같은 방송")
	play(false)
	button("다음 방송").pressed.emit()
	check(game.mode=="play" and game.channel==1,"작은 글자로 다음 방송에 간다")
	play(true)
	check(button("다음 방송").accessibility_name=="다음 방송 · 찹쌀떡" and button("다시 하기")!=null,"성공하면 다음 방송의 이름도 표시")
	check(button("다음 방송").get_rect().end.x<button("레벨업").position.x and button("레벨업").size==button("다음 방송").size,"두 단추의 크기가 같고 누르는 자리가 겹치지 않음")
	button("다음 방송").pressed.emit()
	check(game.mode=="play" and game.picked()==Track.MOCHI and not game.editions.active,"다음 방송은 다음 편 본방")
	reset({3:75.0,4:75.0,5:75.0})
	game.home(4)
	game.begin(false)
	play(false)
	button("다음 방송").pressed.emit()
	check(game.remix_mode and game.mode=="play","김밥의 다음 방송은 리믹스")
	# 제작실도 다음 방으로 이어진다. 마지막 방과 망친 판은 제자리다.
	reset({2:75.0})
	game.start_studio(false,0)
	play(true)
	check(button("다음 방송").accessibility_name=="다음 방송 · 자막실","새로 열린 방이 큰 단추")
	check(game.sponsor.upcoming(game.result_view.next_desk)==Track.CAPTION,"광고 예고도 다음 방을 말한다")
	button("다음 방송").pressed.emit()
	check(game.mode=="play" and game.session.desk==1,"자막실로 바로 시작")
	play(false)
	check(button("한 번 더!")!=null,"망친 방은 한 번 더")
	reset({9:75.0,10:75.0})
	game.start_studio(false,3)
	play(true)
	check(button("한 번 더!")!=null,"마지막 방은 한 번 더")
	# 리믹스로 무한 앙코르가 막 열렸을 때만 그리로 권한다.
	reset({4:75.0})
	game.start_remix()
	play(true)
	check(button("무한 앙코르 도전")!=null,"새로 열린 앙코르가 큰 단추")
	button("무한 앙코르 도전").pressed.emit()
	check(game.encore_mode and game.mode=="play","앙코르 시작")
	game.home(5)
	game.start_remix()
	play(true)
	check(button("한 번 더!")!=null and button("무한 앙코르 도전")==null,"다음부터는 한 번 더")

func level_up() -> void:
	var view := game.editions
	reset({8:75.0})
	game.start_studio(false,2)
	play(true)
	check(button("다음 방송").accessibility_name=="다음 방송 · 제작실 리믹스" and button("레벨업").accessibility_name=="레벨업 · 하드 모드","컷인실에서 다음 방과 하드를 구분")
	button("레벨업").pressed.emit()
	check(game.mode=="play" and game.picked()==Track.CUTIN and view.hard and view.audio=="_hard8" and game.play.total==57,"레벨업은 컷인실 하드 채보와 음원으로")
	for speed in range(view.BASE+1,view.RATES.size()):
		play(true)
		game.hud.level_up.pressed.emit()
		check(game.mode=="play" and game.picked()==Track.CUTIN and view.hard and view.speed==speed and is_equal_approx(game.encore_speed,view.RATES[speed]/100.0),"하드 다음 빠르기 %d"%speed)
	play(true)
	check(not game.hud.has("level_up") and game.hud.has("change"),"최고 속도 하드에서는 난이도 변경만 제공")
	view.close()
	check(game.picked()==Track.CUTIN and view.hard and view.speed==4,"방송 선택에 도전한 방과 난이도 유지")
	reset()
	game.home(0)
	game.begin(false)
	var left := roundi(game.play.total*0.6)
	for n in game.play.notes:
		if not n.demo and left>0:
			game.play.tap(n.at,1,n.kind=="up")
			left -= 1
	play(false)
	check(not view.hard_open() and game.hud.has("level_up"),"하드가 잠겨도 다음 속도가 열리면 레벨업")
	button("레벨업").pressed.emit()
	check(game.mode=="play" and game.picked()==0 and view.active and not view.hard and view.speed==2,"일반 108%로 시작")
	view.close()
	view.picks.clear()

func demo_taps() -> void:
	reset({2:75.0})
	game.start_studio(false,0)
	check(game.judgment(100,game.play.live_result(100),false,false,9999)=="잘 보고 따라 해요!","교대 방송은 첫머리에 순서를 알린다")
	var at: int = game.play.bar_times[0]+150
	game.press(at,1,false)
	game.update_play(at+50)
	check(game.hud.judge.text=="먼저 보고 따라 해요" and game.play.penalties.is_empty(),"본방 시범 중의 탭도 감점 없이 안내한다")
	var first: int = game.play.notes.filter(func(n): return not n.demo)[0].at
	game.press(first,1,false)
	game.update_play(first+10)
	check(game.hud.judge.text!="먼저 보고 따라 해요","내 차례에는 판정이 먼저다")
	game.home(0)
	game.begin(false)
	game.press(game.play.bar_times[0]+150,1,false)
	check(game.hurried<0,"연속 방송에는 시범이 없다")

func holds() -> void:
	reset({1:75.0})
	game.home(2)
	game.begin(false)
	game.play.hearts = false   # 치지 않고 건너뛰는 검사라 목숨을 끈다
	var first: int = game.play.first_hold
	check(game.play.notes.filter(func(n): return n.kind=="down")[0].at==first,"첫 꾹의 시각")
	game.update_play(first-1200)
	check(game.hud.judge.text=="곧 꾹! 귀 펴면 떼요","첫 꾹을 앞 구간에서 예고")
	game.press(first,1,false)
	game.update_play(first+100)
	check(game.hud.judge.text=="꾹… 귀 펴면 떼요!","누른 동안 떼는 때를 안내")

func hud_fits() -> void:
	reset({1:75.0})
	game.home(2)
	game.begin(false)
	game.update_play(3000)
	for said in ["숟가락이 닿을 때 톡!","아직 쉬는 박이에요","너무 오래 눌렀어요","키마다 톡! 긴 키는 꾹!"]:
		for combo in [0,25,125]:
			game.hud.combo.visible = combo>0
			game.hud.combo.text = str(combo)
			game.hud.combo.size.x = FONT.get_string_size(str(combo),HORIZONTAL_ALIGNMENT_LEFT,-1,38).x
			game.hud.combo_label.text = "피버"
			game.hud.combo_label.position.x = game.hud.combo.position.x+game.hud.combo.size.x+7
			game.hud.judge.text = said
			game.play_hud.fit_judge()
			var px: int = game.hud.judge.get_theme_font_size("font_size")
			var wide := FONT.get_string_size(said,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
			var from: float = game.hud.judge.position.x
			var left: float = 0.0 if combo==0 else game.hud.combo_label.position.x+28
			check(from>=left and from+wide<=game.hud.live_stars.position.x-5 and px>=16,"%s 콤보 %d 겹침 없음 %d"%[said,combo,px])

func practice() -> void:
	reset({0:75.0})
	game.home(0)
	game.practice(0)
	check(not game.hud.has("back") and game.hud.has("skip"),"첫 구간에는 이전이 없다")
	for i in 3:
		game.hud.skip.pressed.emit()
	check(game.mode=="countdown" and game.play.practice==3,"준비 중에 세 구간 건너뛰기")
	game.hud.back.pressed.emit()
	check(game.play.practice==2,"이전 구간")
	game.practice(15)
	check(game.hud.has("back") and not game.hud.has("skip"),"마지막 구간에는 다음이 없다")
	game.resume()
	game.finish()
	check(game.mode=="review" and game.hud.has("back"),"연습 결과에서도 구간을 옮긴다")
	# 그래프에서 누른 자리의 구간으로 간다.
	game.home(0)
	game.begin(false)
	play(false)
	game.result_view.toggle_details()
	var graph = game.hud.graph
	check(graph.bar_at(Vector2(14,60))==0 and graph.bar_at(Vector2(graph.size.x-14,60))==15,"그래프 양끝")
	check(graph.bar_at(Vector2(300,8))==graph.worst_bar,"윗줄은 추천 구간")
	graph.jump_practice.emit(graph.bar_at(Vector2(14+(graph.size.x-28)*9/15.0,60)))
	check(game.play.practice==9,"누른 구간 연습")
	game.exit_practice()
	check(game.mode=="result","연습을 마치면 결과로")

func pausing() -> void:
	reset({0:75.0})
	game.home(1)
	game.begin(false)
	var song = game.sound.music.stream
	var round_now = game.play
	game.start_us = Time.get_ticks_usec()-9000*1000
	game.pause()
	var from: int = game.start_ms
	var group := round_now.group_of(from)
	var before := round_now.result(from)
	game.hud.demo.pressed.emit()
	check(game.mode=="countdown" and game.play.watch and game.play.end==round_now.bar_times[group+1],"멈춘 구간 한 개만 자동 시범")
	game.clock.count_until = 0
	game.tick()
	game.tick()
	check(game.mode=="play" and game.start_ms==from and game.sound.auto_lift,"같은 자리에서 시범 시작")
	game.start_us = Time.get_ticks_usec()-(game.play.end-from+1)*1000
	game.tick()
	check(game.mode=="pause" and game.play==round_now and game.start_ms==from and game.play.result(from)==before,"시범이 끝나면 원래 판과 점수를 유지")
	check(game.stage.play==round_now and not game.sound.auto_lift and not game.sound.music.playing,"시범 뒤 무대와 소리 복귀")
	game.hud.dots.pressed.emit()
	check(game.guide and game.mode=="pause","멈춘 자리에서 박자 점 켜기")
	game.hud.tune.pressed.emit()
	check(game.mode=="tempo","멈춘 자리에서 박자 맞추기")
	game.tuner.check(30)
	check(game.stage.play!=round_now,"확인 화면은 다른 무대를 쓴다")
	game.tuner.save()
	check(game.mode=="pause" and game.shift==30 and game.play==round_now and game.start_ms==from,"보정한 뒤 같은 판으로 돌아온다")
	check(from>0,"첫머리가 아닌 자리에서 멈춤")
	check(game.stage.play==round_now and game.stage.channel==1 and game.sound.music.stream==song,"무대와 음원도 되돌린다")
	game.resume()
	check(game.mode=="play" and game.hud.beats.visible,"이어서 하면 박자 점이 보인다")
	game.set_shift(0)
	game.guide = false
	game.session.tier = Difficulty.Tier.PRO
	game.begin(false)
	game.pause()
	check(not game.hud.has("dots"),"프로 PD에는 박자 점을 권하지 않는다")
	game.hud.demo.pressed.emit()
	game.go_back()
	check(game.mode=="pause" and not game.play.watch and game.start_ms==0,"첫 구간 시범 중 뒤로 가면 원래 판으로")
	game.practice(3)
	game.pause()
	game.hud.demo.pressed.emit()
	game.pause()
	check(game.mode=="pause" and game.play.practice==3,"시범 준비 중 멈춰도 연습 구간 유지")
	game.begin(true)
	game.pause()
	check(not game.hud.has("demo"),"자동 보기 중에는 시범 단추 숨김")

func home_screen() -> void:
	game.session.tier = Difficulty.Tier.NORMAL
	reset()
	game.home(0)
	check(button("체리 특집")==null and button("번외편")==null and button("연습")!=null and not game.hud.has("difficulty"),"첫 화면은 시작과 연습에 모은다")
	check(game.hud.level.label=="Lv.1 · 입문","입문 표기")
	reset({0:95.0})
	game.session.tier = Difficulty.Tier.PRO
	for i in 6:
		game.home(i)
		check(game.hud.level.label.ends_with("프로 PD") and game.hud.level.get_rect().end.x<=game.dial.position.x+8,"프로 배지가 다이얼과 겹치지 않음 %d"%i)
	game.home(0)
	check(button("번외편")!=null and game.hud.has("difficulty"),"푸딩 50% 뒤 번외편과 난이도")
	game.session.tier = Difficulty.Tier.NORMAL
	# 눈금을 누르면 그 채널, 손잡이를 누르면 다음 채널이다. 지금 눈금은 그대로 둔다.
	var dial = game.dial
	for i in 6:
		game.home(0)
		var at: Vector2 = dial.center()+Vector2.UP.rotated(i*dial.step)*dial.size.x*74/172
		dial.press(1,at)
		dial.release(1,at)
		check(game.picked()==i,"눈금 %d"%i)
	game.home(0)
	dial.press(1,dial.center()+Vector2(0,20))
	dial.release(1,dial.center()+Vector2(0,20))
	check(game.picked()==1,"손잡이는 다음 채널")
	var seen := {}
	for show in game.shows:
		var caption := LevelBadge.caption(Difficulty.analyze(show,{"solo":true}))
		check("가림" not in caption,"모두에 붙는 태그는 쓰지 않는다 "+caption)
		seen[caption] = true
	check(seen.size()>=4,"난이도 표기로 방송을 구분한다")

func run() -> void:
	var path := "user://flow-test-%d.cfg"%OS.get_process_id()
	game = preload("res://main.tscn").instantiate()
	game.records = Records.new(path)
	game.motion_file = path+".motion"
	root.add_child(game)
	game.set_process(false)
	for part in [results,level_up,demo_taps,holds,hud_fits,practice,pausing,home_screen]:
		part.call()
	game.sound.stop()
	game.free()
	await create_timer(0.4).timeout
	for file in [path,path+".motion",path+".ads"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("흐름 검사 %d개 중 %d개 실패"%[checks,failed])
	quit(1 if failed else 0)
