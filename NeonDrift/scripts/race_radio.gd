extends RefCounted
## Short reactions to an actual pass or input. One pending observation per
## race, never a backlog. The live rank is updated after all vehicle motion.
var pending:StringName
var observed:=-INF
var expected:=0
var last_call:=-INF
var calls:=0
var rank:=0
var stable:=0.
var held_first:=false
var bridge
var bridge_call:StringName
var bridge_heard:=false
var lost_at:=-INF
var lost_to
var gained_at:=-INF
var gained_from:=0
var rear_gap:=INF
var rear
var towed
var last_boost:=-INF
var last_drift:=-INF
var near:=-INF
var last_laser:=-INF
var cleared:=-INF
var gates:=0
var last_side:=0.
var last_gate:=-INF
var drifts:=0
var fast:=false

var bumped: StringName
var bump_at:=-INF
var bump_spoken:=-INF
var bump_lines:=""
var bump_last:={}
var bump_driver:=-1
var bump_ahead:=false
var bump_rng:=RandomNumberGenerator.new()

# Letters follow the approved take order a-j for each driver.
func _bump_pool(g,driver:int,style:StringName,again:bool,first:bool) -> String:
	var strong:=style!=&"rub"
	var pool:=""
	match driver:
		0:
			pool="acdeh" if strong else "bcdf"
			if again: pool+="gij"
		1:
			pool="abefh" if strong else "abfh"
			if style==&"dash": pool+="c"
			if again: pool+="di"
			if absf(g.road.course.turn_at(g.distance,g.pilot.lateral))<.0003: pool+="g"
			if style==&"ram" and g.arcade.mode==&"manual": pool+="j"
		2:
			pool="abcefj" if strong else "bde"
			if g.throttle: pool+="g"
			if first: pool+="h"
			if strong and bump_ahead: pool+="i"
		3:
			pool="abdh" if strong else "abdf"
			if first: pool+="c"
			if again: pool+="i"
			if style==&"dash":
				pool+="ej"
				if g.dash_double_tap: pool+="g"
		4:
			pool="adfj"
			if bump_ahead: pool+="bc"
			if again: pool+="ehi"
	return pool

func bump(t,driver:int,style:StringName) -> void:
	var now:float=t.g.elapsed
	var first:=not bump_last.has(driver)
	var again:bool=now-bump_last.get(driver,-INF)<25.
	bump_last[driver]=now
	if not t.trip.audible() or now-bump_spoken<5. or now-bump_at<.35: return
	bumped=Audio.DRIVER_GRID.find_key(driver)
	bump_driver=driver
	bump_ahead=t.g.traffic.rivals[driver].s>=t.g.distance
	bump_lines=_bump_pool(t.g,driver,style,again,first)
	bump_at=now

func _pick_bump(history:Array,pool:String) -> StringName:
	# Draw unused eligible takes first. Once exhausted, recycle the oldest
	# eligible half, leaving the most recently heard lines out of the draw.
	var fresh:=[]
	for letter in pool:
		if not history.has(letter): fresh.append(letter)
	if fresh.is_empty():
		for letter in history:
			if pool.contains(letter): fresh.append(letter)
		fresh.resize(maxi(1,fresh.size()/2))
	var pick:String=fresh[bump_rng.randi_range(0,fresh.size()-1)]
	return StringName(str(bumped)+"_bump_"+pick)

func reply_to_bump(t) -> void:
	if bumped==&"": return
	var now:float=t.g.elapsed
	if now-bump_at>1.6 or not t.trip.audible() or t.impacts.pending:
		bumped=&""
		return
	if t.choices.pending!=&"" or (t.g.events.active and t.g.events.active.kind==t.g.events.DROP): return
	if now-bump_at<.1 or Audio.radio_left>0. or t.quiet>.25: return
	var pool:=bump_lines
	if bumped==&"bai" and bump_ahead and t.g.traffic.rivals[bump_driver].s<t.g.distance:
		pool=pool.replace("b","").replace("c","")+"g"
	var history:Array=t.bump_history.get(bumped,[])
	var id:=_pick_bump(history,pool)
	if t._approaching_event(Audio.call_length(id)+.35): return
	if t.say(id,false,false,true):
		var letter:=str(id).right(1)
		history.erase(letter)
		history.append(letter)
		t.bump_history[bumped]=history
		bump_spoken=now
		bumped=&""
		pending=&""
		last_call=now

func passed_tow(t) -> bool:
	return towed!=null and t.g.elapsed-t.borrowed<4. and towed.active and towed.live and towed.recovery<=0. and towed.finish_time==INF and towed.s<t.g.distance

func _available(t,id:StringName) -> bool:
	return not t.jokes.has(id) and Audio.sounds.has(id)

