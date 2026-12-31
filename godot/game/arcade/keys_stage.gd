extends "res://game/arcade/arcade_stage.gd"

# 키캡 콘서트. 위에서 내려온 키캡이 아래 키보드에 닿을 때 그 칸을 누른다. 여러 칸을 함께 누르기도 한다.
const CAPS := preload("res://art/poses/keycaps.png")
const NOTES := "res://art/arcade/notes.png"
# 키캡 원화에서 올라온 키, 눌린 키, 불이 들어온 키
const UP := Rect2(77,95,358,346)
const DOWN := Rect2(589,95,358,346)
const LIT := Rect2(1101,95,358,346)
const CAP := {"ivory":Rect2(36,170,440,172),"gold":Rect2(548,170,440,172),"pink":Rect2(1060,170,440,172)}
const TUBE := {"ivory":Rect2(234,600,300,330),"gold":Rect2(1002,600,300,330)}
const NAMES := {4:["쿵","짝","쿵","짝"],6:["ㅋ","ㅜ","ㅇ","ㅉ","ㅏ","ㄱ"]}
const SPEEDS := [0.34,0.46,0.6]   # 1ms에 내려오는 거리
var notes_art: Texture2D = load(NOTES)
var speed := 1
var down := {}          # 손가락 → 칸
var lit := {}           # 칸 → 마지막으로 맞힌 시각
var sharp := {}

func setup(play: Judge) -> void:
	super(play)
	down.clear()
	lit.clear()

func board_wide() -> float:
	return minf(size.x,420.0)-16

func lane_wide() -> float:
	return board_wide()/judge.lanes

func lane_x(lane: int) -> float:
	return mid()-board_wide()/2+(lane+0.5)*lane_wide()

func key_high() -> float:
	return minf(lane_wide()*0.96,100.0)*UP.size.y/UP.size.x

# 노트의 가운데가 이 높이에 왔을 때가 박자다.
func target() -> float:
	return size.y-(30.0 if live else 10.0)-key_high()+10

func lane_at(point: Vector2) -> int:
	return clampi(floori((point.x-mid()+board_wide()/2)/lane_wide()),0,judge.lanes-1)

func react(events: Array[Dictionary], ms: int) -> void:
	for event in events:
		if event.what in ["hit","tail"]:
			lit[event.note.lane] = ms
			sharp[event.note.lane] = event.why=="exact"

func rewound() -> void:
	lit.clear()
	down.clear()

func pink(lane: int) -> bool:
	return lane in ([1,2] if judge.lanes==4 else [1,4])

func fever() -> int:
	return 0 if judge.watch else int(judge.combo>=30)+int(judge.combo>=80)

func _draw() -> void:
	if not judge:
		return
	var left := mid()-board_wide()/2
	var wide := lane_wide()
	var goal := target()
	draw_rect(Rect2(Vector2.ZERO,size),Palette.NIGHT)
	lamps()
	draw_rect(Rect2(left,0,board_wide(),size.y),Color("20233b"))
	for lane in judge.lanes:
		if lane%2:
			draw_rect(Rect2(left+lane*wide,0,wide,size.y),Color(Palette.DUSK,0.28))
	# 네 박마다 지나가는 가로선이 속도를 눈에 익게 한다.
	var bar := judge.beat*4
	var n := floori(t/bar)
	for i in range(n,n+4):
		var y: float = goal-(i*bar-t)*SPEEDS[speed]
		if y<goal:
			draw_rect(Rect2(left,y,board_wide(),2),Color(Palette.MIST,0.2))
	for lane in judge.lanes:
		var age: float = t-lit.get(lane,-9999)
		if down.values().has(lane) or age<130:
			beam(lane,0.34 if age<130 else 0.2)
	draw_rect(Rect2(left,goal-19,board_wide(),38),Color(LIGHT,0.1))
	draw_rect(Rect2(left,goal-1.5,board_wide(),3),Color(GOLD,0.8))
	for i in range(maxi(0,judge.next-30),judge.notes.size()):
		var note := judge.notes[i]
		if goal-(note.at-t)*SPEEDS[speed]<-60:
			break
		tile(note,goal)
	for lane in judge.lanes:
		key(lane)
	for lane in lit:
		spark(lane,goal)

