extends RefCounted
## Optional reactions. One candidate, replaced by a more specific observation.
## Mission dialogue, impacts and live position changes always have first refusal.
const PASS := {&"racer":&"racer",&"hauler":&"hauler",&"patrol":&"patrolpass",&"laser":&"dodge",&"wall":&"wall"}
const ALTERNATES := {&"play_over":&"play_flyover",&"play_hull":&"play_under",&"play_armed":&"play_ring",&"play_shieldhit":&"play_hit"}
const HIT := {&"wall":&"wallhit",&"laser":&"laserhit",&"patrol":&"patrol",&"wing":&"wing",&"breach":&"breach",&"eclipse":&"eclipse",&"hurdle":&"clip",&"pulse":&"zap"}
var candidate:StringName
var priority:=0
var at:=-INF
var flags:={}
var blocker
var arc:=-INF
var collected:=0
var tier:=1.
var last_voice:=-INF
var last_common:=-INF
var rode_tide:=false
var rode_pack:=false
var pad_end:=-INF
var rode_pad:=false
var last_chain:=0
var cells_at_miss:=0
var offered_tier:=1.
var observed_wave:=-1
var observed_beat:=-1
var previous_line:StringName

func clear_beat() -> void:
	if observed_beat>=0:
		candidate=&""
		observed_beat=-1

func offer(t,key:StringName,weight:=1) -> void:
	var g=t.g
	if g.demo or (g.elapsed<5. and key!=&"start") or g.elapsed-t.live.last_call<14. or not t.trip.audible(): return
	if weight==1 and g.elapsed-last_common<32.: return
	if candidate!=&"" and g.elapsed-at<1.5 and priority>weight: return
	var id:=StringName("play_"+String(key))
	if t.jokes.has(id): id=ALTERNATES.get(id,id)
	if t.jokes.has(id) or not Audio.sounds.has(id) or candidate==id: return
	candidate=id
	priority=weight
	at=g.elapsed
	previous_line=Audio.radio_key
	observed_wave=g.eclipse.wave
	observed_beat=g.night.mode if String(key).begins_with("win") or String(key).begins_with("lose") or key in [&"badtap",&"late"] else -1

func event(t,kind:StringName,source:StringName,value:float) -> void:
	var g=t.g
	var a=g.arcade
	match kind:
		&"scene": offer(t,source,4 if String(source).begins_with("win") or String(source).begins_with("lose") else 3)
		&"reward":
			match source:
				&"upper":
					# Gates, pulses and hurdles have their own swept contact events.
					if g.pilot.upper: offer(t,&"upper")
				&"air",&"cargo",&"gate",&"cell",&"tide":
					if source==&"gate" and t.chapter==4: offer(t,&"boostgate")
					else: offer(t,source)
				&"near",&"kill",&"slam",&"apex": offer(t,source,2)
				&"shift_near": offer(t,&"lane",2)
				&"armed": offer(t,&"armed",3)
				&"repair": offer(t,&"shield" if a.shields==3 else (&"shieldback" if a.shields==1 else &"repair"),3)
				&"surplus": offer(t,&"surplus" if value>0. else &"full",2)
		&"miss_pickup":
			if source==&"cell": cells_at_miss=a.cells
			offer(t,StringName("miss"+String(source)))
		&"pass":
			if PASS.has(source): offer(t,PASS[source])
		&"launch": offer(t,&"jump",3)
		&"bypass": offer(t,&"skip",2)
		&"damage",&"clip",&"scrape":
			if kind==&"scrape" and source==&"body" and g.elapsed-t.hurdle_at<=.5: return
			candidate=&""
			if kind==&"scrape":
				if source==&"rail": offer(t,&"rail",2)
				elif g.elapsed-t.hurdle_at>.5: offer(t,&"rub",2)
			elif kind==&"damage" and a.shields==0: offer(t,&"shieldout",4)
			elif kind==&"damage" and last_chain>=4: offer(t,&"broken",4)
			else: offer(t,HIT.get(source,&"shieldhit"),4)
		&"crash": candidate=&""
		&"lance": offer(t,&"lance",4)
		&"flow": offer(t,&"flow",3)
		&"depleted": offer(t,&"dry",2)
		&"boost_start":
			if source==&"manual": offer(t,&"boost")
		&"boost_end":
			if source==&"manual": offer(t,&"endboost")
		&"combo":
			if value>tier: offer(t,&"top" if value>=10. else &"combo")
			elif a.chain==0: offer(t,&"endchain")
			elif value<tier: offer(t,&"chainloss")
			elif a.chain==2 and last_chain<2: offer(t,&"firstchain")
			tier=value
			if candidate in [&"play_combo",&"play_chainloss"] and at==g.elapsed: offered_tier=value

