extends Node
## A real story run. Steer toward the actual barrier entities, never inject damage.
var mode:String
@onready var g=get_parent()
@onready var t=g.tower
var walls:=0
var calls:Array[StringName]=[]
var failures:=0
var checks:=0
var last_wall:=-INF

func check(ok:bool,label:String) -> void:
	checks+=1
	if not ok:
		print("FAIL ",label)
		failures+=1

func _ready() -> void:
	Audio.cue.connect(_cue)
	if mode=="impact_radio":
		set_physics_process(false)
		call_deferred("_checks")
		return
	g.arcade.event.connect(_contact)
	# This assertion exercises first-time takes. Reusing the test profile
	# across runs eventually exhausts both pools and tests the fallback.
	g.profile.session_only=true
	g.profile.drive_lines.clear()
	g.begin_story(0,false,0.,431)
	Input.action_press("gas")

func _cue(id:StringName) -> void:
	if not Audio.TOWER.has(id): return
	calls.append(id)
	if mode=="impact_road" and (String(id).begins_with("riff_barrier") or String(id).begins_with("riff_double")):
		print("IMPACT HEARD ",id," dt=",snappedf(g.elapsed-last_wall,.01))
		check(g.elapsed-last_wall>=.42 and g.elapsed-last_wall<=1.,"credible reaction delay")

func _contact(kind:StringName,source:StringName,_s:float,_x:float,_v:float) -> void:
	if kind!=&"damage": return
	print("IMPACT CONTACT ",source," s=",roundi(g.distance)," t=",snappedf(g.elapsed,.01)," shields=",g.arcade.shields," frame=",Engine.get_process_frames())
	if source==&"wall":
		walls+=1
		last_wall=g.elapsed

func _physics_process(_dt:float) -> void:
	if g.phase==g.Phase.RUNNING:
		var steer:float=g._story_line()
		var e=g.traffic.nearest(g.distance)
		if e and e.kind==&"wall" and e.anchor-g.distance<370.:
			steer=clampf((e.x-g.pilot.lateral)*.48-g.pilot.velocity*.023,-1.,1.)
		elif e and e.kind==&"patrol" and e.turn_time>=0.:
			# The first two walls now have a patrol between them. Dodge
			# after it commits so only the two wall contacts are measured.
			var safe:=5. if e.to_x<0. else -5.
			steer=clampf((safe-g.pilot.lateral)*.48-g.pilot.velocity*.023,-1.,1.)
		Input.action_release("left_bank")
		Input.action_release("right_bank")
		if absf(steer)>.001: Input.action_press("left_bank" if steer<0. else "right_bank",absf(steer))
		if g.distance<16300. and (walls<2 or g.elapsed-last_wall<8.5): return
	elif g.phase!=g.Phase.RESULTS: return
	check(walls>=2,"two physical barriers")
	var first:=calls.filter(func(id):return String(id).begins_with("riff_barrier"))
	var second:=calls.filter(func(id):return String(id).begins_with("riff_double"))
	# This seed puts the headset aside over the first wall. It must yield
	# to the impact, unlike the fork directions checked separately below.
	check(first.size()==1 and second.size()==1 and calls.find(first[0])<calls.find(second[0]),"first wall interrupts chatter, second earns the repeat warning")
	check(calls.has(&"drop_l") and calls.count(&"gold")==1,"airdrop and uninterrupted fork directions")
	check(not t.impacts.pending,"no late wall reply")
	print("IMPACT ROAD walls=",walls," calls=",calls," failures=",failures)
	set_physics_process(false)
	if Engine.get_write_movie_path().is_empty(): get_tree().quit(int(failures>0))
	else: Audio.finish_capture()

func _fresh() -> void:
	Audio.silence()
	t.quiet=0.
	t.damage_age=99.
	t.heard.clear()
	t.impacts=t.ImpactRadio.new()
	t.choices.pending=&""
	t.banter.rest=100.
	t.banter.repair=-INF
	t.banter.openings=2
	t.supplies.spare=false
	g.arcade.destroyed=false
	g.arcade.shields=3
	g.arcade.immunity=0.
	g.elapsed=60.
	g.speed=120.
	g.distance=5400.
	calls.clear()

