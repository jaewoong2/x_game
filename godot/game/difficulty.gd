class_name Difficulty
extends RefCounted

const I18n = preload("res://game/i18n.gd")
const Round = preload("res://game/round.gd")
const NAMES := ["", "DIFF_1", "DIFF_2", "DIFF_3", "DIFF_4", "DIFF_5"]
enum Tier { NORMAL, PRO }
const EASY_WINDOW := 150   # 박자 판정을 '넉넉히'로 골랐을 때 받아 주는 범위. '딱'의 범위는 그대로다.

static func profile(tier: Tier, encore_wave := 1) -> Dictionary:
	if tier == Tier.PRO:
		return {"exact":42, "window":92, "near":140, "allow_guide":false, "adaptive_cover":false, "soft_release":false}
	var step := clampi(encore_wave-5,0,3)
	var window := Round.WINDOW - 8*step
	return {"exact":maxi(44,Round.EXACT-4*step), "window":window,
		"near":mini(Round.NEAR,window+60), "allow_guide":encore_wave<3}

# Round가 해석한 반박과 동작을 사용한다. NPS의 분모는 직접 치는 시간만 합친다.
static func analyze(show: Dictionary, opts := {}) -> Dictionary:
	var cherry := bool(opts.get("cherry",false))
	var chart := Round.new(show,false,-1,cherry,opts.get("solo",false))
	var repeats := 2 if chart.continuous else 1
	var cover := chart.continuous and not cherry and not chart.is_remix and not chart.is_studio
	var seconds := 0.0
	var act_notes := PackedInt32Array([0,0,0,0])
	var act_seconds := PackedFloat64Array([0,0,0,0])
	var gestures := {}
	var peak := 0.0
	var offbeats := 0
	var holds := 0
	var rests := 0
	var trap := false
	var longest := 0
	var bursts := 0
	var switches := 0
	var answers := 0
	for i in chart.patterns.size():
		var slots := chart.patterns[i]
		var duration := chart.bar_steps[i]*chart.step_ms/1000.0
		var act := mini(3,i/4)
		act_notes[act] += slots.length()*repeats
		act_seconds[act] += duration*repeats
		seconds += duration*repeats
		peak = maxf(peak,slots.length()/duration)
		if not slots.begins_with("0"):
			rests += 1
		# 첫 두 박을 통째로 비우거나 연타 뒤 한 박 이상 쉬었다가 다시 치는 패턴.
		var run := 0
		var previous := -10
		for j in slots.length():
			var slot := int(slots[j])
			trap = trap or (j==0 and slot>=4) or (run>=3 and slot-previous>=3)
			run = run+1 if slot==previous+1 else 1
			previous = slot
			longest = maxi(longest,run)
			if run==3:
				bursts += repeats
			if slot%2:
				offbeats += repeats
			if cherry:
				gestures[chart.kinds[i][j]] = true
			if chart.kinds[i][j]=="down":
				holds += repeats
		if chart.is_remix:
			if i>0 and chart.bar_channels[i]!=chart.bar_channels[i-1]:
				switches += 1
			if chart.bar_channels[i]!=chart.answer_channels[i]:
				answers += 1
	var avg := chart.total/seconds
	var ratio := float(offbeats)/maxi(1,chart.total)
	var score := 20*clampf((chart.bpm-105)/25.0,0,1)
	score += 20*clampf((avg-1.1)/1.4,0,1)
	score += 15*clampf((peak-1.5)/2.0,0,1)
	score += 18*minf(1,ratio/0.18)
	score += 15*minf(1,holds/(0.22*maxi(1,chart.total)))
	score += mini(14,4*maxi(0,longest-2)+mini(6,bursts))
	score += minf(16,(switches+1.5*answers)*0.9)
	score += 24 if cherry else (6 if cover else 0)
	var source: Dictionary = show.get("cherry",show) if cherry else show
	score = clampf(score+clampf(source.get("difficulty_offset",0),-5,5),0,100)
	var level := 1
	for threshold in [25,40,55,70]:
		if score>=threshold:
			level += 1
	var tags := PackedStringArray()
	if cherry:
		tags.append(I18n.t("DIFF_TAG_GESTURE"))
	if show.has("touch"):
		tags.append(show.touch)   # 편집실과 카메라실의 새 손동작을 먼저 알린다.
	if cover:
		tags.append(I18n.t("DIFF_TAG_COVER"))
	if chart.is_remix:
		tags.append(I18n.t("DIFF_TAG_SWITCH"))
	if holds>=3:
		tags.append(I18n.t("DIFF_TAG_HOLD"))
	if bursts>=4 or longest>=4:
		tags.append(I18n.t("DIFF_TAG_BURST"))
	if ratio>=0.1:
		tags.append(I18n.t("DIFF_TAG_OFFBEAT"))
	if ratio<0.05 and holds==0 and longest<=2:
		tags.append(I18n.t("DIFF_TAG_ONBEAT"))
	if rests>=4 or trap:
		tags.append(I18n.t("DIFF_TAG_REST"))
	var act_nps := PackedFloat64Array()
	for act in 4:
		act_nps.append(act_notes[act]/act_seconds[act] if act_seconds[act]>0 else 0.0)
	var metrics := {"act_notes":act_notes, "act_nps":act_nps, "gestures":gestures.size(), "bpm":chart.bpm, "total":chart.total, "avg_nps":avg, "peak_nps":peak,
		"offbeat_ratio":ratio, "holds":holds, "max_burst":longest, "bursts":bursts,
		"switches":switches, "answers":answers, "rests":rests}
	return {"score":score, "level":level, "name":NAMES[level], "tags":tags.slice(0,2), "metrics":metrics}
