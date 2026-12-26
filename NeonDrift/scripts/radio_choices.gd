extends RefCounted
## Evidence for optional replies lives for one stage. Only completed
## decisions and lines actually heard can affect a later chapter.
var pending:StringName
var due:=-1.
var valid_until:=-1.
var mic:StringName
var reaction:=false
var leaned:=0.
var faked:=false
var left_hold:=0.
var right_hold:=0.
var sampled_both:=false
var drop_event
var drop_call:StringName
var skipped_drop:=false
var drop_room:=false
var drop_away:=0.
var drop_input:=false
var mirrors:=0
var brake_beat:=0.
var after_until:=-1.
var escort_side:=0
var swapped:=false
var away_time:=0.
var wrong_way:=false
var shot_brake:=0.
var solo_wave:=-1
var tape_changes:=0

# A response to a specific maneuver expires even if the channel stays busy.
# Delivery results and mission instructions keep their own timing.
func react(t,id:StringName,wait:=.86) -> void:
	_queue(t,id,wait,t.REACTION_WINDOW,true)

func later(t,id:StringName,wait:=.94,life:=1.4) -> void:
	_queue(t,id,wait,wait+life,false)

func _queue(t,id:StringName,wait:float,window:float,immediate:bool) -> void:
	if t.g.demo or Audio.showcase or pending!=&"" or t.jokes.has(id): return
	pending=id
	reaction=immediate
	due=t.g.elapsed+wait
	valid_until=t.g.elapsed+window
	mic=Audio.radio_key

func deliver(t) -> void:
	if pending==&"": return
	var g=t.g
	if String(pending).begins_with("answer_") and (not t.trip.audible() or Audio.radio_text.is_empty() or t.damage_age<.55):
		pending=&""
		return
	if g.elapsed>valid_until or (not reaction and mic!=Audio.radio_key) or (t.chapter!=4 and g.speed<32.) or g.arcade.destroyed or (g.arcade.shields==0 and pending not in [&"patch_air",&"patch_miss"]):
		pending=&""
		return
	if g.elapsed<due or (not reaction and (t.quiet>0. or Audio.radio_left>0.)): return
	if not _still_true(t):
		pending=&""
		return
	if t.chapter==0 and t.plan==t.NONE and String(pending).begins_with("freight_"):
		# Leave a full short instruction and steering time at FLOW speed.
		if (t.Track.SPLIT-g.distance)/maxf(g.speed,80.)<Audio.sounds[pending].get_length()+2.38:
			pending=&""
			return
	if t.chapter==4:
		if g.eclipse.raid>=0. or g.eclipse.finish or g.eclipse.death>=0. or g.eclipse.change>0.: return
	elif g.story.link:
		if g.distance+Audio.sounds[pending].get_length()*g.arcade.FLOW_SPEED+75.>g.Book.FINISH: return
	elif t._approaching_event(Audio.sounds[pending].get_length()+.65): return
	if t._banter(pending,reaction):
		if pending in [&"freight_save",&"freight_comeback",&"freight_paid",&"spare_jump_win",&"spare_deck_win",&"spare_gate_win"]:
			t.priority=1
		if pending==&"count_brake": after_until=g.elapsed+Audio.radio_left+2.
		pending=&""

# A decision can be worth remembering while its advice is already stale.
func _still_true(t) -> bool:
	var g=t.g
	match pending:
		&"answer_deck_low": return not g.flight.express
		&"answer_shot": return g.eclipse.hp not in [0,1,3,6] and not g.eclipse.finish
		&"answer_gates_split": return t.supplies.streak==0 and not t.supplies.spare
		&"answer_chime_no",&"answer_jump_short": return not t.supplies.spare and g.flight.arc==t.supplies.jump
		&"wet_race": return g.traffic.rank==1
		&"wet_twice",&"wet_repeat": return t.supplies.strip_at<t.supplies.wet_at
		&"wet_fix",&"wet_turn": return t.supplies.strip_at>=t.supplies.wet_at
		&"patch_miss",&"patch_air": return g.arcade.shields==0
		&"patch_spare": return g.arcade.shields==3
		&"freight_full": return g.arcade.energy>=95.
		&"drain_back": return g.speed>=g.BASE_SPEED
		&"deck_free",&"deck_recover": return g.flight.express
	return true