func _advance(dt:float) -> void:
	g.elapsed+=dt
	t.damage_age+=dt
	g.arcade.immunity=maxf(0.,g.arcade.immunity-dt)
	t.quiet=maxf(0.,t.quiet-dt)
	Audio.radio_left=maxf(0.,Audio.radio_left-dt)
	t.impacts.step(t)
	t.banter.step(t,dt)

func _hit(source:=&"wall") -> void:
	g.arcade.damage(source,g.distance,0.,0.)

func _laser(portal:bool,offset:float) -> void:
	var d=g.traffic
	var e=d.Actor.new()
	e.kind=&"laser"
	e.portal=portal
	e.s=g.distance
	e.old_s=e.s
	d.prev_s=e.s-1.
	d.prev_x=offset
	d._resolve(e,e.s+1.,offset,false)
	e.root.free()

func _checks() -> void:
	check(Audio.voice_enabled,"isolated profile has voice")
	g.begin_story(0,false,0.,431)
	g._enter(g.Phase.RUNNING)
	g.profile.drive_lines.clear()
	g.events.schedule.clear()
	_fresh()
	_hit()
	_hit()
	_advance(.48)
	check(calls.is_empty() and g.arcade.shields==2,"one damage per invulnerability, not instant")
	_advance(.22)
	check(calls.size()==1 and String(calls[0]).begins_with("riff_barrier"),"first wall even with no chatter slots")
	var first:StringName=Audio.radio_key
	check(Audio.radio_active() and g.profile.drive_lines.has(first),"only audible lines consumed")
	_advance(.92)
	_hit()
	_advance(.99)
	check(calls.size()==2 and String(calls[1]).begins_with("riff_double"),"fast pair gets different response")
	g.arcade.shields=3
	_hit()
	_advance(4.)
	check(calls.size()==2,"no wall-by-wall commentary")
	_fresh()
	_hit()
	_advance(1.)
	check(calls.size()==1 and first!=calls[0],"another attempt, different words")
	_advance(21.)
	_hit()
	_advance(1.)
	check(calls.size()==2 and String(calls[1]).begins_with("riff_barrier") and calls[1]!=calls[0],"burst ends")
	_fresh()
	t.say(&"gold")
	_hit()
	_advance(1.6)
	_hit()
	_advance(.8)
	check(calls==[&"gold"],"leave directions intact")
	_advance(2.2)
	check(calls==[&"gold"] and not t.impacts.pending,"no stale pair after the warning")
	_fresh()
	_hit()
	_advance(.8)
	_advance(1.6)
	Audio.silence()
	t.say(&"gold",true)
	g.distance=6857.
	var spent:int=g.profile.drive_lines.size()
	_hit()
	_advance(.95)
	check(Audio.radio_key==&"gold" and t.impacts.pending,"brief wait for navigation")
	_advance(.06)
	check(Audio.radio_key==&"gold" and t.impacts.pending,"repeated impact can wait past one second")
	_advance(3.)
	check(not t.impacts.pending and calls.size()==2 and calls.back()==&"gold" and g.profile.drive_lines.size()==spent,"one uninterrupted call and no consumed reply")
	_fresh()
	t.say(&"left_short")
	_hit()
	check(Audio.radio_key==&"left_short" and Audio.radio_active(),"even short steering calls are protected")
	_advance(1.01)
	check(calls==[&"left_short"],"no late reply to a short direction")
	_fresh()
	t.say(&"upper_bet")
	Audio.radio_left=.72
	t.quiet=1.14
	_hit()
	_advance(.7)
	check(calls==[&"upper_bet"] and t.impacts.pending,"wait for the rail instruction")
	_advance(.2)
	check(calls.size()==2 and t.impacts.spoken==g.elapsed,"channel free inside the second")
	_fresh()
	t._banter(&"hush_story")
	_hit(&"racer")
	check(not Audio.radio_active(),"damage stops low priority chatter immediately")
	_advance(.65)
	check(calls.size()==2 and calls[0]==&"hush_story" and calls[1] in t.impacts.VEHICLE and Audio.radio_text==Audio.TOWER[calls[1]],"replace chatter and caption after reaction time")
	_fresh()
	_hit()
	_advance(1.6)
	_hit(&"racer")
	_advance(1.6)
	_hit()
	check(Audio.radio_key==&"last" and not t.impacts.pending,"last shield supersedes pending comment")
	_fresh()
	t.supplies.spare=true
	g.arcade.shields=1
	_hit()
	check(g.arcade.shields==1 and not t.impacts.pending,"reserve shield owns rescue")
	_fresh()
	Audio.voice_enabled=false
	_hit()
	_advance(1.7)
	check(not Audio.radio_active() and calls.is_empty() and not t.impacts.pending,"no speech or captions while muted")
	Audio.voice_enabled=true
	_advance(1.)
	check(calls.is_empty(),"no replay on unmute")
	_fresh()
	t.event(&"reward",&"near")
	t.event(&"scrape",&"rail")
	_advance(1.)
	check(calls.is_empty(),"single glancing touch is optional")
	t.event(&"scrape",&"rail")
	_advance(1.)
	check(calls.size()==1 and String(calls[0]).begins_with("riff_light"),"repeated rail contact")
	_fresh()
	t.event(&"clip",&"hurdle")
	t.event(&"scrape",&"body")
	_advance(1.)
	check(calls.size()==1 and calls[0] in t.impacts.BARS,"hurdle and its rub count once")
	_advance(1.5)
	t.event(&"clip",&"hurdle")
	_advance(1.)
	check(calls.size()==2 and calls[1] in [&"riff_bar_b",&"riff_bar_again_a",&"riff_bar_again_b"],"second hurdle")
	_fresh()
	_laser(false,0.)
	_advance(.8)
	check(calls.size()==1 and calls[0] in t.impacts.SWEEP,"moving laser")
	_advance(3.)
	_hit(&"laser")
	_advance(.8)
	check(calls.size()==2 and String(calls[1]).begins_with("riff_beam_again"),"repeated moving laser")
	_fresh()
	_laser(true,0.)
	_advance(.8)
	check(calls.is_empty() and g.arcade.shields==3,"clean gate crossing")
	_laser(true,5.)
	_advance(.8)
	check(calls.size()==1 and calls[0] in t.impacts.GATE,"laser gate distinct from moving laser")
	_advance(3.)
	_laser(true,5.)
	_advance(.8)
	check(calls.size()==2 and (calls[1]==&"riff_beam_b" or String(calls[1]).begins_with("riff_beam_again")),"second laser gate")
	_fresh()
	_hit(&"hauler")
	_advance(.8)
	check(calls.size()==1 and String(calls[0]).begins_with("riff_hauler_"),"truck hit")
	_fresh()
	t.event(&"scrape",&"body",80.)
	_advance(1.)
	t.event(&"scrape",&"body",80.)
	_advance(1.)
	check(calls.is_empty(),"no rail joke for two vehicle rubs")
	_fresh()
	for seed_value in 100:
		t.impacts.rng.seed=seed_value
		if t.impacts.rng.randf()<=.45:
			t.impacts.rng.seed=seed_value
			break
	t.event(&"scrape",&"rail",85.)
	_advance(.8)
	check(calls.size()==1 and calls[0] in t.impacts.RAIL,"hard rail strike")
	_fresh()
	t.event(&"clip",&"pulse")
	_advance(1.)
	check(calls.size()==1 and calls[0] in t.impacts.PULSE,"pulse slowdown")
	_advance(3.)
	t.event(&"clip",&"pulse")
	_advance(.8)
	check(calls.size()==2 and String(calls[1]).begins_with("riff_pulse_again"),"repeat pulse slowdown")
	_fresh()
	t.event(&"clip",&"pulse")
	t.choices.later(t,&"drain_l",.61,.69)
	g.elapsed+=.65
	t.choices.deliver(t)
	_advance(.1)
	check(calls==[&"drain_l"] and not t.impacts.pending,"one recovery instruction, not two")
	_advance(7.)
	t.event(&"clip",&"pulse")
	_advance(.8)
	check(calls.size()==2 and String(calls[1]).begins_with("riff_pulse"),"old recovery call does not silence the next impact")
	_fresh()
	_hit(&"racer")
	_advance(.8)
	_advance(t.quiet-.8)
	_hit()
	_advance(.99)
	check(calls.size()==2 and String(calls[1]).begins_with("riff_knock"),"mixed vehicle and barrier")
	_fresh()
	t.banter.rng.seed=84
	t.banter.rest=0.
	t.banter.openings=0
	t.banter.silence=10.
	t.event(&"reward",&"repair")
	_hit()
	_advance(.9)
	_advance(3.)
	check(calls.size()==1 and String(calls[0]).begins_with("riff_patch_"),"no competing repair and barrier comments")
	_fresh()
	t.banter.enabled=false
	_hit()
	_advance(1.)
	check(calls.is_empty() and not t.impacts.pending,"no new chatter in demo")
	t.banter.enabled=true
	_fresh()
	_hit()
	_advance(6.)
	check(calls.is_empty() and not t.impacts.pending,"old comments expire")
	_fresh()
	for id in Audio.TOWER:
		if String(id).begins_with("riff_"): g.profile.drive_lines[id]=true
	_hit()
	_advance(1.)
	check(calls==[&"hit"],"guidance after one-shots exhausted")
	_advance(3.)
	_hit()
	_advance(.8)
	check(calls.size()==2 and calls.back() in t.impacts.DOUBLE,"repeat survives exhausted profile")
	_advance(9.)
	g.arcade.shields=3
	_hit()
	_advance(.8)
	check(calls.back()==&"riff_obstacles","sustained wall hits after cooldown")
	_radio_feedback()
	print("IMPACT CHECKS ",checks," failures=",failures)
	get_tree().quit(int(failures>0))

