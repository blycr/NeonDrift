extends RefCounted
## One attempt. Only the spare and completed delivery history cross checkpoints.
## The radio remembers a promise across a retry, but never replays the take.
var spare:=false
var first_load:=-1
var enabled:=false
var offer:=false
var contract:=false
var ready_at:=-1.
var order:=0
var held:=0.
var delivery
var opposite:=0.
var streak:=0
var jump:=-INF
var jump_start:=0
var patch:=-1.
var patch_lost:=false
var gap_start:=-1
var gap_first:=-1
var recovery_tide
var missed_current:=false
var raid_start:=-1
var wing_count:=0
var wing_hit:=false
var wing_done:=false
var rescue_at:=-1.
var switched:=false
var puddle:=-1
var puddles:=0
var wet_at:=-INF
var strip:=-1
var strip_at:=-INF
var strip_rank:=0

func begin(t) -> void:
	enabled=t.g.story.active and not t.g.demo and not Audio.showcase
	spare=enabled and t.memory.get("spare",false)
	first_load=t.memory.get("first_load",-1)

func complete(t) -> void:
	if not enabled: return
	t.memory.spare=spare
	t.memory.first_load=first_load
	if t.chapter==2: t.memory.missed_current=missed_current
	if t.g.story.link and t.g.story.chapter==0:
		t.memory.changed_order=switched

func rescue(t) -> bool:
	var g=t.g
	if not spare or g.arcade.shields!=0 or g.arcade.destroyed: return false
	spare=false
	# This reward is not a pickup at the repair fork.
	t.last_shield=1
	g.arcade.reward(&"repair",g.distance,g.pilot.lateral)
	if t.chapter==0 and t.chosen==1: t.repairs+=1
	rescue_at=g.elapsed+.76
	return true

func report(t) -> void:
	if rescue_at<0. or t.g.elapsed<rescue_at: return
	if t.g.elapsed-rescue_at>2.2 or t.g.arcade.shields==0:
		rescue_at=-1.
		return
	if t.chapter==4 and (t.g.eclipse.raid>=0. or t.g.eclipse.change>0. or t.g.eclipse.finish): return
	if t.chapter!=4 and t._approaching_event(2.7): return
	var id:=&"spare_final" if t.chapter==4 else (&"spare_used_again" if t.jokes.has(&"spare_used") else &"spare_used")
	if t._banter(id): rescue_at=-1.

# A ferry call is still valid when a different speaker occupied the radio
# on approach. Never infer a deliberate dodge from a low pickup count.
func receipt(t,cargo,again:bool) -> void:
	if not enabled: return
	var n:int=cargo.taken
	# A full tank isn't a failed catch. Keep the first useful delivery
	# for the return flight even when another ferry crosses the outer lap.
	if t.chapter==0 and first_load<0 and (n>0 or t.choices.drop_room): first_load=n
	if t.choices.drop_call==&"freight_trick":
		if t.damage_age>1.:
			if n==0: t.choices.later(t,&"freight_ground",.96)
			elif n>=3: t.choices.later(t,&"freight_gotcha",.86)
		return
	if again and (n>=3 or t.choices.skipped_drop): return
	var id:StringName
	if n==0:
		if not t.choices.drop_room: id=&"freight_full"
		elif t.choices.skipped_drop: id=&"freight_away"
		elif t.chapter==1 and first_load==0: id=&"freight_dry"
		else: id=&"freight_empty"
	elif n==cargo.COUNT:
		id=&"freight_clean"
		if t.chapter==1 and first_load==0: id=&"freight_fixed"
		if t.chapter==1 and first_load==cargo.COUNT: id=&"freight_again"
	elif n==1: id=&"freight_last" if cargo.first_taken==cargo.COUNT-1 else &"freight_one"
	elif n==cargo.COUNT-1: id=&"freight_nine"
	elif n==5 and cargo.first_taken==5: id=&"freight_back"
	elif n>=2 and n<cargo.COUNT and t.choices.drop_call!=&"" and Audio.radio_key==t.choices.drop_call:
		id=&"answer_drop_some"
	if id!=&"" and t.damage_age>1.: t.choices.later(t,id,.83,1.65)

