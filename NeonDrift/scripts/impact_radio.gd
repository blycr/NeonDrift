extends RefCounted
## Short reactions to confirmed contacts. A burst owns one pending reply, not
## a backlog. Navigation, lethal hits and the reserve shield get first refusal.
const BURST:=20.
const WALL:=[&"riff_barrier_a",&"riff_barrier_b",&"riff_barrier_c",&"riff_barrier_d",&"riff_barrier_e",
	&"riff_barrier_f",&"riff_barrier_g",&"riff_barrier_h",&"riff_barrier_i",&"riff_barrier_j"]
const DOUBLE:=[&"riff_double_a",&"riff_double_b",&"riff_double_c",&"riff_double_d",&"riff_double_e",&"riff_double_f",
	&"riff_double_g",&"riff_double_h",&"riff_double_i",&"riff_double_j",&"riff_double_k"]
const MIXED:=[&"riff_knock_a",&"riff_knock_b",&"riff_knock_c",&"riff_knock_d",&"riff_knock_e",&"riff_knock_f",&"riff_knock_g"]
const LIGHT:=[&"riff_light_a",&"riff_light_b",&"riff_light_c",&"riff_light_d",&"riff_light_e",&"riff_light_f",&"riff_light_g"]
const RAIL:=[&"riff_rail_tap_a",&"riff_rail_tap_b",&"riff_rail_tap_c",&"riff_rail_tap_d"]
const BEAM:=[&"riff_beam_a",&"riff_beam_c",&"riff_beam_d",&"riff_beam_e",&"riff_beam_f"]
const GATE:=[&"riff_gate_zap_a",&"riff_gate_zap_b",&"riff_gate_zap_c"]
const SWEEP:=[&"riff_sweep_zap_a",&"riff_sweep_zap_b"]
const VEHICLE:=[&"riff_hit_a",&"riff_hit_b",&"riff_hit_e",&"riff_hit_f"]
const BARS:=[&"riff_bar_a",&"riff_bar_c",&"riff_bar_d"]
const PULSE:=[&"riff_pulse_a",&"riff_pulse_b",&"riff_pulse_c"]
var rng:=RandomNumberGenerator.new()
var repeated_rail:=false
var portal:=false
var last:=-INF
var last_soft:=-INF
var source:StringName
var repeat_hit:=false
var same:=false
var due:=-INF
var spoken:=-INF
var replies:=0
var walls:=0
var pending:=false
var contextual:StringName

func contact(t,kind:StringName,what:StringName,loss:=0.,repaired:=false) -> void:
	var b=t.banter
	if not b._listening(): return
	var now:float=t.g.elapsed
	if kind==&"scrape":
		if what!=&"rail" or pending or now-last<.45 or now-last_soft<.55: return
		repeated_rail=now-last_soft<=9.
		last_soft=now
		# A hard rail strike costs real speed (km/h). Let small brushes go.
		if not repeated_rail and (loss<40. or rng.randf()>.45): return
		what=&"scrape"
	else:
		if now-last<.45 and kind!=&"damage": return
		last_soft=-INF
	# Preserve a rolled repair/vehicle take, but never leave two queues
	# competing to answer the same impact.
	contextual=&""
	portal=what==&"laser" and t.g.arcade.damage_portal
	if kind!=&"scrape":
		if kind==&"damage" and b.topic in [&"patch",&"hit"]: contextual=b.pending
		if repaired and contextual==&"":
			contextual=_pick(t,[&"riff_patch_fast_a",&"riff_patch_fast_b",&"riff_patch_a",&"riff_patch_b"])
		b.pending=&""
	repeat_hit=now-last<=BURST and source!=&"scrape"
	same=repeat_hit and source==what
	if now-last>BURST or now-spoken>32.: replies=0
	last=now
	source=what
	walls=walls+1 if same and what==&"wall" else (1 if what==&"wall" else 0)
	if replies>=2 and now-spoken<8.: return
	pending=true
	due=maxf(now+.62,spoken+1.85)

func _pick(t,pool:Array,shortest:=false) -> StringName:
	var b=t.banter
	var available:Array[StringName]=[]
	var brief:Array[StringName]=[]
	var reuse:Array[StringName]=[]
	for line in pool:
		if t.jokes.has(line) or not Audio.sounds.has(line): continue
		if not b._unused(line):
			if repeat_hit: reuse.append(line)
			continue
		available.append(line)
		if Audio.call_length(line)<=1.85: brief.append(line)
	if available.is_empty(): available=reuse
	if available.is_empty(): return &""
	if shortest:
		var shortest_id:=available[0]
		for line in available:
			if Audio.call_length(line)<Audio.call_length(shortest_id): shortest_id=line
		return shortest_id
	var choices:=brief if not repeat_hit and not brief.is_empty() else available
	return choices[rng.randi_range(0,choices.size()-1)]