func _radio_feedback() -> void:
	g.begin_story(1,false,0.,431)
	g._enter(g.Phase.RUNNING)
	_fresh()
	g.distance=14880.
	g.events._select(g.distance)
	var e=g.events.active
	t.introduced[e.kind]=true
	var r=t.live
	var car=g.traffic.rivals[0]
	car.active=true
	car.live=true
	car.recovery=0.
	car.finish_time=INF
	g.traffic.rank=2
	t.say(&"lift_l" if e.side<0. else &"lift_r")
	_advance(3.)
	r.step(t,g.distance-2.,.016)
	check(r.bridge_heard and r.bridge==e,"full bridge call heard")
	g.distance=e.start+24.
	g.events.works.picked=0
	car.old_s=g.distance-5.
	car.s=g.distance+8.
	g.traffic.rank=3
	r.step(t,g.distance-2.,.016)
	check(r.pending==&"live_bridge_loss","real crossing on lower road")
	_advance(.62)
	r.step(t,g.distance-2.,.016)
	check(Audio.radio_key==&"live_bridge_loss","pass after heard bridge call")
	var o=t.outer
	for id in [&"ling_miles_box",&"ling_miles_box_v2",&"ling_miles_box_v3"]:
		check(o._exchange(&"ling_miles_box",id)==[&"miles_stake",&"ling_miles_dad"],"bet on "+String(id))
	o.race=1
	o._plan(o.PHOTO,RandomNumberGenerator.new())
	check(o.cursor==o.cues.size(),"photo reserves no airtime")

	for leg in [0,1]:
		g.begin_express(leg,false,0.)
		g._launch()
		_fresh()
		g.throttle=true
		g.events.schedule.clear()
		g.distance=1800.
		g.night.u=g.distance-g.night.origin
		g.night.radio()
		var id:=&"vista_whale" if leg==0 else &"vista_tugs"
		check(Audio.radio_key==id,"visible spectacle "+String(id))
		_advance(5.)
		g.night.radio()
		check(calls.count(id)==1,"one short sighting per race")
