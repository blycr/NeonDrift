extends Node
## The movie uses ordinary steering on the second express leg. Only Lan's
## private random seed is fixed so both responses to the dare are repeatable.
var mode:String
@onready var g=get_parent()
@onready var t=g.tower
var b
var errors:=0
var total:=0
var lines:Array[StringName]=[]
var other:=false

func check(ok:bool,msg:String) -> void:
	total+=1
	if ok: return
	print("FAIL ",msg)
	errors+=1

func _ready() -> void:
	Audio.cue.connect(_heard)
	if mode=="drive_demo":
		other=OS.get_cmdline_user_args().has("--stay-low")
		g.begin_story(1,false,0.,431)
		g.story.enter(1,true)
		g.start_run()
		b=t.banter
		b.rng.seed=4
		Input.action_press("gas")
		return
	set_physics_process(false)
	call_deferred("_checks")

func _heard(id:StringName) -> void:
	if not String(id).begins_with("riff_"): return
	check(id not in lines,"already heard "+String(id))
	lines.append(id)
	print("DRIVE CALL ",id," at ",roundi(g.distance)," frame=",Engine.get_process_frames())

func _physics_process(_dt:float) -> void:
	if g.phase==g.Phase.RESULTS:
		print("FAIL drive crashed ",g.distance)
		get_tree().quit(1)
	if g.phase!=g.Phase.RUNNING: return
	var s:float=g.distance
	var steer:float=g._story_line()
	var x:float=g.target
	if s<800.: x=-4.2
	if s>2250. and s<2700.: x=4.2
	if s>2850. and s<3820.: x=-.2
	if s>=3820. and s<4140.: x=4.2 if other else -4.2
	if s>=4140. and s<4570.: x=3.8
	# Ease off for the second truck. The third is also a fast-lane
	# entrance, take it below express speed to stay on the ordinary arc.
	if s>1655. and s<4480. and g.speed>(88. if s<2830. else 119.): Input.action_release("gas")
	else: Input.action_press("gas")
	if s>1655. and s<1800. and g.speed>91.: Input.action_press("brake")
	else: Input.action_release("brake")
	steer=clampf((x-g.pilot.lateral)*.48-g.pilot.velocity*.023,-1.,1.)
	Input.action_release("left_bank")
	Input.action_release("right_bank")
	if absf(steer)>.001: Input.action_press("left_bank" if steer<0. else "right_bank",absf(steer))
	if s<4830.: return
	check(lines.has(&"riff_skip_c") and lines.has(&"riff_skip_no" if other else &"riff_skip_yes"),"real ramp answer")
	print("DRIVE DEMO ",lines," failures=",errors)
	set_physics_process(false)
	if Engine.get_write_movie_path().is_empty(): get_tree().quit(int(errors>0))
	else: Audio.finish_capture()

func _fresh() -> void:
	Audio.silence()
	t.quiet=0.
	t.damage_age=99.
	t.impacts=t.ImpactRadio.new()
	t.choices.pending=&""
	g.elapsed=60.
	g.speed=118.
	g.distance=12000.
	g.arcade.shields=3
	g.arcade.energy=0.
	g.arcade.mode=&""
	g.arcade.flow_left=0.
	g.arcade.destroyed=false
	g.pilot.dash=0.
	g.pilot.release=0
	g.traffic.drafting=false
	g.braking=false
	b=t.DriveBanter.new()
	t.banter=b
	b.begin(g)
	b.silence=8.
	b.rng.seed=431

func _advance(dt:float) -> void:
	g.elapsed+=dt
	t.damage_age+=dt
	t.quiet=maxf(0.,t.quiet-dt)
	Audio.radio_left=maxf(0.,Audio.radio_left-dt)
	b.step(t,dt)

func _rates() -> void:
	_fresh()
	var counts:=[0,0,0,0]
	for i in 4000:
		for n in 4:
			b.pending=&""
			b.recent[&"skip"]=g.elapsed-2.
			b.runs[&"skip"]=n if n<3 else 0
			b._notice(&"skip",n==3)
			if b.pending!=&"": counts[n]+=1
	for n in 4:
		check(absf(counts[n]/4000.-[.10,.46,.70,.55][n])<.03,"rate "+str(n))
	print("DRIVE RATES per 4000 ",counts)