func lamps() -> void:
	if fever()==0 or reduced:
		return
	for i in 5:
		var sway := sin(t*0.0016+i*1.7)
		var at := Vector2(size.x*(i+0.5)/5,-10)
		var way := Vector2(sway*0.5,1)
		var side := Vector2(size.y*0.12,0)
		draw_polygon(PackedVector2Array([at,at+way*size.y*0.9-side,at+way*size.y*0.9+side]),PackedColorArray([Color(GOLD if i%2 else RED,0.3),Color(GOLD,0),Color(GOLD,0)]))

func beam(lane: int, alpha: float) -> void:
	var x := lane_x(lane)-lane_wide()/2
	var y := target()
	var tone := RED if pink(lane) else GOLD
	draw_polygon(PackedVector2Array([Vector2(x,y-size.y*0.42),Vector2(x+lane_wide(),y-size.y*0.42),Vector2(x+lane_wide(),y),Vector2(x,y)]),
		PackedColorArray([Color(tone,0),Color(tone,0),Color(tone,alpha),Color(tone,alpha)]))

func tile(note: Dictionary, goal: float) -> void:
	var held: bool = note.held!=-100
	if note.hit>=0 and note.hit<=t and not held:
		return
	var x := lane_x(note.lane)
	var wide := lane_wide()*0.9
	var high := minf(wide*0.42,34.0)
	var y: float = goal-(note.at-t)*SPEEDS[speed]
	var alpha := 1.0
	if note.missed:
		alpha = 0.35
		if t-note.until>400:
			return
	if note.kind=="hold":
		var top: float = goal-(note.until-t)*SPEEDS[speed]
		var bottom := goal if held else y
		if top<bottom:
			var tube := Rect2(x-wide*0.33,top,wide*0.66,bottom-top)
			draw_texture_rect_region(notes_art,tube,TUBE["gold" if held else "ivory"],Color(1,1,1,alpha))
			draw_line(tube.position,tube.position+Vector2(tube.size.x,0),Color(INK,alpha),3)
		y = bottom
	if y>size.y+high:
		return
	var look: String = "gold" if note.kind=="hold" else "pink" if pink(note.lane) else "ivory"
	draw_texture_rect_region(notes_art,Rect2(x-wide/2,y-high/2,wide,high),CAP[look],Color(1,1,1,alpha))

func key(lane: int) -> void:
	var wide := minf(lane_wide()*0.96,100.0)
	var foot := Vector2(lane_x(lane),size.y-(30.0 if live else 10.0))
	var age: float = t-lit.get(lane,-9999)
	var pressed: bool = down.values().has(lane) or judge.watch and age<120
	var from := LIT if age<150 else DOWN if pressed else UP
	if not live and judge.lanes==4:
		wide = minf(wide,90)
	var high := wide*from.size.y/from.size.x
	draw_texture_rect_region(CAPS,Rect2(foot.x-wide/2,foot.y-high,wide,high),from)
	var face := foot.y-high*(0.55 if from!=UP else 0.6)
	text(NAMES[judge.lanes][lane],Vector2(foot.x,face),roundi(wide*0.32),INK)

func spark(lane: int, goal: float) -> void:
	var age: float = t-lit[lane]
	if age<0 or age>320 or reduced:
		return
	var u := age/320.0
	var at := Vector2(lane_x(lane),goal)
	var tone := GOLD if sharp.get(lane,true) else LIGHT
	draw_circle(at,18+lane_wide()*0.62*ease_out(u),Color(tone,0.9*(1-u)),false,6*(1-u)+1,true)
	for j in 7:
		var p := at+Vector2.from_angle(-PI*(0.1+0.8*j/6.0))*(24+74*ease_out(u))
		var s := 7*(1-u)
		draw_set_transform(p,u*3+j)
		draw_rect(Rect2(-s,-s,s*2,s*2),INK)
		draw_rect(Rect2(-s+1.6,-s+1.6,s*2-3.2,s*2-3.2),tone)
		draw_set_transform(Vector2.ZERO)
