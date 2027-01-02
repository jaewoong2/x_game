extends SceneTree

const Arcade = preload("res://game/arcade/arcade.gd")
const Course = preload("res://game/arcade/course.gd")
const Maze = preload("res://game/arcade/maze_judge.gd")
const Bird = preload("res://game/arcade/bird_judge.gd")
const Shelf = preload("res://game/arcade/shelf.gd")
const COUNT := 1000
var temp := "user://courses-%d.cfg"%Time.get_ticks_usec()
var checks := 0
var failed := 0
var runs := 0

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		if failed<=10:
			printerr("실패 ",message)

func _initialize() -> void:
	run.call_deferred()

func rescue(data: Dictionary, level: int) -> bool:
	var maze := Maze.new(data)
	for i in [60,66,72][level]+2:
		var at: int = maze.start+600*i
		maze.advance(at)
		if maze.waiting(at):
			continue
		maze.press(at,maze.direction(maze.room not in maze.tapes),1)
		if maze.escaped:
			return maze.together() and maze.crown()
	return false

func valid(arc: Arcade, data: Dictionary, level: int) -> bool:
	var j := arc.make_judge(data,true)
	j.advance(j.end)
	if not j.crown() or j.rating()!=100:
		return false
	if arc.pick==Arcade.MAZE:
		return j.tapes==[0] and rescue(data,level)
	var before := -1000
	var released := -1
	for i in j.notes.size():
		var n := j.notes[i]
		if n.kind!="trap":
			# 인형뽑기는 두 마디를 주고받는다. 다음 시범 첫 타까지의 쉼을 잰다.
			var call := 2000 if arc.pick==Arcade.CLAW and i>0 and j.notes[i-1].group!=n.group else 0
			if released>=0 and n.at-call-released>1501:
				return false
			released = n.until
		var bounds: Array = j.groups[n.group]
		if n.at<bounds[0] or n.at>=bounds[1] or n.at-before<250:
			return false
		var first: bool = i==0 or j.notes[i-1].group!=n.group
		var last: bool = i==j.notes.size()-1 or j.notes[i+1].group!=n.group
		match arc.pick:
			Arcade.WAX:
				# 구간 경계와 타점을 각각 밀리초로 반올림하므로 최대 1ms 차이가 난다.
				if last!=n.smash or (last and absf(bounds[1]-n.at-2*j.beat)>1):
					return false
				if n.kind=="hold":
					var offset: float = n.at-bounds[0]
					if absf(offset-snappedf(offset,j.beat))>1 or n.until-n.at!=roundi(2*j.beat):
						return false
					if j.notes[i+1].at-n.until<floori(j.beat):
						return false
			Arcade.BURGER:
				if (first and n.at!=bounds[0]+(1000 if n.group==0 else 500)) or last!=(n.item=="B") or n.at-before<500:
					return false
				if (n.kind=="trap")!=(n.item in ["x","y","z"]):
					return false
			Arcade.CLAW:
				if (first and n.at!=bounds[0]+2000) or (last and n.at!=bounds[1]-1000):
					return false
				if n.kind=="hold" and (level==0 or n.until-n.at!=500):
					return false
			Arcade.BIRD:
				if absi(n.level-Bird.MIDDLE)>(1 if level==0 else 2) or n.pitch!=Course.pools.tones[n.level]:
					return false
				if (level==0 or n.group<7) and n.at-before<500:
					return false
		before = n.at
	return true

func simulate(arc: Arcade, level: int) -> void:
	var base := arc.chart(arc.pick)
	var id: String = Arcade.GAMES[arc.pick].id
	var recent := []
	var used := {}
	for roll in COUNT:
		var plan := Course.new(base,id,level,roll,recent)
		var title := "%s %d #%d"%[id,level,roll]
		check(not recent.has(plan.choices),title+" 최근 다섯 판")
		if not recent.is_empty():
			var diff := 0
			for g in plan.choices.size():
				diff += int(plan.choices[g]!=recent[0][g])
			check(diff*2>=plan.choices.size() and plan.choices[1]!=recent[0][1],title+" 단계 교체")
		check(valid(arc,plan.data,level),title+" 완주")
		if roll%100==0:
			var copy := Course.new(base,id,level,roll,recent)
			check(plan.data==copy.data and plan.tastes==copy.tastes,title+" 재현")
		used[plan.choices] = true
		recent.push_front(plan.choices)
		if recent.size()>Course.HISTORY:
			recent.pop_back()
		runs += 1
	if id=="backrooms":
		check(used.size()==COUNT,"세 층 조합 중복 없음")
	print("%s %d · %d판 중 %d종"%[id,level,COUNT,used.size()])