func _delivery() -> void:
	_fresh()
	for i in 12:
		g.elapsed+=1.
		g.pilot.rail_contact=-1.
		t.event(&"scrape",&"rail")
		if b.pending!=&"": break
	check(b.pending==&"riff_rail_c","only repeated contact earns the dare")
	_advance(.6)
	check(not Audio.radio_active(),"no instant reply")
	_advance(.35)
	check(Audio.radio_key==&"riff_rail_c" and b.rest>=36.,"confirmed speech, then cooldown")
	_advance(2.2)
	g.pilot.rail_contact=1.
	t.event(&"scrape",&"rail")
	_advance(.95)
	check(Audio.radio_key==&"riff_rail_other" and b.rest>=68.,"opposite side is a real answer")
	_advance(5.)
	for i in 25:
		g.elapsed+=1.
		t.event(&"scrape",&"rail")
	check(b.pending==&"" and lines.size()==2,"exchange ends, no loop")
	var saved=g.Profile.new()
	saved.path=g.profile.path
	saved.load_data()
	check(saved.drive_lines.size()==2 and saved.drive_lines.has(&"riff_rail_other"),"one-shot lines persist even before a first clear")
	check(b._pick(&"rail",4)==&"riff_rail_d","next stage on another attempt")
	_fresh()
	b._queue(&"riff_close_b",&"close",0,false)
	t.say(&"last",true)
	_advance(3.)
	check(b.pending==&"" and b._unused(&"riff_close_b"),"higher priority radio cancels without consuming")
	_fresh()
	b._queue(&"riff_close_a",&"close",0,false)
	Audio.voice_enabled=false
	_advance(.95)
	check(not Audio.radio_active() and b.pending==&"" and b._unused(&"riff_close_a"),"mute cancels voice, captions, receipt")
	Audio.voice_enabled=true
	_fresh()
	b._queue(&"riff_jump_a",&"jump",0,false)
	t.event(&"damage",&"wall")
	check(b.pending==&"","impacts invalidate flight praise")

func _escalation() -> void:
	_fresh()
	b.runs[&"dash"]=1
	b.recent[&"dash"]=g.elapsed
	b._queue(&"riff_dash_b",&"dash",0,false)
	_advance(.95)
	_advance(3.)
	b._notice(&"dash",true)
	check(b.pending==&"","no reflex replay on the second stunt")
	_advance(1.6)
	b.rng.seed=7
	b._notice(&"dash",true)
	_advance(.95)
	check(Audio.radio_key==&"riff_dash_c","third stunt turns an aside into a dare")
	_advance(2.6)
	b._notice(&"shift",false,1)
	_advance(.95)
	check(Audio.radio_key==&"riff_dash_r" and b.ask==&"" and b.rest>=68.,"call her bluff, then back to music")
	check(b.openings==1,"one exchange, no automatic chain")

func _observations() -> void:
	_fresh()
	b.rest=200.
	t.event(&"boost_start",&"gate")
	check(not b.runs.has(&"boost"),"pads aren't manual presses")
	t.event(&"boost_start",&"manual")
	g.braking=true
	_advance(.21)
	check(b.runs.get(&"brake")==1,"tap then brake")
	g.braking=false
	t.event(&"reward",&"repair")
	_advance(.9)
	t.event(&"damage",&"racer")
	check(b.runs.get(&"patch")==1 and not b.runs.has(&"hit"),"fresh repair distinguished from ordinary damage")
	_advance(2.1)
	t.event(&"damage",&"racer")
	check(b.runs.get(&"hit")==1,"vehicle damage")
	t.event(&"scrape",&"body")
	t.event(&"launch",&"hauler")
	_advance(3.)
	t.event(&"bypass",&"ramp")
	check(b.runs.get(&"skip")==1 and b.runs.jump==0 and b.runs.rub==1,"opposite ramp actions reset the streak")
	t.event(&"reward",&"near")
	t.event(&"reward",&"kill")
	g.pilot.release=3
	_advance(.016)
	g.pilot.release=0
	check(b.runs.close==1 and b.runs.ram==1 and b.runs.drift==1,"near miss, takedown, full drift separate")
	g.arcade.energy=100.
	g.traffic.drafting=true
	g.traffic.rank=1
	for i in 170: _advance(.1)
	check(b.runs.full==1 and b.runs.tail==1,"one event per sustained action")
	g.braking=true
	_advance(.4)
	g.traffic.rank=2
	_advance(.1)
	check(b.runs.get(&"yield")==1,"braked out of first")
	g.braking=false
	g.arcade.energy=0.
	for i in 3:
		b.dry_tap()
		_advance(.28)
	check(b.runs.get(&"empty")==1,"empty button taps counted once")
	for dir in [1,-1,1]:
		g.pilot.side=dir
		g.pilot.dash=.2
		_advance(.1)
		g.pilot.dash=0.
		_advance(.6)
	check(b.runs.get(&"dash")==1,"two actual changes of direction")
	_fresh()
	g.story.active=true
	t.chapter=0
	g.distance=7820.
	check(not b._room(t,&"riff_full_a"),"protect first split")
	t.chapter=1
	g.story.enter(1)
	g.distance=13900.
	check(not b._room(t,&"riff_jump_b"),"protect gap approach")
	g.story.active=false
	t.chapter=-1
	_fresh()
	check(b._room(t,&"riff_jump_b"),"clear road")
	b.enabled=false
	t.event(&"scrape",&"rail")
	check(b.runs.is_empty(),"no observations in demo")

