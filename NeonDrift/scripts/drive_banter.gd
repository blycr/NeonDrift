extends RefCounted
## Optional driving chatter. One roll per completed action, never per frame.
## Only a new action can answer a dare. There is no timer for the punchline.
var rng:=RandomNumberGenerator.new()
var g
var enabled:=false
var rest:=0.
var openings:=0
var silence:=0.
var pending:StringName
var previous_call:StringName
const HOLD_GAS:=[&"riff_boost_a",&"riff_boost_again"]
const PRAISE:=[&"drift",&"close",&"ram",&"tail"]
var due:=0.
var responding:=false
var focused:=false
var queued_at:=-INF
var last_comment:=-INF
var covered:={}
var taps:=0
var last_tap:=-INF
var topic:StringName
var side:=0
var ask:StringName
var until:=-1.
var asked_side:=0
var recent:={}
var runs:={}
var repair:=-INF
var boost:=-INF
var brake:=0.
var empty:=0
var empty_at:=-INF
var full:=0.
var draft:=0.
var truck:=-INF
var truck_time:=0.
var truck_pass:=-INF
var first:=0.
var yielding_until:=-INF
var full_due:=false
var rank:=0
var dash_at:=-INF
var dash_side:=0
var dashing:=false
var switches:=0

func begin(game) -> void:
	g=game
	enabled=not g.demo and not Audio.showcase and (not g.story.active or (not g.story.auto and g.story.preview==0. and g.story.chapter<4))
	rank=g.traffic.rank

func _listening() -> bool:
	return enabled and Audio.voice_enabled and not AudioServer.is_bus_mute(0)

func _unused(id:StringName) -> bool:
	return Audio.sounds.has(id) and not g.profile.drive_lines.has(id)

# Old saves may already have spent the original encouragement. The
# second take gives them a chance to answer it without clearing history.
func _gas_prompt() -> StringName:
	for id in HOLD_GAS:
		if g.tower.heard.has(id): return &""
	for id in HOLD_GAS:
		if _unused(id): return id
	return &""

# First impressions come in pairs. Only expose the stronger takes to a
# driver who actually repeated the action within the observation window.
func _pick(key:StringName,n:int) -> StringName:
	var prefix:="riff_"+String(key)+"_"
	if key==&"ignore": return &"riff_ignore"
	if n>=2:
		for suffix in ["c","d"]:
			var line:=StringName(prefix+suffix)
			if _unused(line): return line
		return &""
	var first_take:=rng.randi_range(0,1)
	for i in 2:
		var id:=StringName(prefix+("a" if i==first_take else "b"))
		if id==&"riff_boost_a": id=_gas_prompt()
		if _unused(id): return id
	return &""

func waiting_for_driver() -> bool:
	if ask==&"" or Audio.radio_key!=ask or g.elapsed>until: return false
	return ask in HOLD_GAS or ask in [&"riff_jump_a",&"riff_skip_c",&"riff_boost_c",&"riff_dash_c",
			&"riff_full_a",&"riff_full_b",&"riff_full_c",&"riff_tail_a",&"riff_tail_c",
			&"riff_rail_c",&"riff_yield_a",&"riff_yield_b",&"riff_yield_c"]

func _answer(key:StringName,direction:int) -> StringName:
	if ask==&"" or Audio.radio_key!=ask or g.elapsed>until: return &""
	match ask:
		&"riff_rail_c":
			if key==&"rail": return &"riff_rail_same" if direction==asked_side else &"riff_rail_other"
		&"riff_jump_a",&"riff_skip_c":
			if key==&"jump": return &"riff_jump_yes" if ask==&"riff_jump_a" else &"riff_skip_yes"
			if key==&"skip": return &"riff_jump_no" if ask==&"riff_jump_a" else &"riff_skip_no"
		&"riff_dash_c":
			if key==&"shift": return &"riff_dash_l" if direction<0 else &"riff_dash_r"
		&"riff_boost_c":
			if key==&"boost": return &"riff_boost_yes"
			if key==&"stop": return &"riff_boost_no"
		&"riff_full_a",&"riff_full_b",&"riff_full_c":
			if key==&"boost": return &"riff_spend"
		&"riff_tail_a",&"riff_tail_b",&"riff_tail_c":
			if key==&"pass": return &"riff_pass"
		&"riff_yield_a",&"riff_yield_b",&"riff_yield_c":
			if key==&"lead": return &"riff_lead"
	return &""