func _edge(t,key:StringName,on:bool,off:=&"",weight:=2) -> void:
	if flags.get(key,false)==on: return
	flags[key]=on
	if on: offer(t,key,weight)
	elif off!=&"": offer(t,off,weight)

func _watch(t,old:float) -> void:
	var g=t.g
	var p=g.pilot
	var a=g.arcade
	var r=g.events
	var f=g.flight
	var s:float=g.distance
	last_chain=a.chain
	_edge(t,&"start",g.start_boost>0.,&"",3)
	_edge(t,&"dive",p.dive)
	_edge(t,&"jumpfree",p.air>1. and f.arc<s-155. and not p.supported,&"",1)
	var ground:bool=p.air<=0. and p.rise<=0. and p.deck<=0.
	_edge(t,&"water",ground and r.touches(r.pool_at,p.lateral),&"clearwater")
	_edge(t,&"pad",ground and r.touches(r.pad_at,p.lateral),&"endpad")
	if r.pad_at.w>0.:
		var end_at:float=s+r.pad_at.x+r.pad_at.y
		if absf(end_at-pad_end)>1.:
			pad_end=end_at
			rode_pad=false
		if flags.get(&"pad",false): rode_pad=true
		if old<pad_end and s>=pad_end and not rode_pad: offer(t,&"misspad")
	_edge(t,&"guide",r.following and flags.get(&"pad",false) and absf(g.road.course.curvature(s))>.0001)
	if flags.get(&"steering",false) and not r.following and g.throttle and absf(Input.get_axis("left_bank","right_bank"))>.2: offer(t,&"free")
	flags[&"steering"]=r.following
	_edge(t,&"wake",g.traffic.drafting,&"lostwake",1)
	_edge(t,&"drift",p.bank_level>0,&"breakoff",1)
	_edge(t,&"dash",p.dash>0.,&"",1)
	_edge(t,&"charge",a.energy>=100.,&"",1)
	_edge(t,&"high",p.upper,&"leavehigh")
	_edge(t,&"deck",f.express and s>=f.entry+f.START and s<f.entry+f.EXIT,&"fall",3)
	_edge(t,&"tide",r.active!=null and r.active.kind==r.TIDE and r.matching,&"offtide")
	_edge(t,&"hold",r.active!=null and r.active.kind==r.PACK and r.matching)
	_edge(t,&"grid",r.active!=null and r.active.kind==r.GRID and r.matching)
	if a.flow_left<=0. and flags.get(&"flow",false) and t.damage_age>1.: offer(t,&"endflow")
	flags[&"flow"]=a.flow_left>0.
	if p.touchdown: offer(t,&"landfast" if g.throttle else &"land",2)
	if f.arc!=arc:
		arc=f.arc
		collected=f.collected
	if old<arc+105. and s>=arc+105. and f.collected==collected and f.reached_gem_height: offer(t,&"empty",2)
	if old<f.entry+f.START and s>=f.entry+f.START and not f.express and f.arc==f.entry: offer(t,&"missdeck",2)
	if t.chapter==1:
		if old<g.road.HIGH and s>=g.road.HIGH and not p.upper: offer(t,&"nohigh",2)
		for hole in g.road.GAPS:
			if old<hole+17. and s>=hole+17. and p.air>.08: offer(t,&"gap",3)
	if r.active:
		var e=r.active
		if e.kind==r.RALLY: _edge(t,&"rally",r.matching)
		if e.kind==r.FALL and old<e.start+e.length*.34 and s>=e.start+e.length*.34: offer(t,&"collapse",2)
		if e.kind==r.PACK:
			if old<e.start and s>=e.start: rode_pack=false
			if r.matching: rode_pack=true
			if old<e.end() and s>=e.end() and not rode_pack: offer(t,&"offpack",2)
		if e.kind==r.TIDE:
			if old<e.start and s>=e.start: rode_tide=false
			if r.matching: rode_tide=true
			if old<e.end() and s>=e.end() and not rode_tide: offer(t,&"tideout",2)
		if e.kind==r.DROP and old<e.end() and s>=e.end() and r.carrier.taken==0: offer(t,&"misscargo",2)
		if e.kind==r.TITAN and old<e.start+236. and s>=e.start+236. and r.works.picked==0: offer(t,&"hull",3)
	if t.chapter==0 and old<t.Track.Dusk.BANK and s>=t.Track.Dusk.BANK: offer(t,&"dusk",3)
	if t.chapter==3 and t.chosen in [-1,1]:
		if old<t.Track.Skyway.INVERT and s>=t.Track.Skyway.INVERT: offer(t,&"overhead",3)
		if old<t.Track.Skyway.JOIN and s>=t.Track.Skyway.JOIN: offer(t,&"back",3)
	if t.chapter==3 and old<t.Track.Skyway.FORK and s>=t.Track.Skyway.FORK and t.chosen!=t.NONE:
		offer(t,&"middle" if t.chosen==0 else (&"left" if t.chosen<0 else &"right"),2)
	for rival in g.traffic.rivals:
		if rival.live and rival.active and rival.block_left>0. and rival.s>s+9. and absf(rival.x-p.lateral)<2.2 and absf(rival.block_x-p.lateral)<2.2:
			if rival!=blocker:
				blocker=rival
				offer(t,&"block",4)
			return
	blocker=null