func _promise(t,id:StringName) -> bool:
	if t.jokes.has(id):
		ready_at=t.g.elapsed
		return true
	if t._banter(id):
		t.priority=1
		ready_at=t.g.elapsed+t.quiet
		return true
	return false

func _bank(t,id:StringName) -> void:
	spare=true
	contract=false
	# Favor the agreed result over a remark about the same ramp or gate.
	t.choices.pending=&""
	if t.g.arcade.shields==0:
		rescue(t)
	else:
		t.choices.later(t,id,.81,2.4)

func _return_flight(t,old:float,dt:float) -> void:
	var g=t.g
	var s:float=g.distance
	if delivery:
		# The lane is already locked, but confirm it just before the cargo
		# arrives. Do not read an old order after the drop.
		var ahead:float=delivery.start-s
		if ahead>0. and g.speed>=32. and ahead<=t.pace()*t.ACTION_LEAD:
			var lane_id:StringName=[&"freight_l",&"freight_m",&"freight_r"][order+1]
			if not t.heard.has(lane_id): _promise(t,lane_id)
		if old>=delivery.end(): return
		if s>=delivery.start and order*g.pilot.lateral< -2.: opposite+=s-maxf(old,delivery.start)
		if s<delivery.end(): return
		var n:int=g.events.carrier.taken
		if n>=5:
			var id:=&"freight_save" if n==5 else &"freight_paid"
			if n==10 and first_load==0: id=&"freight_comeback"
			_bank(t,id)
		elif n==0:
			switched=opposite>delivery.length*.5
			t.choices.later(t,&"freight_switch" if switched else &"freight_miss",1.07)
		else: t.choices.later(t,&"freight_four" if n==4 else &"freight_few",.88)
		return
	if s<1370. or s>3930. or g.speed<38.: return
	if not offer:
		if t.damage_age<.85 or s>2200.: return
		var id:=&"freight_call_new"
		if first_load==0: id=&"freight_call"
		if first_load==10: id=&"freight_call_clean"
		offer=_promise(t,id)
		return
	if not contract:
		contract=_promise(t,&"freight_bet")
		return
	var side:=0 if absf(g.pilot.lateral)<2.1 else signi(int(g.pilot.lateral))
	if side!=order:
		held=0.
		order=side
	held+=dt
	# Hold the selection briefly. Only commit when there's room to confirm
	# ahead of the actual truck landing and the next obstacle.
	if s<3150. or (s<3830. and (g.elapsed<ready_at+.47 or held<.34)): return
	delivery=g.events.Event.new()
	delivery.kind=g.events.DROP
	delivery.side=order
	delivery.bias=4.2*order
	delivery.start=4380.
	delivery.length=224.
	g.events.schedule.append(delivery)

func _contracts(t,old:float,dt:float) -> void:
	var g=t.g
	var leg:int=g.story.chapter
	var s:float=g.distance
	if not t.heard.has(g.Book.LINK_CUES[leg]): return
	if spare:
		if leg==1 and s>2020. and s<2300. and g.arcade.hits==0 and g.speed>42.: t._banter(&"spare_saved")
		return
	if leg==0:
		_return_flight(t,old,dt)
		return
	if not contract and not offer and s>1650. and s<3900. and g.speed>42. and t.damage_age>1.2:
		# An optional offer can wait for "don't lift", but keep its last approach clear.
		if s<3000. and t.banter.lift_window(): return
		var cue:StringName=[&"spare_deck",&"spare_gate",&"spare_jump"][leg-1]
		if leg==2 and t.memory.get("missed_current",false): cue=&"drain_miss"
		offer=_promise(t,cue)
		contract=offer
	if not contract or g.elapsed<ready_at: return
	var f=g.flight
	if leg==1 and f.express and s-f.entry>=f.START+106. and s-f.entry<f.EXIT:
		_bank(t,&"spare_deck_win")
	if leg!=3: return
	if f.arc!=jump:
		jump=f.arc
		jump_start=f.collected
	# Count only the four airborne pickups. The express lane also grants
	# 'air' rewards on its deck, after the jump.
	if old<jump+105. and s>=jump+105.:
		var count:int=f.collected-jump_start
		if count>=3: _bank(t,&"spare_jump_win")
		elif count==2 and s<7800.: t.choices.later(t,&"spare_jump_two",.88)
		elif s<7800. and t.damage_age>1. and Audio.radio_key==&"spare_jump" and f.arc>=g.story.offset and (count==1 or f.reached_gem_height):
			t.choices.later(t,&"answer_jump_short" if count==1 else &"answer_chime_no",.65)