func plaza(t,s:float,dt:float) -> void:
	var g=t.g
	if g.demo or t.plan==t.NONE or t.chosen!=t.NONE or s<t.Track.FAN or s>=t.Track.SPLIT: return
	if t.damage_age<1.7 or g.speed<42.:
		leaned=0.
		left_hold=0.
		right_hold=0.
		sampled_both=false
		faked=false
		return
	var x:float=g.pilot.lateral
	# The first commitment must last longer than a lateral dodge.
	leaned=leaned+dt if x*t.plan>7. and g.pilot.dash<=0. else 0.
	if leaned>=.36: faked=true
	if left_hold<.28:
		left_hold=left_hold+dt if x< -8.5 and g.pilot.dash<=0. else 0.
	elif not sampled_both:
		right_hold=right_hold+dt if x>8.5 and g.pilot.dash<=0. else 0.
		sampled_both=right_hold>=.24

func fork_line(t) -> StringName:
	if sampled_both and t.chosen==0: return &"fake_middle"
	if faked and t.chosen==-t.plan: return &"fake_right" if t.chosen>0 else &"fake_left"
	return &""

# The carrier is reused across deliveries. The scheduled event is unique.
func begin_drop(e,call_id:StringName=&"") -> void:
	if e!=drop_event:
		drop_event=e
		drop_call=&""
		skipped_drop=false
		drop_room=false
		drop_away=0.
		drop_input=false
	if call_id!=&"": drop_call=call_id

func drop(t,old:float) -> void:
	var g=t.g
	var e=g.events.active
	if g.demo or not e or e.kind!=g.events.DROP or not g.events.carrier.broadcast: return
	begin_drop(e)
	var s:float=g.distance
	var cargo=g.events.carrier
	var side:=signf(cargo.lane)
	var close:bool=s<e.start and e.start-s<=t.pace()*t.ACTION_LEAD
	var trick:bool=t.chapter==1 and t.supplies.first_load==0 and t.memory.get("changed_order",false)
	if trick and close and t.damage_age>1.5 and t.introduced.has(e.kind):
		if t._banter(&"freight_trick"): drop_call=&"freight_trick"
	if not trick and t.chapter==1 and t.memory.get("missed_drop",false) and close:
		if t.gaps_called.has(g.road.GAPS[-1]) and g.speed>55. and t.damage_age>2.:
			var id:=&"drop_again_l" if side<0. else &"drop_again_r"
			if t._banter(id): drop_call=id
	var again:=drop_call in [&"drop_again_l",&"drop_again_r"]
	if not trick and t.chapter==1 and t.supplies.first_load==0 and not t.memory.get("missed_drop",false) and close and t.damage_age>1.5 and t.introduced.has(e.kind):
		if drop_call==&"":
			var id:=&"freight_left" if side<0. else &"freight_right"
			if t._banter(id): drop_call=id
	if s>=e.start and g.arcade.energy<95.: drop_room=true
	if s>=e.start and Input.get_axis("left_bank","right_bank")*side< -.55: drop_input=true
	if g.pilot.lateral*side< -2. and s>e.start: drop_away+=maxf(0.,minf(s,e.end())-maxf(e.start,old))
	if old>=e.end() or s<e.end(): return
	var briefed:=again or drop_call in [&"drop_l",&"drop_r"]
	skipped_drop=briefed and t.damage_age>=3. and drop_room and drop_input and cargo.taken==0 and drop_away>e.length*.5
	t.supplies.receipt(t,cargo,again)
	if t.damage_age<3.: return
	if again:
		if cargo.taken>=3: later(t,&"drop_took",.72)
		elif skipped_drop: later(t,&"drop_skipped",.75)

