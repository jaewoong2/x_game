extends Control

const Palette = preload("res://game/palette.gd")
const Cutin = preload("res://game/cutin.gd")
const Round = preload("res://game/round.gd")
const TARGET := preload("res://game/records.gd").STICKER
const ACTS := ["BOSS_ACT_1","BOSS_ACT_2","BOSS_ACT_3"]
var starts: Array[int] = []
var targets: Array[int] = []
var text := ""
var ratio := 0.0
var hard := false
var bump := 0.0

func _init(play: Round, chart: Dictionary, bpm: int, difficult: bool) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hard = difficult
	text = tr("EDITION_HARD_BPM").format({"n":bpm}) if hard else "%d BPM"%bpm
	for first in chart.get("acts",[]):
		starts.append(play.bar_times[int(first)])
	for i in starts.size():
		var total := 0
		var end := starts[i+1] if i+1<starts.size() else play.end
		for n in play.notes:
			if not n.demo and n.at>=starts[i] and n.at<end:
				total += 1
		targets.append(ceili(total*TARGET/100.0))
	refresh(play,0,true)

func refresh(play: Round, ms: int, still: bool) -> void:
	var age := ms-play.feedback_at
	var pulse := 0.0 if still or age<0 or age>=180 or play.feedback!="exact" else 1.0-smoothstep(0,180,age)
	var before := text
	var prior_ratio := ratio
	if not starts.is_empty():
		var act := maxi(0,starts.bsearch(ms,false)-1)
		var count := 0
		for n in play.notes:
			if not n.demo and n.at>=starts[act] and n.hit>=0 and n.hit<=ms and (act==starts.size()-1 or n.at<starts[act+1]):
				count += 1
		ratio = minf(1.0,float(count)/targets[act])
		text = tr("BOSS_ACT_NAME").format({"n":int(act+1), "name":tr(ACTS[act])}) if ms<starts[act]+play.beat_ms*3 else tr("BOSS_ACT_COUNT").format({"n":int(act+1), "hits":count, "goal":int(targets[act])})
		if ratio>=1.0:
			text = tr("BOSS_ACT_CLEAR").format({"n":int(act+1)})
	if text!=before or pulse!=bump or accessibility_name=="" or prior_ratio!=ratio:
		bump = pulse
		accessibility_name = text
		queue_redraw()

func _draw() -> void:
	var boss := not starts.is_empty()
	var ink := Palette.NIGHT
	var face := Palette.GOLD if hard else Palette.LIGHT
	var end := size.x-16
	draw_rect(Rect2(16,0,end-16,32),ink)
	for x in [16,end]:
		draw_circle(Vector2(x,16),16,ink,true,-1,true)
	if boss or hard:
		Cutin.draw(self,Cutin.Kind.CROW if boss and ratio<1 else Cutin.Kind.BOLT,Vector2(16,15),25+5*bump,-8*bump)
	var left := 28 if boss or hard else 0
	var width := size.x-left-4
	var px := Cutin.fit(text,width-4,16)
	draw_string(Palette.FONT,Vector2(left,19 if boss else 22),text,HORIZONTAL_ALIGNMENT_CENTER,width,px,face)
	if boss:
		var bar := Rect2(33,23,width-14,4)
		draw_rect(bar,Palette.DUSK)
		bar.size.x *= ratio
		draw_rect(bar,Palette.MINT if ratio>=1 else Palette.GOLD)