func _priority() -> void:
	_fresh()
	t.say(&"gold")
	b._action(&"jump")
	g.elapsed+=.6
	b._action(&"jump")
	var held:StringName=b.pending
	_advance(.91)
	check(held!=&"" and b.pending==held and Audio.radio_key==&"gold","ramp waits for directions")
	_advance(.10)
	check(b.pending==&"" and b._unused(held) and Audio.radio_key==&"gold","late response discarded without using the line")
	_fresh()
	t._banter(&"hush_story")
	b._action(&"jump")
	g.elapsed+=.6
	b._action(&"jump")
	_advance(.91)
	check(Audio.radio_key==held and not b._unused(held),"real repeat cuts chatter and earns the unused line")
	_fresh()
	t.say(&"upper_bet")
	t.choices.react(t,&"ramp_dodge")
	g.elapsed+=1.01
	t.choices.deliver(t)
	check(t.choices.pending==&"" and not t.jokes.has(&"ramp_dodge"),"no delayed scripted ramp quip")
	_fresh()
	t._banter(&"hush_story")
	t.choices.react(t,&"ramp_dodge")
	g.elapsed+=.9
	t.choices.deliver(t)
	check(Audio.radio_key==&"ramp_dodge" and t.choices.pending==&"","scripted driving quip can interrupt a joke")

func _branches() -> void:
	_fresh()
	for row in [
		[&"riff_rail_c",&"rail",-1,&"riff_rail_same"],[&"riff_rail_c",&"rail",1,&"riff_rail_other"],
		[&"riff_jump_a",&"jump",0,&"riff_jump_yes"],[&"riff_jump_a",&"skip",0,&"riff_jump_no"],
		[&"riff_skip_c",&"jump",0,&"riff_skip_yes"],[&"riff_skip_c",&"skip",0,&"riff_skip_no"],
		[&"riff_dash_c",&"shift",1,&"riff_dash_r"],[&"riff_dash_c",&"shift",-1,&"riff_dash_l"],
		[&"riff_boost_c",&"boost",0,&"riff_boost_yes"],[&"riff_boost_c",&"stop",0,&"riff_boost_no"],
		[&"riff_full_a",&"boost",0,&"riff_spend"],[&"riff_tail_c",&"pass",0,&"riff_pass"],
		[&"riff_yield_c",&"lead",0,&"riff_lead"]]:
		b.ask=row[0]
		b.asked_side=-1
		b.until=g.elapsed+5.
		Audio.radio_key=b.ask
		check(b._answer(row[1],row[2])==row[3] and Audio.sounds.has(row[3]),"answer "+String(row[3]))
		g.elapsed+=6.
		check(b._answer(row[1],row[2])==&"","no stale reply")
	Audio.silence()

func _gas_key(down:bool) -> void:
	var event:=InputEventKey.new()
	event.physical_keycode=KEY_W
	event.pressed=down
	event.set_meta("replay",true)
	Input.parse_input_event(event)
	Input.flush_buffered_events()