func hurdles(t,old:float) -> void:
	var g=t.g
	if g.demo or not t.upper: return
	for bar:float in g.road.HURDLES:
		var at:float=g.road.HIGH+bar
		if old<at and g.distance>=at and (g.pilot.lateral-4.2)*g.road.opening(bar)< -.48:
			mirrors+=1

func settle(t) -> StringName:
	if t.wager==0 and t.hurdles>0: return &"bars_bail"
	if t.wager<0 and t.hurdles==3: return &"bars_mirror" if mirrors==3 else &"bars_all"
	return &""

func count(t,dt:float) -> void:
	var g=t.g
	if g.demo or not t.heard.has(&"count_go") or t.damage_age<1. or g.distance>25400.: return
	if t.heard.has(&"count_brake"):
		if g.elapsed<after_until and Audio.radio_key==&"count_brake" and Audio.radio_left<.5 and g.arcade.mode==&"manual" and g.throttle:
			after_until=-1.
			react(t,&"count_after",.82)
		return
	if not t.counting or t.boost_at>=0. or Audio.radio_key!=&"count_go" or g.arcade.energy<8.: return
	brake_beat=brake_beat+dt if g.braking else 0.
	if brake_beat>=.38 and g.speed>35. and g.elapsed<t.count_until:
		t.counting=false
		react(t,&"count_brake",.48)

func escort(t,side:int) -> void:
	if t.g.demo or side==0: return
	if t.damage_age<1.5:
		escort_side=0
		swapped=false
		return
	if escort_side==-side: swapped=true
	escort_side=side

# Use the live truck and portal actors. Generated stations move when the
# road bends, so the screenplay's nominal distances are not trigger points.
var aligned:=-1.
var dodge_first:=false
var last_boost:=-INF
var last_brake:=-INF
var low_deck:=-INF
var on_deck:=false
var fast_count:=0
var last_gate:=0.
var last_open:=false
var fixes:=0

func traffic(t,old:float) -> void:
	var g=t.g
	if g.demo or g.distance<=old or not (g.story.link or t.chapter==2): return
	if g.story.link and not t.heard.has(g.Book.LINK_CUES[g.story.chapter]): return
	if g.arcade.mode==&"manual": last_boost=g.distance
	if g.braking: last_brake=g.distance
	for e in g.traffic.actors:
		if not e.active or not e.live or e.grid>=0 or e.anchor<=old: continue
		if e.portal and e.kind==&"laser":
			if g.distance>=e.anchor: portal(t,e)
		elif g.story.link and e.ramp_truck:
			ramp(t,e)
	if not g.story.link or g.story.chapter!=1: return
	var f=g.flight
	if f.fast_lanes>fast_count:
		fast_count=f.fast_lanes
		on_deck=true
		if t.heard.has(&"deck_brake"): react(t,&"deck_recover")
		elif f.entry-last_boost>440. and g.arcade.energy>=g.arcade.NITRO_COST:
			react(t,&"deck_free")
	if on_deck and not f.express:
		on_deck=false
		if g.distance-f.entry<f.EXIT-45. and t.damage_age>2.:
			if pending in [&"deck_free",&"deck_recover"]: pending=&""
			react(t,&"deck_leave")
	if g.distance-low_deck>=170. and g.distance-low_deck<195. and t.damage_age>2.:
		low_deck=-INF
		react(t,&"deck_brake",.28)

func ramp(t,e) -> void:
	var g=t.g
	var left:float=e.anchor-g.distance
	var gap:float=absf(g.pilot.lateral-e.x)
	if left>0.:
		if left>70. and left<210. and gap<1.55: aligned=e.anchor
		return
	var clean:bool=t.damage_age>2. and not e.touched
	var bypass:bool=clean and not e.launched and gap>3.6 and g.pilot.air<.2
	match g.story.chapter:
		0:
			if e.serial==0 and bypass and aligned==e.anchor:
				react(t,&"ramp_dodge")
			elif e.serial>0 and e.launched and t.heard.has(&"ramp_dodge") and clean:
				react(t,&"ramp_pick")
		1:
			if e.express_ramp and e.launched and not g.flight.express and clean and e.anchor-last_brake<90.:
				low_deck=e.anchor
			elif e.express_ramp and e.launched and not g.flight.express and clean and Audio.radio_key in [&"link_flux",&"spare_deck",&"miles_thrusters"]:
				later(t,&"answer_deck_low",.93)
		3:
			if e.serial==0: dodge_first=bypass
			if e.serial==1 and dodge_first and clean:
				if e.launched: react(t,&"ramps_one")
				elif bypass: react(t,&"ramps_none_again" if t.jokes.has(&"ramp_pick") else &"ramps_neither")