func _offer(t,id:StringName,place:=0) -> void:
	var g=t.g
	if not _available(t,id) or g.elapsed<7. or g.speed<50. or t.damage_age<1.35: return
	if g.elapsed-last_call<14. or g.elapsed-t.banter.last_comment<4.5: return
	if t.banter.pending!=&"" or t.banter.waiting_for_driver() or t.impacts.pending or t.choices.pending!=&"": return
	if pending!=&"" and place==0: return
	pending=id
	observed=g.elapsed
	expected=place

func event(t,kind:StringName,source:StringName) -> void:
	var g=t.g
	var now:float=g.elapsed
	if not t.trip.audible() or g.story.preview>0.: return
	if kind==&"damage" or kind==&"scrape":
		pending=&""
		near=-INF
		gates=0
		drifts=0
		if source==&"laser": last_laser=now
	elif kind==&"boost_start" and source==&"manual":
		last_boost=now
		if g.pilot.air>1.5: _offer(t,&"live_air")
		elif now-last_drift<.85: _offer(t,&"live_drift")
	elif kind==&"reward":
		match source:
			&"upper":
				cleared=g.distance
				gates+=1
			&"shift_near",&"near":
				if source==&"shift_near": _offer(t,&"live_dash")
				elif now-near<4.5 and now-near>.25: _offer(t,&"live_close" if not t.jokes.has(&"live_close") else &"live_streak")
				near=now

func portal(t,side:float) -> void:
	# The swept gate test, not lateral position a frame later, awards upper.
	if t.g.distance!=cleared:
		gates=0
		if pending in [&"live_green",&"live_chain",&"live_return",&"live_six",&"live_cross"]: pending=&""
		return
	var cross:bool=gates>=2 and last_side< -1. and side>1. and t.g.elapsed-last_gate<4.
	last_side=side
	last_gate=t.g.elapsed
	# A shield contract or an active three-gate challenge has its own count.
	if t.supplies.contract or (t.outer.started and not t.outer.settled and t.outer.mission in [t.outer.STREAK,t.outer.BEAT]): return
	if t.g.elapsed-last_laser<=9.:
		last_laser=-INF
		_offer(t,&"live_return")
	elif gates==2: _offer(t,&"live_green")
	elif gates==3: _offer(t,&"live_chain")
	elif gates==6: _offer(t,&"live_six")
	elif cross: _offer(t,&"live_cross")

func _change(t,old:float,place:int) -> void:
	var g=t.g
	var now:float=g.elapsed
	if expected!=0: pending=&""
	# Require a real crossing by a racing opponent. A recovery, a respawn
	# or a new grid is never a pass. Remember which car won the duel.
	var passed
	var overtook
	for e in g.traffic.rivals:
		if not e.live or not e.active or e.recovery>0. or e.finish_time!=INF: continue
		if e.old_s>old and e.s<=g.distance: passed=e
		if e.old_s<=old and e.s>g.distance: overtook=e
	if place>rank and overtook:
		lost_at=now
		lost_to=overtook
		gained_at=-INF
		if bridge and old>=bridge.start and g.distance<=bridge.end()+120. and g.events.works.picked==0 and not g.braking and now>t.banter.yielding_until and _available(t,&"live_bridge_loss"):
			pending=&"live_bridge_loss"
			observed=now
			expected=place
			t.answers.cancel()
		elif stable>=2. and not g.braking and now>t.banter.yielding_until:
			if rank==1 and place==2: _offer(t,&"live_lost",place)
			elif rank==3 and place==4: _offer(t,&"live_out",place)
	elif place<rank and passed:
		if now-gained_at>3.:
			gained_at=now
			gained_from=rank
		var options:Array[StringName]=[]
		if place==1:
			if held_first: options.append(&"live_retake")
			if now-last_boost<=1.5: options.append(&"live_spray")
			options.append(&"live_lead")
		if passed==lost_to and now-lost_at<5. and now-lost_at>=.8: options.append(&"live_duel")
		if passed==towed and passed_tow(t): options.append(&"live_wake")
		if gained_from-place==2: options.append(&"live_pair")
		if place==2: options.append(&"live_second")
		if place==3: options.append(&"live_third")
		if place==4: options.append(&"live_fourth")
		for id in options:
			if _available(t,id):
				_offer(t,id,place)
				break
	# The board can also change on recovery or at a timing line. Report
	# the new position without inventing a pass or naming an opponent.
	if expected!=place or pending==&"":
		var line:=rank_line(rank,place)
		if overtook and place>rank and not _available(t,line): line=&"play_overtaken"
		_offer(t,line,place)
	stable=0.
	rank=place

