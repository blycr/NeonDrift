extends RefCounted
## Answers belong to the current transmission and, where applicable, to
## the particular road feature or vehicle that was visible when it began.
var prompt:StringName
var ends:=0.
var reply:StringName
var due:=0.
var expires:=0.
var road
var target
var start_x:=0.
var start_speed:=0.
var start_energy:=0.
var start_ride:=0.
var held:=0.
var moved:=0.
var turned:=false
var tapped:=false
var burst:=false
var charged_at:=-INF
var got_wake:=false
var hit_rail:=false
var started_on_gas:=false
var crossings:=0
var direction:=0
var rank:=0

func hear(t,id:StringName) -> void:
	prompt=&""
	reply=&""
	road=null
	target=null
	var g=t.g
	if not t.banter.enabled or not t.trip.audible() or Audio.radio_text.is_empty(): return
	match id:
		&"ride_glow",&"lift_l",&"lift_r",&"relay_mid",&"omen_center",&"pulse_l",&"pulse_r",&"cargo_ship",&"pack_draft",&"drain_l",&"drain_r":
			road=g.events.active
			if road==null: return
		&"riff_tail_a",&"riff_tail_c",&"tail",&"live_invite":
			target=g.traffic.draft_source
			if target==null: return
		&"riff_empty_b":
			if not g.traffic.can_suggest_draft(g.distance,g.speed): return
		&"ling_chases_alt": target=g.traffic.rivals[0]
		&"chi_chases": target=g.traffic.rivals[2]
		&"yan_chases": target=g.traffic.rivals[3]
		&"zi_follow": target=g.traffic.rivals[1]
		&"riff_boost_a",&"riff_boost_again",&"riff_boost_c",&"riff_full_a",&"riff_full_b",&"riff_full_c",&"riff_yield_c", \
		&"riff_knock_a",&"riff_knock_c",&"riff_rail_b",&"drift_key",&"drift_pad",&"tunnel_fast",&"tunnel",&"laser_help", \
		&"link_uv",&"link_grid",&"link_flux",&"link_rain",&"radio_05",&"water":
			pass
		_: return
	if id in [&"lift_l",&"lift_r"]:
		t.live.bridge=road
		t.live.bridge_call=id
		t.live.bridge_heard=false
	prompt=id
	ends=g.elapsed+Audio.radio_left
	start_x=g.pilot.lateral
	start_speed=g.speed
	start_energy=g.arcade.energy
	start_ride=g.events.ride
	started_on_gas=g.throttle and not g.braking
	rank=g.traffic.rank
	held=0.
	moved=0.
	direction=0
	crossings=0
	turned=false
	tapped=false
	burst=false
	charged_at=-INF
	got_wake=false
	hit_rail=false

func cancel() -> void:
	prompt=&""
	reply=&""

# A key tap can begin and end between two physics ticks. A pad, FLOW
# or a burst already in progress is never a fresh request from the driver.
func tap(g) -> void:
	if prompt==&"" or Audio.radio_key!=prompt: return
	tapped=true
	var a=g.arcade
	if prompt==&"riff_boost_c" and a.energy<=0. and a.flow_left<=0. and a.nitro_left<=0.:
		_answer(g,&"answer_tap_empty")

# Several other objects grant the same upper-road bonus. Only the actual
# laser crossing can confirm flying through the green opening.
func portal(g,through:bool) -> void:
	if through and prompt in [&"tunnel",&"laser_help",&"link_uv"]:
		_answer(g,&"answer_tunnel_clean")

func event(g,kind:StringName,source:StringName,value:float) -> void:
	if prompt==&"": return
	if kind in [&"damage",&"crash",&"clip"]:
		cancel()
	elif kind==&"scrape" and source==&"rail":
		hit_rail=true
	elif kind==&"boost_start" and source==&"manual" and tapped:
		burst=true
	elif kind==&"reward" and source==&"cell" and value>0. and prompt==&"omen_center" and g.events.active==road:
		charged_at=g.distance
	elif kind==&"launch" and source==&"hauler":
		if prompt==&"link_grid": _answer(g,&"answer_ramp_yes")
		if prompt==&"link_rain":
			crossings+=1
			if crossings==2: _answer(g,&"answer_refuse_jump")
	elif kind==&"bypass" and source==&"ramp":
		if prompt==&"link_grid": _answer(g,&"answer_ramp_no")
		elif prompt==&"link_rain": cancel()