func _notice(key:StringName,rare:=false,direction:=0) -> void:
	var now:float=g.elapsed
	var age:float=now-recent.get(key,-INF)
	if age<.55 and key!=&"shift" and _answer(key,direction)==&"": return
	var span:=38. if key in [&"jump",&"skip",&"hit",&"patch",&"drift",&"full",&"tail",&"yield"] else 14.
	var count:int=runs.get(key,0)+1 if age<=span else 1
	recent[key]=now
	runs[key]=count
	if key==&"jump": runs[&"skip"]=0
	if key==&"skip": runs[&"jump"]=0
	var answer:=_answer(key,direction)
	if answer!=&"":
		ask=&""
		if _unused(answer):
			_queue(answer,key,direction,true)
			# An action during the request is real. Wait for the last word
			# and let any newer transmission invalidate the response.
			queued_at+=Audio.radio_left
			due=maxf(due,queued_at+.15)
		return
	if key in [&"stop",&"shift",&"pass",&"lead",&"tap",&"wake"]: return
	# If the first aside wasn't a dare, doing the same thing twice more
	# can turn it into one. At most: first impression, dare, one answer.
	if count>=3 and key==topic and ask!=&"" and ask==Audio.radio_key and now<=until and Audio.radio_left<=0.:
		if key in [&"rail",&"rub",&"hit",&"skip",&"boost",&"empty",&"brake",&"dash",&"yield",&"jump"] \
				and (String(ask).ends_with("_a") or String(ask).ends_with("_b")):
			ask=&""
			if rng.randf()<.70:
				var follow:=_pick(key,count)
				if follow!=&"": _queue(follow,key,direction,true)
			return
	if rest>0. or pending!=&"": return
	if key in PRAISE and g.tower.jokes.has(key): return
	if key!=&"ignore" and silence<3.2: return
	var chance:=.55 if rare else .10
	if count>=2: chance=maxf(chance,.46 if count==2 else .70)
	if rng.randf()>=chance: return
	var id:=_pick(key,count)
	if id!=&"" and _unused(id): _queue(id,key,direction,false)

func _queue(id:StringName,key:StringName,direction:int,reply:bool) -> void:
	pending=id
	previous_call=Audio.radio_key
	topic=key
	side=direction
	responding=reply
	focused=false
	queued_at=g.elapsed
	due=g.elapsed+rng.randf_range(.62,.90)

# Keep the first random impression and any live dare. Repeated deliberate
# input earns one timely opening even when a compliment used the last roll.
func _action(key:StringName,rare:=false) -> void:
	var now:float=g.elapsed
	var seen:float=recent.get(key,-INF)
	_notice(key,rare)
	if seen==recent.get(key,-INF) or (pending!=&"" and responding): return
	var count:int=runs.get(key,0)
	match key:
		&"jump",&"skip",&"brake",&"dash":
			if count<2: return
		&"boost":
			if count<3: return
		&"empty",&"full",&"tap",&"yield",&"ram",&"wake": pass
		_: return
	var group:=&"boost" if key==&"tap" else key
	if covered.has(group) or now-last_comment<9.: return
	if key in PRAISE and g.tower.jokes.has(key): return
	# A player drumming on a control may also pass a truck. Avoid changing
	# the subject to that incidental bypass in the middle of the gesture.
	if key==&"skip" and (now-boost<2. or now-dash_at<1.5 or now-empty_at<1.5): return
	if pending!=&"" and focused and topic!=key and key not in [&"jump",&"brake",&"boost",&"tap",&"dash"]: return
	var id:StringName
	if key==&"wake":
		id=&"riff_tail_b"
	elif key==&"tap":
		id=&"riff_boost_d" if _unused(&"riff_boost_d") else &"riff_boost_c"
	elif key==&"boost" and g.tower.chapter==0 and g.distance<6730. and _gas_prompt()!=&"":
		id=_gas_prompt()
	elif key in [&"jump",&"skip"] and g.tower.chapter==0 and g.distance<g.tower.Track.SPLIT:
		# Before the split use a compact take; allow the route answer to land.
		id=_pick(key,1)
	elif key==&"jump" and count==2 and _unused(&"riff_jump_a"):
		id=&"riff_jump_a"
	else:
		id=_pick(key,count)
		if id==&"" and count>1: id=_pick(key,1)
	if id==&"" or not _unused(id): return
	_queue(id,key,0,false)
	focused=true
	due=now+rng.randf_range(.60,.88)