# Press and release the actual mapped actions. Brake temporarily wins
# over W in _pedals(), but it must not count as letting go of W.
func _lift_checks() -> void:
	g.story.enter(0)
	var saved:Dictionary=g.profile.drive_lines.duplicate()
	var calls:Dictionary=t.jokes.duplicate()
	var heard:Dictionary=t.heard.duplicate()
	for mode in ["early","brief","tap","after","hold","late","brake","cut","mute","damage","before","other","fork","route","offer"]:
		_fresh()
		g.profile.drive_lines=saved.duplicate()
		t.jokes=calls.duplicate()
		t.heard=heard.duplicate()
		lines.clear()
		g.story.active=mode in ["fork","route"]
		t.chapter=0 if g.story.active else -1
		if g.story.active:
			g.distance=6140.
			t.heard[&"radio_01"]=true
		if mode=="offer":
			g.story.active=true
			g.story.enter(2,true)
			g.distance=1346.
			t.heard[&"link_uv"]=true
		if mode=="tap": _gas_key(true)
		else: Input.action_press("gas")
		g._pedals()
		if mode=="brief":
			g.profile.drive_lines[&"riff_boost_a"]=true
			check(b._gas_prompt()==&"riff_boost_again","old save gets another prompt")
		var id:StringName=&"riff_boost_b" if mode=="other" else b._gas_prompt()
		b._queue(id,&"boost",0,false)
		b.focused=g.story.active
		if mode=="before":
			Input.action_release("gas")
			g._pedals()
		_advance(.92)
		if mode=="before":
			check(not Audio.radio_active(),"no request to hold an idle pedal")
			continue
		check(Audio.radio_key==id and Audio.radio_active(),"heard encouragement "+mode)
		var duration:float=Audio.radio_left
		_advance(duration+(2.2 if mode=="late" else .26) if mode in ["after","late"] else .24)
		if mode=="offer":
			_advance(duration+.36)
			g.distance=1850.
			t.supplies._contracts(t,1848.,.016)
			check(not t.supplies.offer and Audio.radio_key==id,"optional gate offer waits for driver")
		if mode=="brake": Input.action_press("brake")
		elif mode=="tap":
			_gas_key(false)
			_gas_key(true)
			check(b.lift_window() and b.topic==&"lift","caught release before next physics tick")
		elif mode!="hold": Input.action_release("gas")
		g._pedals()
		_advance(.016)
		if mode=="offer":
			t.supplies._contracts(t,1850.,.016)
			check(not t.supplies.offer,"gate offer waits for queued reply")
		if mode=="brief": Input.action_press("gas")
		if mode=="damage": b.event(&"damage",&"wall")
		if mode=="cut": t.say(&"gold",true)
		if mode=="mute": Audio.voice_enabled=false
		if mode=="route": g.distance=6740.
		if mode=="fork": g.distance=6500.
		g._pedals()
		for i in 180:
			_advance(1./60.)
			if lines.size()>1: break
		var expected:bool=mode in ["early","brief","tap","after","fork","offer"]
		var answer:=&"riff_lift_b" if mode in ["brief","tap"] else &"riff_lift_a"
		check(lines.size()==(2 if expected else 1) and (not expected or lines.back()==answer),"release response "+mode)
		if expected:
			var earliest:float=60.92+duration+(.60 if mode=="offer" else 0.)
			check(g.elapsed>=earliest and g.elapsed<earliest+.7,"after the last word, no dead air "+mode)
			check(g.ui.radio_driver()==-1 and Audio.radio_text==Audio.TOWER[answer],"Lan speaks the matching line "+mode)
		for i in 150: _advance(1./60.)
		check(lines.size()==(2 if expected else 1),"no late or repeated lift "+mode)
		if mode=="offer":
			g.distance=2200.
			t.supplies._contracts(t,2198.,.016)
			check(t.supplies.offer and Audio.radio_key==&"spare_gate","gate offer still plays after reply")
			g.story.enter(0)
		Audio.voice_enabled=true
		if mode=="tap": _gas_key(false)
		Input.action_release("brake")
		Input.action_release("gas")
		g._pedals()
	g.story.active=false
	t.chapter=-1
	t.jokes=calls
	t.heard=heard
	g.profile.drive_lines=saved
	g.profile.save()

func _checks() -> void:
	g.profile.drive_lines.clear()
	g.begin_story(0,false,0.,431)
	g._enter(g.Phase.RUNNING)
	check(t.banter.enabled,"story enabled")
	g.story.active=false
	t.chapter=-1
	t.free_idle=100.
	t.outer=t.OuterRadio.new()
	g.events.schedule.clear()
	_rates()
	_delivery()
	_escalation()
	_observations()
	_branches()
	_priority()
	_lift_checks()
	print("DRIVE CHECKS ",total," failures=",errors)
	get_tree().quit(int(errors>0))