func _answer(g,id:StringName) -> void:
	if prompt==&"" or reply!=&"": return
	reply=id
	due=maxf(ends+.14,g.elapsed+.24)
	expires=due+1.05

func _road(g,old:float,dt:float) -> void:
	var e=g.events
	var s:float=g.distance
	if e.active!=road or s>road.end()+65.:
		cancel()
		return
	var done:bool=old<road.end() and s>=road.end()
	match prompt:
		&"ride_glow",&"drain_l",&"drain_r":
			var ride:float=e.ride-start_ride
			if ride>=.55:
				if prompt!=&"ride_glow": return # recovery is handled by radio_run
				if start_energy>=99.9 and g.arcade.energy>=99.9: _answer(g,&"answer_strip_full")
				elif g.arcade.energy>start_energy+1.: _answer(g,&"answer_strip")
			elif done and e.ride<=0.: _answer(g,&"answer_strip_miss")
		&"lift_l",&"lift_r":
			if s<road.start+120. or s>=road.end(): return
			if e.works.picked==road.side and e.matching: _answer(g,&"answer_fast_bridge")
			elif e.works.picked==0 and g.tower.live.pending!=&"live_bridge_loss": _answer(g,&"answer_under_bridge")
			elif e.works.picked==-road.side: _answer(g,&"answer_other_bridge")
		&"pulse_l",&"pulse_r":
			if s<road.start or e.works.reaction<=0: return
			if e.works.jumped: _answer(g,&"answer_pulse_jump")
			else: _answer(g,&"answer_pulse_gap")
		&"cargo_ship":
			if s>=road.start+236. and e.works.picked==0: _answer(g,&"answer_hull")
		&"relay_mid":
			if s>=road.start and s<road.start+180.:
				if absf(g.pilot.lateral)<2.6: held+=s-maxf(old,road.start)
				elif absf(g.pilot.lateral)>4.: moved+=s-maxf(old,road.start)
			if held>=125.: _answer(g,&"answer_mid")
			elif moved>=125. and e.horizons.at_start: _answer(g,&"answer_side")
		&"omen_center":
			for mark in [.23,.52,.81]:
				var at:float=road.start+road.length*mark
				if old<at and s>=at:
					crossings+=1
					if absf(g.pilot.lateral)<3.1:
						held+=1.
						if charged_at==s: _answer(g,&"answer_omen_mid")
			if crossings==3 and held==0.: _answer(g,&"answer_omen_off")
		&"pack_draft":
			_follow(g,old,dt)

func _follow(g,old:float,dt:float) -> void:
	var traffic=g.traffic
	var car=traffic.draft_source
	var towing:bool=traffic.drafting and car!=null and car.grid>=0 and car.live and car.recovery<=0. and car.s>g.distance
	if traffic.drafting: got_wake=true
	if target==null and towing: target=car
	if target and (not target.live or not target.active or target.recovery>0. or target.finish_time!=INF):
		cancel()
		return
	if towing and car==target:
		moved=0.
		held+=dt
		if held>=.65 and g.arcade.energy>start_energy+.5:
			if prompt==&"riff_empty_b": _answer(g,&"answer_find_tail")
			elif g.elapsed>=ends+.65: _answer(g,&"answer_keep_tail")
	elif target!=null and target.s>g.distance:
		held=0.
		if absf(Input.get_axis("left_bank","right_bank"))>.35: moved+=dt
		if moved>=.34 and absf(g.pilot.lateral-target.x)>2.6 and car==null and prompt!=&"riff_empty_b":
			_answer(g,&"answer_leave_tail")
	elif prompt==&"riff_empty_b" and rank>traffic.rank and not got_wake and g.arcade.energy<=0.:
		for rival in traffic.rivals:
			if rival.old_s>old and rival.s<=g.distance and rival.live and rival.active and rival.recovery<=0. and rival.finish_time==INF:
				target=rival
				_answer(g,&"answer_no_tail")
				break