func play(game: BroadcastGame, index: int) -> void:
	var arc := game.arcade
	arc.open(index)
	check(arc.level==1,"게임별 보통 기본값")
	game.hud.links[0].pressed.emit()
	check(arc.level==2 and arc.record_key().ends_with("/2"),"난이도 선택")
	var plan := arc.course
	game.hud.go.pressed.emit()
	check(arc.judge.lesson and plan!=null and plan==arc.course,"연습 맵")
	arc.update(arc.judge.end)
	check(arc.course==plan and not arc.judge.lesson,"연습과 본게임 공유")
	arc.pause()
	arc.show_demo()
	check(arc.course==plan and arc.judge.watch,"시범에서 같은 맵")
	arc.pause()
	arc.resume()
	if index!=Arcade.MAZE:
		game.clock.lead = 30
		var first: int = arc.cues[0].at
		arc.play_cues(first-31)
		check(arc.cue_index==0,"예고음 이전")
		arc.play_cues(first-30)
		check(arc.cue_index==1,"출력 지연을 반영해 한 번 재생")
		if index==Arcade.BURGER:
			var trap: Dictionary = arc.judge.notes.filter(func(n): return n.kind=="trap")[0]
			check(not arc.cues.any(func(c): return c.at==trap.at),"함정에는 누르는 소리가 없음")
			arc.play_cues(trap.at-530)
			check(game.sound.last=="arcade/quack.wav","함정 한 박 전")
	arc.finish()
	var same: Button = game.hud.same_map
	check(same.size.y>=48 and same.get_combined_minimum_size().x<=same.size.x,"같은 맵 단추")
	same.pressed.emit()
	check(arc.step==Arcade.Step.PLAY and arc.course==plan,"같은 맵 재도전")
	arc.finish()
	game.hud.go.pressed.emit()
	check(arc.course.choices!=plan.choices,"한 번 더는 새 맵")
	arc.shelf = Shelf.new(temp+".arcade")
	arc.open(index)
	check(arc.level==2,"난이도 저장")
	var key := "courses_%d_%s"%[Course.VERSION,arc.record_key()]
	check(arc.shelf.setting(key,[]).size()==2,"실제 두 판만 저장")
	check(arc.course.choices not in arc.shelf.setting(key,[]),"저장한 맵과 다른 미리보기")
	arc.begin(true)
	var demo := arc.course
	arc.update(arc.judge.end)
	game.hud.go.pressed.emit()
	check(arc.course==demo and not arc.judge.watch,"자동 보기에서 직접 하기")
	game.records.data.erase_section("tickets")

func run() -> void:
	var game: BroadcastGame = load("res://main.tscn").instantiate()
	game.records = preload("res://game/records.gd").new(temp)
	game.motion_file = temp+".motion"
	var arc := game.arcade
	arc.shelf = Shelf.new(temp+".arcade")
	root.add_child(game)
	await process_frame
	game.set_process(false)
	game.home(0)
	for index in Arcade.VARIABLE:
		play(game,index)
		game.sound.stop()
		await process_frame
		for level in 3:
			simulate(arc,level)
	check(runs==COUNT*15,"모든 판 검사")
	game.home(0)
	game.sound.stop()
	await process_frame
	game.queue_free()
	for frame in 40:
		await process_frame
	for suffix in ["",".motion",".arcade"]:
		if FileAccess.file_exists(temp+suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(temp+suffix))
	print("새 맵 %d판 · 검사 %d개 중 %d개 실패"%[runs,checks,failed])
	quit(int(failed>0))