func event(kind:StringName,source:StringName) -> void:
	if not _listening(): return
	match kind:
		&"damage":
			pending=&""
			ask=&""
			runs[&"close"]=0
			if g.arcade.destroyed or g.arcade.shields<=0: return
			if g.elapsed-repair<3.8:
				repair=-INF
				_notice(&"patch",true)
			elif source in [&"racer",&"hauler",&"patrol"]: _notice(&"hit")
		&"scrape":
			if topic in [&"close",&"drift"]: pending=&""
			runs[&"close"]=0
			if source==&"rail": _notice(&"rail",false,int(g.pilot.rail_contact))
			# A clipped hurdle also scrapes the hull. That is a pole, not another ship.
			elif source==&"body" and g.tower.hurdle_at<g.elapsed-.5 and g.tower.live.bump_at!=g.elapsed: _notice(&"rub")
		&"reward":
			match source:
				&"repair": repair=g.elapsed
				&"near",&"shift_near":
					if g.speed>=115.: _notice(&"close",source==&"shift_near")
				&"kill": _action(&"ram",g.pilot.impact_style==&"slam")
		&"pass":
			# Haulers don't change race rank when passed. Their wake is
			# only 97 m long. A clean pass can complete the action itself.
			if source==&"hauler" and absf(g.distance-truck)<32.:
				truck=-INF
				if truck_time>=.58 and g.tower.damage_age>2.:
					truck_pass=g.elapsed
					if ask in [&"riff_tail_a",&"riff_tail_c"]: _notice(&"pass")
					elif pending==&"" and _unused(&"riff_tail_b") and not g.tower.jokes.has(&"tail"):
						_action(&"wake")
		&"bypass":
			if source==&"ramp" and g.tower.damage_age>2.: _action(&"skip")
		&"launch":
			if source==&"hauler": _action(&"jump")
		&"boost_start":
			if source!=&"manual" or g.arcade.flow_left>0.: return
			boost=g.elapsed
			if Audio.radio_key!=&"tunnel_fast": _action(&"boost")

# FLOW can keep a continuous boost mode across fresh manual presses.
# Count taps inside an active burst separately from actual new bursts.
func thrust_pressed() -> void:
	if not _listening() or g.speed<45. or g.arcade.destroyed or g.arcade.immunity>=1.18: return
	g.tower.answers.tap(g)
	var now:float=g.elapsed
	if now-last_tap<.09: return
	if g.arcade.energy<=0. and g.arcade.flow_left<=0.:
		taps=0
		dry_tap()
		return
	taps=taps+1 if now-last_tap<.52 else 1
	last_tap=now
	if ask==&"riff_boost_c" and Audio.radio_key==ask and now<=until:
		# She asked for a tap, even if the previous burst hasn't ended yet.
		_notice(&"boost")
	elif taps%4==0: _action(&"tap")
	if g.arcade.nitro_left>0.: return
	if taps>=4: return
	if g.arcade.flow_left>0. or g.arcade.mode==&"manual":
		boost=now
		_action(&"boost")

# A tap with an empty tank makes no boost event. Count real fresh presses
# here, never the length of the key hold or an automatic acceleration pad.
func dry_tap() -> void:
	if not _listening() or g.speed<45. or g.arcade.energy>0. or g.arcade.flow_left>0.: return
	if g.elapsed-empty_at<.09: return
	empty=empty+1 if g.elapsed-empty_at<1.5 else 1
	empty_at=g.elapsed
	if empty==3:
		empty=0
		_action(&"empty",true)

# Leave room for either the driver's input or Lan's pending reply.
func lift_window() -> bool:
	if not _listening(): return false
	if pending!=&"" and topic==&"lift":
		return Audio.radio_key==previous_call and g.elapsed-queued_at<=g.tower.REACTION_WINDOW
	return ask in HOLD_GAS and waiting_for_driver()

func gas_released() -> void:
	if _listening() and g.throttle: _check_lift(true)

# Consume the first release, even if W is back down before Lan finishes.
func _check_lift(released:=false) -> void:
	if ask not in HOLD_GAS: return
	if Audio.radio_key!=ask or g.elapsed>until or g.braking:
		ask=&""
		return
	if g.throttle and not released: return
	ask=&""
	_queue(&"riff_lift_a",&"lift",0,true)
	# Measure freshness from the end of the sentence for an early release.
	queued_at+=Audio.radio_left
	due=maxf(g.elapsed+.18,queued_at+.10)