func _rival(t,age:float) -> void:
	var g=t.g
	if not t.outer._racing(target):
		cancel()
		return
	var gap:float=g.distance-target.s
	if prompt==&"zi_follow":
		if gap>9. and g.traffic.rank<6: _answer(g,&"zi_answer_front")
		elif gap< -9. and gap> -160. and age>=2. and g.traffic.rank>1: _answer(g,&"zi_answer_behind")
		return
	if prompt==&"yan_chases" and t.let_yan_by and gap< -9.:
		_answer(g,&"yan_answer_pass")
		return
	if g.braking and prompt!=&"yan_chases":
		cancel()
		return
	if not g.throttle: moved=1.
	if not started_on_gas or gap<6. or g.traffic.rank==6: return
	match prompt:
		&"yan_chases":
			if age>=1. and moved==0.: _answer(g,&"yan_answer_race")
		&"ling_chases_alt",&"chi_chases":
			if moved>0. or age>=1.5:
				if prompt==&"chi_chases": _answer(g,&"chi_answer_hold" if moved==0. else &"chi_answer_lift")
				else: _answer(g,&"ling_answer_hold" if moved==0. else &"ling_answer_lift")

func _driving(t,old:float,age:float,dt:float) -> void:
	var g=t.g
	var p=g.pilot
	var a=g.arcade
	match prompt:
		&"riff_boost_a",&"riff_boost_again":
			if not started_on_gas: cancel()
			elif g.braking: _answer(g,&"answer_brake")
			elif not g.throttle: cancel() # drive_banter owns the two lift replies
			elif age>=2.: _answer(g,&"answer_gas")
		&"riff_boost_c",&"riff_full_a",&"riff_full_b",&"riff_full_c":
			if tapped or burst or g.braking or not g.throttle or a.energy<=0. or a.flow_left>0.:
				cancel()
			elif age>=3. and t.banter.ask==prompt:
				if prompt==&"riff_boost_c": _answer(g,&"answer_tap_wait")
				elif a.energy>=99.99: _answer(g,&"answer_save")
		&"riff_yield_c":
			if g.traffic.rank==1: cancel()
			elif age>=4. and g.traffic.rank==2: _answer(g,&"answer_still_second")
		&"riff_empty_b",&"riff_tail_a",&"riff_tail_c",&"tail",&"live_invite":
			_follow(g,old,dt)
		&"riff_rail_b":
			if hit_rail and signf(p.rail_contact)==signf(start_x): _answer(g,&"answer_rail_out")
			elif absf(p.lateral)<absf(start_x)-2. and p.rail_contact==0.: _answer(g,&"answer_rail_in")
		&"riff_knock_a":
			if burst: _answer(g,&"answer_floor")
			elif started_on_gas and not g.throttle and not g.braking and g.speed<start_speed-5.:
				_answer(g,&"answer_ease")
		&"riff_knock_c":
			var steer:=Input.get_axis("left_bank","right_bank")
			if absf(steer)>.45:
				if direction*steer<0.: crossings+=1
				direction=int(signf(steer))
			held=held+dt if absf(p.velocity)<1.5 and p.rail_contact==0. else 0.
			if crossings>=4: _answer(g,&"answer_rail_shake")
			elif age>.4 and held>.9: _answer(g,&"answer_rail_hold")
		&"drift_key",&"drift_pad":
			if p.air>.2 or a.strip_time>0. or g.braking:
				cancel()
				return
			if absf(g.road.course.curvature(g.distance))>g.Track.MAX_CURVATURE*.32:
				held+=dt
				if absf(Input.get_axis("left_bank","right_bank"))>.25: turned=true
			if p.bank_time>0.: turned=true
			if started_on_gas and not g.throttle: _answer(g,&"answer_drift_lift")
			elif p.release>0: _answer(g,&"drift")
			elif age>=.5 and held>.55 and not turned: _answer(g,&"answer_drift_wide")
		&"tunnel_fast":
			if burst: _answer(g,&"answer_tunnel_hot")
			elif age>=1.4 and g.throttle and not tapped: _answer(g,&"answer_tunnel_hold")
		&"radio_05",&"water":
			if t.supplies.strip_at>ends-Audio.call_length(prompt) and t.supplies.strip_at>t.supplies.wet_at and g.speed>start_speed+3.:
				_answer(g,&"answer_ride_green")