static func rank_line(before:int,after:int) -> StringName:
	if before==after or before<1 or before>6 or after<1 or after>6: return &""
	return StringName(("play_up" if after<before else "play_down")+str(after))

func _watch_rear(t) -> void:
	var g=t.g
	var car
	var gap:=INF
	for e in g.traffic.rivals:
		if e.s>=g.distance or not e.live or not e.active or e.finish_time!=INF or e.recovery>0.: continue
		if g.distance-e.s<gap:
			car=e
			gap=g.distance-e.s
	if car and car==rear and stable>3.:
		if rear_gap>=30. and gap<30.: _offer(t,&"live_mirror",1)
		if rear_gap<100. and gap>=100.: _offer(t,&"live_gap",1)
	rear=car
	rear_gap=gap

func _valid(t) -> bool:
	var g=t.g
	if expected!=0 and g.traffic.rank!=expected: return false
	match pending:
		&"live_mirror": return rear!=null and rear_gap<30. and rear.pace>g.speed
		&"live_gap": return rear!=null and rear_gap>=100.
		&"live_duel": return lost_to!=null and lost_to.live and lost_to.recovery<=0. and lost_to.s<g.distance
		&"live_wake": return passed_tow(t)
		&"live_invite": return g.traffic.can_suggest_draft(g.distance,g.speed,true)
		&"live_drift",&"live_rhythm": return not g.braking
		&"live_green": return gates==2
		&"live_chain": return gates==3
		&"live_six": return gates==6
		&"live_thousand": return g.speed*3.6>=1000.
	return true

func step(t,old:float,dt:float) -> void:
	var g=t.g
	var b=t.banter
	var place:int=g.traffic.rank
	if not t.trip.audible() or g.story.preview>0. or g.speed<35. or place<1 or place>6:
		bridge=null
		rank=0
		stable=0.
		rear=null
		gates=0
		drifts=0
		near=-INF
		lost_to=null
		gained_at=-INF
		fast=g.speed*3.6>=1000.
		pending=&""
		return
	if bridge:
		if g.distance>bridge.end()+120. or (g.distance>=bridge.start and g.events.works.picked!=0) or (not bridge_heard and Audio.radio_key!=bridge_call):
			bridge=null
		elif Audio.radio_left<=0. and not Audio.radio_text.is_empty():
			bridge_heard=true
	if g.pilot.release==3 and g.elapsed-last_drift>.4:
		drifts=drifts+1 if g.elapsed-last_drift<7. else 1
		last_drift=g.elapsed
		if drifts>=3: _offer(t,&"live_rhythm")
	if not fast and g.speed*3.6>=1000. and t.outer.mission!=t.outer.SPEED: _offer(t,&"live_thousand")
	fast=g.speed*3.6>=1000.
	if rank==0: rank=place
	if place!=rank: _change(t,old,place)
	stable+=dt
	if place==1:
		if stable>=1.5: held_first=true
		_watch_rear(t)
	else:
		rear=null
		if b.draft>=1.45 and b.draft-dt<1.45 and g.traffic.can_suggest_draft(g.distance,g.speed,true):
			_offer(t,&"live_invite",place)
	if pending==&"": return
	var age:float=g.elapsed-observed
	if pending==&"live_bridge_loss":
		if age>2.6 or not _valid(t) or not lost_to or not t.outer._racing(lost_to) or lost_to.s<=g.distance or t.impacts.pending or t.damage_age<age:
			pending=&""
			return
		if age<.45 or not bridge_heard or Audio.radio_left>0. or t.quiet>0.: return
		if t.choices.pending==&"" and not t.counting and not t._approaching_event(Audio.call_length(pending)+.5) and t._banter(pending,true):
			last_call=g.elapsed
			pending=&""
			bridge=null
		return
	if age>t.REACTION_WINDOW or t.impacts.pending or b.pending!=&"" or g.elapsed-b.last_comment<4.5 or t.choices.pending!=&"":
		pending=&""
		return
	if age<.6: return
	if not _valid(t) or b.waiting_for_driver() or t.answers.reply!=&"":
		pending=&""
		return
	if String(pending).begins_with("play_") and (Audio.radio_left>0. or g.elapsed-t.scene_calls.last_voice<1.2): return
	# A direct reply, a hazard or a voice lesson wins. Only interrupt
	# optional crew chatter, not a previous reaction to this driver.
	if Audio.radio_left>0. and not (t.can_cut_chatter() and t.outer.on_air==Audio.radio_key): return
	if not b._room(t,pending,true) or not t._banter(pending,true): return
	last_call=g.elapsed
	calls+=1
	if not g.check_id.is_empty(): print("LIVE ",pending," rank=",place," age=",snappedf(age,.01)," s=",roundi(g.distance))
	pending=&""