func _moves(dt:float) -> void:
	_check_lift()
	var a=g.arcade
	var p=g.pilot
	var now:float=g.elapsed
	if a.energy>0.: empty=0
	if a.energy>=99.99 and g.speed>55. and a.mode!=&"manual" and a.flow_left<=0.:
		full+=dt
		if full>=16. and full-dt<16.: full_due=true
		# A full tank is still visible after a warning. No queued quip
		# survives an actual spend, and there is only one roll per tank.
		if full_due and pending==&"" and now-g.tower.impacts.spoken>=7. and now-last_comment>=9. and Audio.radio_left<=0.:
			full_due=false
			_action(&"full",true)
	else:
		full=0.
		full_due=false
	if g.braking and g.speed>28.:
		brake+=dt
		if brake>=.16 and brake-dt<.16:
			_notice(&"stop")
			if now-boost<.95:
				if topic==&"boost" and not responding: pending=&""
				_action(&"brake",true)
	else: brake=0.
	if p.dash>0. and not dashing:
		var dir:=int(p.side)
		_notice(&"shift",false,dir)
		switches=switches+1 if now-dash_at<2.2 and dir==-dash_side else 0
		# A second dash in the opposite direction changes the subject
		# before the incidental takedown on the first dash goes on air.
		if switches>0 and topic==&"ram" and queued_at>=dash_at: pending=&""
		dash_side=dir
		dash_at=now
		if switches>=2:
			switches=0
			_action(&"dash",true)
	dashing=p.dash>0.
	if p.release==3: _notice(&"drift")
	if g.traffic.drafting and g.speed>60.:
		draft+=dt
		var vehicle=g.traffic.draft_source
		if vehicle and vehicle.kind==&"hauler":
			if truck!=vehicle.anchor:
				truck=vehicle.anchor
				truck_time=0.
			truck_time+=dt
		elif draft>=1.05 and draft-dt<1.05: _notice(&"tail")
	else: draft=0.
	var place:int=g.traffic.rank
	# Opponents often catch up only after the driver has let go of the brake.
	if first>=2. and brake>=.16: yielding_until=now+3.
	if g.throttle and g.speed>90.: yielding_until=-INF
	if place<rank: _notice(&"pass")
	if place==1:
		first+=dt
		if rank>1: _notice(&"lead")
	else:
		if first>=2. and now<=yielding_until and g.tower.damage_age>2.: _action(&"yield",true)
		yielding_until=-INF
		first=0.
	rank=place

func _room(t,id:StringName,live_call:=false) -> bool:
	if g.speed<32. or g.arcade.shields<=0 or g.arcade.destroyed: return false
	if id in HOLD_GAS and not g.throttle: return false
	if t.damage_age<.8 or Audio.menu_left>0.: return false
	if t.choices.pending!=&"" or t.counting or t.parked.stunts.busy(): return false
	if g.elapsed-t.impacts.spoken<7.: return false
	if t.impacts.pending and t.impacts.source!=&"scrape": return false
	if not live_call and not responding and not focused and id!=&"riff_ignore" and silence<4.: return false
	if focused and g.story.link and g.story.chapter==0 and t.supplies.contract and t.supplies.delivery==null and g.distance<3930.: return false
	if not Audio.sounds.has(id): return false
	var duration:float=Audio.sounds[id].get_length()+.8
	if g.story.active and g.night.voice.reserved(g.night,duration): return false
	if g.hud.jump_window()<duration+2.5: return false
	# The opening drop may already be behind us at boost speed. Only use
	# the short encouragement if it actually ends before the fork call.
	if focused and t.chapter==0 and id in HOLD_GAS and g.distance<6730.:
		return t.heard.has(&"radio_01") and not t.heard.has(&"take_start") and g.throttle \
			and g.distance>6100. and g.distance+(duration-.3)*maxf(g.speed,165.)<6730.
	# A contracted drop already has a lane call. Its outcome is due after
	# the last pickup. Do not reserve the whole approach again for the intro.
	if focused and g.story.link and t.supplies.delivery!=null and g.distance<t.supplies.delivery.end():
		if (t.supplies.delivery.end()-g.distance)/maxf(g.speed,80.)+.85<duration-.38: return false
	elif t._approaching_event(duration): return false
	if not g.story.active: return true
	var s:float=g.distance-g.story.offset
	var reach:float=duration*maxf(g.speed,165.)
	if s+reach>g.Book.FINISH-700.: return false
	# Protect the first recording, elevated road, countdown and bluff.
	match t.chapter:
		0:
			if topic==&"lift" and s<6730.:
				# Leave the fork at least the full normal navigation lead.
				return (t.Track.SPLIT-s)/maxf(g.speed,165.)>duration+3.50
			if s<9740.:
				# Keep time for the fork decision and the recording game.
				if not focused or topic not in [&"jump",&"skip"] or t.plan==t.NONE or t.heard.has(&"take_start"): return false
				if s>=t.Track.SPLIT or duration-.38>(t.Track.SPLIT-s)/maxf(g.speed,165.)+1.35: return false
		1:
			if s<3240. or (s<8900. and s+reach>7840.): return false
		2:
			if s<4950. and id!=&"riff_ignore": return false
		3:
			if s<9440.: return false
	# The next optional mission call owns its original window.
	var o=t.outer
	var index:int=o.cursor
	while index<o.cues.size() and o.aside(o.cues[index][1]): index+=1
	if index<o.cues.size():
		var next:Array=o.cues[index]
		if s+reach>=next[0]: return false
		# A narrow lane instruction also needs four seconds of quiet.
		if next.size()>2 and s+reach+4.*maxf(g.speed,165.)>=next[2]: return false
	return true