func _valid(t) -> bool:
	var g=t.g
	# An intervening transmission may have given the result or changed the
	# subject. Never finish an old thought over a new call.
	if previous_line!=Audio.radio_key: return false
	if observed_beat>=0:
		if g.night.mode!=observed_beat or g.night.voice.pending!=&"": return false
		if String(candidate).begins_with("play_win")==g.night.missed: return false
		if observed_beat>=8 and g.eclipse.salvage<0.: return false
	match candidate:
		&"play_block": return blocker!=null
		&"play_jump",&"play_over",&"play_flyover": return g.pilot.air>.1
		&"play_armed",&"play_ring":
			var fight=g.eclipse
			return fight.wave==observed_wave and fight.armed and not fight.fired and fight.charge<=0. and g.throttle and fight.period-fight.beat>Audio.call_length(candidate)+.2
		&"play_boostgate": return g.eclipse.streak>0
		&"play_shieldback",&"play_repair": return g.arcade.shields>0
		&"play_flow": return g.arcade.flow_left>Audio.call_length(candidate)
		&"play_boost": return g.arcade.mode==&"manual"
		&"play_upper",&"play_high": return g.pilot.upper
		&"play_leavehigh",&"play_nohigh": return not g.pilot.upper
		&"play_fall",&"play_missdeck": return not g.flight.express
		&"play_dive": return g.pilot.dive
		&"play_land",&"play_landfast": return g.pilot.air<=.1 and g.pilot.rise<=0.
		&"play_free": return not g.events.following
		&"play_hold": return flags.get(&"hold",false)
		&"play_pad": return flags.get(&"pad",false)
		&"play_water": return g.pilot.slide>0.
		&"play_drift": return g.pilot.bank_level>0
		&"play_rally": return g.events.active!=null and g.events.active.kind==g.events.RALLY and g.events.matching
		&"play_wake": return g.traffic.drafting
		&"play_lostwake": return not g.traffic.drafting
		&"play_charge": return g.arcade.energy>=100.
		&"play_dry": return g.arcade.energy<=0.
		&"play_endboost": return g.arcade.mode!=&"manual"
		&"play_shield": return g.arcade.shields==3
		&"play_combo": return tier>=offered_tier and tier>1.
		&"play_chainloss": return tier<=offered_tier and g.arcade.chain>0
		&"play_firstchain": return g.arcade.chain>=2
		&"play_top": return tier>=10.
		&"play_tide": return flags.get(&"tide",false)
		&"play_deck": return flags.get(&"deck",false)
		&"play_endflow": return g.arcade.flow_left<=0.
		&"play_endchain",&"play_broken": return g.arcade.chain==0
		&"play_full": return g.arcade.energy>=100. and g.arcade.shields==3
		&"play_guide": return g.events.following
		&"play_missring",&"play_miss": return not g.eclipse.armed and not g.eclipse.fired and observed_wave<=g.eclipse.wave and g.eclipse.wave<=observed_wave+1
		&"play_misscell": return g.arcade.cells==cells_at_miss
		&"play_offtide": return not flags.get(&"tide",false)
		&"play_endpad": return not flags.get(&"pad",false)
		&"play_clearwater": return not flags.get(&"water",false)
		&"play_breakoff": return g.pilot.bank_level==0
		&"play_jumpfree": return g.pilot.air>.1
		&"play_start": return g.start_boost>0.
		&"play_shieldout": return g.arcade.shields==0
	return true