func _line(t) -> StringName:
	if walls>=3 and not t.jokes.has(&"riff_obstacles"): return &"riff_obstacles"
	if contextual!=&"" and t.banter._unused(contextual): return contextual
	var pool:Array
	match source:
		&"wall": pool=DOUBLE if same else WALL
		&"laser":
			if same:
				pool=[&"riff_beam_again_a",&"riff_beam_again_b",&"riff_beam_again_c"]
				if portal: pool.append(&"riff_beam_b")
			else: pool=GATE if portal else SWEEP
		&"pulse": pool=[&"riff_pulse_again_a",&"riff_pulse_again_b"] if same else PULSE
		&"hurdle": pool=[&"riff_bar_b",&"riff_bar_again_a",&"riff_bar_again_b"] if same else BARS
		&"scrape": return _pick(t,LIGHT if repeated_rail else RAIL)
		_:
			if same: pool=[&"riff_hit_c",&"riff_hit_d",&"riff_hit_again_a",&"riff_hit_again_b"]
			elif source==&"hauler": pool=[&"riff_hauler_a",&"riff_hauler_b"]
			elif source==&"patrol" and not t.jokes.has(&"play_patrol"): return &"play_patrol"
			else: pool=VEHICLE
	if repeat_hit and not same and source in [&"wall",&"racer",&"hauler",&"patrol"]:
		var mixed:=_pick(t,MIXED)
		if mixed!=&"": return mixed
	var id:=_pick(t,pool,t._approaching_event(4.5))
	if id!=&"": return id
	match source:
		&"laser": id=_pick(t,BEAM)
		&"hurdle": id=_pick(t,BARS)
		&"pulse": id=_pick(t,PULSE)
		&"hauler",&"racer",&"patrol": id=_pick(t,VEHICLE)
	if id!=&"": return id
	if source==&"laser" and not t.heard.has(&"laser_help"): return &"laser_help"
	if repeat_hit:
		id=_pick(t,MIXED)
		if id!=&"": return id
	if source==&"wall" and same: return _pick(t,WALL)
	return &""

func step(t) -> void:
	if not pending: return
	var g=t.g
	var b=t.banter
	var now:float=g.elapsed
	if not b._listening() or g.arcade.destroyed or g.arcade.shields==0 or now-last>(2.4 if repeat_hit else t.REACTION_WINDOW):
		pending=false
		return
	# Some contacts already have a dedicated recovery instruction or a bet.
	if (Audio.radio_left>0. or t.quiet>0.) and ((source==&"pulse" and Audio.radio_key in [&"drain_l",&"drain_r"]) \
			or (source==&"laser" and Audio.radio_key==&"gate_follow") \
			or (source==&"hurdle" and Audio.radio_key in [&"upper_lose",&"bars_all",&"bars_mirror",&"bars_bail"])):
		pending=false
		return
	if now<due or Audio.menu_left>0. or t.counting or t.choices.pending!=&"" or t.parked.stunts.busy(): return
	if not t.can_react(): return
	# Do not fill the deliberate pause before "take one" or its retake.
	if t.chapter==0 and g.distance<t.Track.SPLIT:
		if t.plan==t.NONE and g.distance>6300.: return
		if t.plan==-1 and t.heard.has(&"take_start") and t.recorded==&"": return
	if t.chapter==1:
		if t.heard.has(&"retake") and g.distance<g.road.HIGH and (g.road.HIGH-g.distance)<maxf(g.speed,100.)*5.: return
		if not g.pilot.upper and g.hud.jump_window()<5.: return
	if source==&"scrape":
		# Don't displace the fork directions and the driver's recording window.
		if t.chapter==0 and t.heard.has(&"take_start") and t.chosen==t.NONE:
			pending=false
			return
		if now-spoken<8. or (b.silence<1. and b.topic in [&"rail",&"rub"] and b.ask==Audio.radio_key and b.ask!=&""):
			pending=false
			return
		if b.pending!=&"": return
	var id:=_line(t)
	if id==&"":
		# A functional instruction remains available after the one-shot takes.
		if source in [&"scrape",&"hurdle",&"pulse"] or t.heard.has(&"hit"):
			pending=false
			return
		id=&"hit"
	if t.say(id,false,false,true): _claim(t,id)

func _claim(t,id:StringName) -> void:
	var g=t.g
	var b=t.banter
	pending=false
	spoken=g.elapsed
	replies+=1
	b.pending=&""
	b.silence=0.
	b.rest=maxf(b.rest,12.)
	if id==&"play_patrol": t.jokes[id]=true
	if String(id).begins_with("riff_"):
		t.quiet=Audio.radio_left+.1
		t.jokes[id]=true
		g.profile.drive_lines[id]=true
		g.profile.save()