func step(t,dt:float) -> void:
	if not enabled: return
	rest=maxf(0.,rest-dt)
	if not _listening() or g.speed<1.:
		rank=g.traffic.rank
		first=0.
		yielding_until=-INF
		full_due=false
		brake=0.
		pending=&""
		ask=&""
		silence=0.
		full=0.
		draft=0.
		return
	silence=silence+dt if Audio.radio_left<=0. and t.quiet<=0. else 0.
	_moves(dt)
	if pending==&"": return
	var reactive:=focused or responding or topic==&"ignore"
	# Random observations require an open channel. A direct reply may wait
	# for a short call or replace chatter, but never outlive its action.
	if g.elapsed-queued_at>t.REACTION_WINDOW or (not reactive and (Audio.radio_key!=previous_call or Audio.radio_left>0.)):
		pending=&""
		return
	if responding and Audio.radio_key!=previous_call:
		pending=&""
		return
	if topic==&"pass" and not g.tower.live.passed_tow(g.tower) and g.elapsed-truck_pass>1.:
		pending=&""
		return
	if topic==&"lift":
		if Audio.radio_key!=previous_call or g.braking:
			pending=&""
			return
		if g.elapsed<due or Audio.radio_left>0.: return
		pending=&"riff_lift_b" if g.throttle else &"riff_lift_a"
		if not _unused(pending):
			pending=&"riff_lift_a" if g.throttle else &"riff_lift_b"
			if not _unused(pending):
				pending=&""
				return
	if g.elapsed<due or not _room(t,pending): return
	if (topic==&"full" and full<16.) or (topic==&"tail" and draft==0.) or (topic==&"empty" and g.arcade.energy>0.) \
			or (topic==&"yield" and rank==1) or (topic==&"lead" and rank!=1):
		pending=&""
		return
	# The driver can take the lead during the reaction delay. Keep the
	# empty-tank joke, but never suggest looking for a car that's gone.
	if pending==&"riff_empty_b" and not g.traffic.can_suggest_draft(g.distance,g.speed):
		pending=&"riff_empty_a" if _unused(&"riff_empty_a") else &""
	elif pending in [&"riff_tail_a",&"riff_tail_c",&"riff_tail_d"] and not g.traffic.can_suggest_draft(g.distance,g.speed,true):
		pending=&""
	if pending==&"" or not t._banter(pending,reactive): return
	if topic==&"lift": t.quiet=Audio.radio_left+.10
	if topic in PRAISE: t.jokes[topic]=true
	if topic==&"wake": t.jokes[&"tail"]=true
	last_comment=g.elapsed
	if focused or responding: covered[&"boost" if topic==&"tap" else topic]=true
	g.profile.drive_lines[pending]=true
	g.profile.save()
	if not responding: openings+=1
	rest=rng.randf_range(68.,112.) if responding or rng.randf()<.36 else rng.randf_range(36.,64.)
	ask=pending if pending in HOLD_GAS or not responding or String(pending).ends_with("_c") else &""
	asked_side=side
	until=g.elapsed+Audio.radio_left+(2. if ask in HOLD_GAS else 18.)
	silence=0.
	pending=&""