func _still_true(t) -> bool:
	var g=t.g
	if t.choices.pending!=&"" or t.impacts.pending or t.banter.pending!=&"": return false
	if target!=null and not t.outer._racing(target): return false
	match reply:
		&"answer_gas": return g.throttle and not g.braking
		&"answer_tap_wait",&"answer_save": return not tapped and not burst and g.throttle and not g.braking and g.arcade.flow_left<=0. and g.arcade.energy>0. and (reply!=&"answer_save" or g.arcade.energy>=99.99)
		&"answer_tap_empty": return g.arcade.energy<=0. and g.arcade.flow_left<=0.
		&"answer_still_second": return g.traffic.rank==2
		&"answer_drift_wide":
			return not g.braking and g.throttle and g.pilot.air<.2 and g.arcade.strip_time<=0. and g.pilot.bank_time<=0. and absf(Input.get_axis("left_bank","right_bank"))<.25 and absf(g.road.course.curvature(g.distance))>g.Track.MAX_CURVATURE*.32
		&"answer_tunnel_hold": return not burst and not tapped and g.throttle
		&"answer_keep_tail",&"answer_find_tail": return g.traffic.drafting and target==g.traffic.draft_source and g.arcade.energy>start_energy
		&"answer_leave_tail": return not g.traffic.drafting and target.s>g.distance
		&"answer_no_tail": return g.traffic.rank<rank and g.arcade.energy<=0. and not g.traffic.drafting and target.s<g.distance
		&"answer_rail_in": return absf(g.pilot.lateral)<absf(start_x)-2. and g.pilot.rail_contact==0.
		&"answer_rail_hold": return absf(g.pilot.velocity)<1.5 and g.pilot.rail_contact==0.
		&"answer_strip_full": return g.arcade.energy>=99.9
		&"answer_ride_green": return t.supplies.strip_at>t.supplies.wet_at
		&"ling_answer_hold",&"chi_answer_hold",&"yan_answer_race":
			return g.throttle and not g.braking and target.s<g.distance and g.traffic.rank<6
		&"zi_answer_front": return target.s<g.distance and g.traffic.rank<6
		&"zi_answer_behind",&"yan_answer_pass": return target.s>g.distance and g.traffic.rank>1
	return true

# Navigation, a scored challenge and an ongoing exchange always go first.
# If their windows overlap, discard the aside instead of replaying it later.
func _room(t) -> bool:
	var g=t.g
	var s:float=g.distance-g.story.offset
	var speed:float=maxf(165.,g.speed)
	var duration:float=Audio.call_length(reply)+.55
	if g.hud.jump_window()<duration+.9 or t._approaching_event(duration): return false
	if g.story.active:
		if s+speed*duration>g.Book.FINISH-520.: return false
		if t.chapter==0 and s<6730. and s+speed*duration>=6730.: return false
		if t.chapter==0 and s>=6730. and s<t.Track.SPLIT: return false
		if t.chapter==1:
			if g.distance<g.road.HIGH and g.distance+speed*duration>g.road.HIGH-g.road.HIGH_PREVIEW: return false
			for gap in g.road.GAPS:
				if gap>g.distance and gap-g.distance<speed*duration+800.: return false
		if t.chapter==3 and g.distance<37200. and g.distance+speed*duration>=37200.: return false
		var o=t.outer
		if o.cursor<o.cues.size() and s+speed*duration>=o.cues[o.cursor][0]: return false
	return true

func step(t,old:float,dt:float) -> void:
	if prompt==&"": return
	var g=t.g
	var age:float=g.elapsed-ends
	if Audio.radio_key!=prompt or Audio.radio_text.is_empty() or not t.trip.audible() or not t.banter.enabled \
			or g.demo or g.arcade.destroyed or g.arcade.shields==0 or g.speed<20. or t.counting \
			or t.temper.active or t.parked.stunts.busy() or Audio.menu_left>0. or age>9.:
		cancel()
		return
	if reply==&"":
		if road: _road(g,old,dt)
		elif prompt in [&"ling_chases_alt",&"yan_chases",&"chi_chases",&"zi_follow"]: _rival(t,age)
		else: _driving(t,old,age,dt)
	if reply==&"": return
	if g.elapsed>expires or not _still_true(t):
		cancel()
		return
	if Audio.radio_left>0. or t.quiet>0. or g.elapsed<due or not _room(t): return
	var line:=reply
	cancel()
	if t._banter(line):
		t.banter.last_comment=g.elapsed
		t.banter.ask=&""