func step(t,old:float) -> void:
	var g=t.g
	var b=t.banter
	var now:float=g.elapsed
	if g.demo or g.story.preview>0. or not t.trip.audible() or g.arcade.destroyed:
		candidate=&""
		return
	if t.chapter!=4: _watch(t,old)
	if Audio.radio_left>0. or Audio.menu_left>0.: last_voice=now
	if candidate==&"": return
	var age:=now-at
	if age>1.65 or t.live.pending!=&"" or now-t.live.last_call<14. or t.impacts.pending or now-last_voice<2.2:
		candidate=&""
		return
	var urgent:=candidate in [&"play_block",&"play_armed",&"play_ring",&"play_sweep",&"play_turn",&"play_dive",&"play_water",&"play_pad"]
	if urgent and age>.55:
		candidate=&""
		return
	if age<(.12 if urgent else .38): return
	if not _valid(t):
		candidate=&""
		return
	if t.quiet>0. or b.pending!=&"" or b.waiting_for_driver() or t.answers.reply!=&"" or t.choices.pending!=&"" or t.counting or g.night.voice.pending!=&"": return
	if now-b.last_comment<5. or now-t.impacts.spoken<7. or g.speed<32.: return
	if candidate==&"play_start" and (not g.throttle or t.chapter==0 or t.chapter==4 or t._approaching_event(3.)): return
	if t.chapter==4:
		if g.eclipse.finish or g.eclipse.change>0. or t.ring_reply!=&"" or t.shot_prompt!=&"" or g.arcade.shields<=0: return
		if g.eclipse.salvage>=0.:
			var night=g.night
			if night.cursor<night.BEATS[night.mode].size() and night.BEATS[night.mode][night.cursor].x-night.u<Audio.call_length(candidate)+1.4: return
	elif candidate!=&"play_start" and not b._room(t,candidate,true): return
	if t._banter(candidate):
		t.live.last_call=now
		if priority==1: last_common=now
		b.rest=maxf(b.rest,9.)
		b.silence=0.
		candidate=&""