func portal(t,through:bool) -> void:
	if not contract or t.g.elapsed<ready_at: return
	if not through and streak==1 and t.damage_age>1. and Audio.radio_key in [&"spare_gate",&"drain_miss"]:
		t.choices.later(t,&"answer_gates_split",.6)
	streak=streak+1 if through else 0
	if streak>=2: _bank(t,&"spare_gate_win")

# Only call for an actual, reachable centre pickup. A consumed or missed
# item is retired by the director before the radio sees the crossing.
func _repairs(t,old:float) -> void:
	var g=t.g
	if patch>=0. and old<patch and g.distance>=patch:
		patch=-1.
		if g.arcade.shields==0:
			patch_lost=true
			t.choices.later(t,&"patch_air" if g.pilot.air>=2. or g.pilot.deck>=1. else &"patch_miss",.91)
	if g.arcade.shields>0 or t.jokes.has(&"patch_mid") or g.speed<48. or t.damage_age<1.: return
	for p in g.traffic.items:
		if not p.active or p.kind!=&"repair" or absf(p.x)>.1: continue
		var eta:float=(p.s-g.distance)/t.pace()
		if eta>1.05 and eta<=t.ACTION_LEAD and g.pilot.deck<1. and t._banter(&"patch_mid"):
			patch=p.s
			return

func _bridges(t,old:float) -> void:
	var g=t.g
	var holes=g.road.GAPS
	var s:float=g.distance
	for at:float in holes:
		if old<at-58. and s>=at-58.: gap_start=g.flight.collected
		if old<at+40. and s>=at+40. and gap_start>=0:
			var took:int=g.flight.collected-gap_start
			gap_start=-1
			if at==holes[0]: gap_first=took
			elif took==5 and t.damage_age>1.5:
				if t.heard.has(&"gap_flip"): t.choices.later(t,&"gap_rescue",.8)
				elif t.heard.has(&"gap_repeat"): t.choices.later(t,&"gap_pair",.8)
	if gap_first in [0,5] and t.damage_age>2. and g.speed>36. and s>holes[0]+60.:
		var id:=&"gap_flip" if gap_first==0 else &"gap_repeat"
		var ahead:float=holes[1]-s
		# Leave room for the jump call. At high speed the jump comes first.
		if ahead/t.pace()>Audio.sounds[id].get_length()+1.42 and t.preview(ahead,g.flight.GAP_PREVIEW,id):
			t._banter(id)

func _pulse(t,old:float) -> void:
	var g=t.g
	var e=g.events.active
	if not e: return
	if e.kind==g.events.PULSE and old<e.start and g.distance>=e.start and g.events.works.reaction<0:
		for next in g.events.schedule:
			if next.kind==g.events.TIDE and next.start>e.start and absf(next.bias)>3.:
				recovery_tide=next
				break
	if e!=recovery_tide: return
	if not (t.heard.has(&"drain_l") or t.heard.has(&"drain_r")):
		# The pulse and the recovery strip can be several hundred metres
		# apart. Never queue a lane instruction for a later, different strip.
		var ahead:float=e.start-g.distance
		if ahead<=0. or g.speed<32. or ahead>t.pace()*t.ACTION_LEAD: return
		if t.introduced.has(e.kind) and t.damage_age>.8 and g.arcade.shields>0:
			t._banter(&"drain_l" if e.bias<0. else &"drain_r")
		return
	if g.events.ride>.55 and g.speed>=g.BASE_SPEED:
		recovery_tide=null
		t.choices.later(t,&"drain_back",.69)
	elif old<e.end() and g.distance>=e.end() and g.events.ride==0. and g.arcade.energy<35.:
		recovery_tide=null
		# Remember the missed recovery for the next express race.
		missed_current=true

