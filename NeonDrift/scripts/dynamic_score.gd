extends RefCounted
## One master per race. Rephrase only at a bar line; the car never follows a music clock.
const Grid=preload("res://scripts/score_bars.gd")
# Local station, destination downbeat, end of the usable phrase. Leave an
# already suitable passage alone. Stations refer to the reveal, not the exit.
const CUES:=[
	[[9980.,44.62,69.9],[15860.,88.18,104.2],[22980.,44.62,69.9],[27060.,88.18,104.2],[32070.,44.62,69.9]],
	[[13310.,73.,86.9],[22410.,43.81,68.9],[27650.,43.81,68.9],[31800.,73.,86.9]],
	[[10110.,65.4,78.],[26200.,107.89,137.4],[29200.,146.63,153.],[32700.,162.8,182.9]],
	[[8760.,37.52,60.],[17110.,81.82,110.7],[31350.,141.39,171.]],
	[[13010.,86.06,96.8],[22210.,131.21,155.7],[27350.,164.92,185.1],[31480.,130.91,155.7]],
	[[13010.,77.57,115.5],[27150.,145.35,183.9],[30150.,161.35,183.9],[33150.,198.37,209.6]],
	[[10810.,52.45,74.1],[20160.,25.5,45.4],[28050.,52.45,74.1],[32900.,37.39,45.4]],
	[[9310.,64.94,88.],[19210.,120.62,156.7],[27100.,172.02,216.9]],
]
# Resume in a rhythmic verse instead of rolling through a silent file tail.
const VERSE:=[18.65,17.39,42.14,37.52,43.73,24.68,25.5,32.5,50.94]
var race:=-1
var song:StringName
var bars:Array
var length:=0.
var marker:=0
var speed:=0.
var previous:=-1.
var cooldown:=0.
var changes:=0

func reset(index:int,track:StringName,duration:float) -> void:
	race=index
	song=track
	bars=Grid.BARS[track]
	length=duration
	marker=0
	speed=0.
	previous=-1.
	cooldown=0.
	changes=0

func _nearest(at:float) -> int:
	var k:=clampi(bars.bsearch(at),1,bars.size()-1)
	return k-1 if at-bars[k-1]<bars[k]-at else k

# Called on the audio clock. Each marker expires on passage, even if the
# driver braked through its entire approach. Never chase an event backwards.
func plan(at:float,dt:float,station:float,velocity:float,driving:bool,boss,ready:bool) -> Vector2:
	speed=velocity if speed<=0. else lerpf(speed,velocity,1.-exp(-dt*3.))
	cooldown=maxf(0.,cooldown-dt)
	var last:=previous
	previous=at
	var eta:=INF
	var peak:=0.
	var until:=0.
	if race<8:
		var cues:Array=CUES[race]
		while marker<cues.size() and station>=cues[marker][0]: marker+=1
		if marker<cues.size() and driving and velocity>48.:
			var cue:Array=cues[marker]
			# The first flight and the first relay follow a long acceleration lane.
			var pace:=lerpf(speed,velocity,.45)
			if race in [1,7] and station<26900. and cue[0]>27000. and cue[0]<28000.:
				var approach:=maxf(0.,26200.-station)
				eta=approach/pace+(cue[0]-station-approach)/maxf(210.,pace)
			else:
				eta=(cue[0]-station)/pace
			peak=cue[1]
			until=cue[2]
	else:
		# Salvage is timed. The third assault must reach its peak while
		# the armour is still intact; destruction owns the final segue.
		if boss.death>=0. or boss.finish or boss.hp<=1: return Vector2.ZERO
		if boss.salvage>=0. and marker<boss.phase:
			eta=boss.SALVAGE_TIME-boss.salvage
			peak=95.455
			until=130.6
	if not ready or last<0. or at<last or at-last>.25: return Vector2.ZERO
	var bar:=bars.bsearch(at)-1
	if bar<0 or bars[bar]<last or at<=last: return Vector2.ZERO
	var elapsed:float=at-bars[bar]
	var remaining:=length-at
	var safety:=remaining<6.2
	# Leave the finish shot alone when the master can carry it through.
	if safety and race<8 and (35050.-station)/maxf(48.,speed)<remaining-.75:
		return Vector2.ZERO
	var goal:=_nearest(peak)
	var lead:=2
	if eta<18. and safety:
		lead=clampi(roundi(eta/(bars[goal]-bars[goal-1])),2,mini(11,goal))
	var due:bool=eta<18. and goal>=lead and (safety or eta<=bars[goal]-bars[goal-lead]+.55*(bars[goal]-bars[goal-1]))
	if not due and not safety: return Vector2.ZERO
	if due:
		marker=boss.phase if race==8 else marker+1
		# A natural drop or sustained chorus wins over an unnecessary edit.
		if not safety and (cooldown>0. or eta<1.2 or (at+eta>=peak-.8 and at+eta<until-3.)): return Vector2.ZERO
		if eta<2.3: lead=1
	else:
		if race==8 and boss.hp<=2: return Vector2.ZERO
		if not driving or velocity<48.: return Vector2.ZERO
		goal=_nearest(VERSE[race])
		lead=0
	var start:=goal-lead
	var seek:float=bars[start]+elapsed
	if absf(seek-at)<2.5 or seek>=length-7.: return Vector2.ZERO
	var span:float=bars[start+1]-bars[start]
	previous=seek
	cooldown=14.
	changes+=1
	return Vector2(seek,span)