func portal(t,e) -> void:
	var g=t.g
	t.live.portal(t,e.x)
	t.answers.portal(g,t.live.cleared==g.distance and not e.touched)
	var delta:float=absf(g.pilot.lateral-e.x)
	if g.story.link and g.story.chapter==2 and Audio.radio_key==&"link_uv" and delta>g.traffic.OPEN_HALF and not e.touched and t.damage_age>2. and not e.hot and g.pilot.air<.1:
		later(t,&"answer_gate_air",.68)
	if not g.story.link:
		if t.heard.has(&"radio_04") and not e.hot and not e.touched and delta>g.traffic.OPEN_HALF and t.damage_age>2. and g.pilot.air<.1:
			if not t.counting and (e.anchor<21200. or e.anchor>24800.) and not t._approaching_event(4.5):
				react(t,&"dark_twice" if t.heard.has(&"dark_cut") else &"dark_cut")
		return
	if g.story.chapter!=2: return
	var changed:bool=e.x*last_gate<0.
	var through:bool=not e.touched and delta<2.05 and g.pilot.air<.6
	if changed and last_open and e.touched and absf(g.pilot.lateral-last_gate)<2.05 and not g.arcade.destroyed:
		later(t,&"gate_follow",.77)
	if t.heard.has(&"gate_follow"):
		if not through: fixes=0
		elif changed:
			fixes+=1
			if fixes==2: later(t,&"gate_fix")
	last_gate=e.x
	last_open=through
	t.supplies.portal(t,through)

func fight(t,dt:float) -> void:
	var g=t.g
	var f=g.eclipse
	if g.demo or f.wave<0 or f.raid>=0. or f.change>0. or f.finish or f.death>=0.: return
	if f.wave==t.ring_wave and Audio.radio_key in [&"real_l",&"real_r"] and f.beat<f.ring_time:
		var sign_x:=signf(f.gate_x)
		var opposite:bool=f.beat>f.CONTACT+.68 and Input.get_axis("left_bank","right_bank")*sign_x< -.48
		away_time=away_time+dt if opposite else 0.
		if away_time>.23 and g.pilot.lateral*sign_x< -3. and t.damage_age>1.: wrong_way=true
	if f.armed and f.wave==t.shot_wave and Audio.radio_key==&"shot_now" and Audio.radio_left<.35:
		shot_brake=shot_brake+dt if g.braking else 0.

func miss(t,reason:StringName) -> bool:
	var g=t.g
	var f=g.eclipse
	if g.demo or f.wave<0 or t.damage_age<1.: return false
	if reason==&"miss_ring" and f.wave==t.ring_wave and wrong_way and f.gate_x*g.pilot.lateral<0. and absf(g.pilot.lateral)>3.:
		t.ring_reply=&"ring_doubt"
		t.ring_delay=.92
		solo_wave=f.wave+1
		return true
	if reason==&"miss_hold" and shot_brake>=.25 and g.braking and f.wave==t.shot_wave:
		react(t,&"shot_brake",.65)
		return true
	return false

func tape_line(side:int) -> StringName:
	if tape_changes>1: return &"tape_many_keep" if side<0 else &"tape_many_erase"
	if tape_changes==1: return &"tape_rescue" if side<0 else &"tape_change"
	return &"tape_wait" if side==0 else (&"tape_save" if side<0 else &"tape_erase")