func _rain(t) -> void:
	var g=t.g
	var road=g.events
	var p=g.pilot
	if p.air>0. or p.rise>0. or p.deck>0. or g.speed<32.: return
	if road.touches(road.pool_at,p.lateral) and p.slide>0.:
		var at:=roundi(g.distance+road.pool_at.x)
		if puddle==at: return
		puddle=at
		puddles+=1
		wet_at=g.elapsed
		if puddles==2 and strip<0 and t.heard.has(&"radio_05"):
			t.choices.later(t,&"wet_twice",.98)
		elif t.heard.has(&"wet_twice") and not t.heard.has(&"wet_turn") and road.water.back().x>at+450.:
			t.choices.later(t,&"wet_repeat",1.12)
	elif road.touches(road.pad_at,p.lateral):
		var at:=roundi(g.distance+road.pad_at.x)
		if strip==at: return
		strip=at
		strip_at=g.elapsed
		strip_rank=g.traffic.rank
		if t.heard.has(&"wet_twice"): t.choices.later(t,&"wet_turn",.94)
		elif g.elapsed-wet_at<5. and t.heard.has(&"radio_05"): t.choices.later(t,&"wet_fix",.92)

func _ship(t,old:float) -> void:
	_rain(t)
	if strip_rank>1 and t.g.elapsed-strip_at<.8 and t.g.traffic.rank==1:
		strip_rank=1
		t.choices.later(t,&"wet_race",.82)
	var g=t.g
	var e=g.events.active
	if not e or e.kind!=g.events.TITAN or not t.heard.has(&"cargo_ship"): return
	if old<e.start+236. and g.distance>=e.start+236. and t.damage_age>1.:
		var route:int=g.events.works.picked
		if route==e.side and g.events.matching: t.choices.later(t,&"ship_side",.82)
		elif route==-e.side: t.choices.later(t,&"ship_detour",.88)
		elif route==0 and t.memory.get("ignored",0)>=2: t.choices.later(t,&"ship_under",1.06)

func wing(t) -> void:
	var g=t.g
	var f=g.eclipse
	if f.raid<0.:
		raid_start=-1
		return
	if raid_start<0:
		raid_start=g.flight.collected
		wing_hit=false
		wing_done=false
		wing_count+=1
	if wing_count>1 and f.raid<.7:
		t._banter(&"wing_l" if f.pass_side<0. else &"wing_r")
	if f.raid<3.76 or wing_done or wing_hit or t.damage_age<1.2: return
	var got:bool=g.flight.collected-raid_start==3
	var id:StringName
	if got and wing_count>1 and raid_start>=3: id=&"wing_twice"
	elif got and first_load==0: id=&"wing_zero"
	elif not got and wing_count>1 and (t.heard.has(&"wing_l") or t.heard.has(&"wing_r")): id=&"wing_skip"
	if id!=&"" and f.PASS_DURATION-f.raid>Audio.sounds[id].get_length()+.1:
		wing_done=t._banter(id)

func step(t,old:float,dt:float) -> void:
	if not enabled: return
	report(t)
	if t.g.story.link:
		_repairs(t,old)
		_contracts(t,old,dt)
	elif t.chapter==1: _bridges(t,old)
	elif t.chapter==2: _pulse(t,old)
	elif t.chapter==3: _ship(t,old)
