extends Node
## Replay driver inputs against regular vehicles, pickups and arcade rules.
## No injected gameplay events, grants of nitro, or forced lines.
var mode:String
@onready var g=get_parent()
@onready var t=g.tower
var route:String
var routes:PackedStringArray=[]
var spoken:Array[StringName]=[]
var previous:Dictionary={}
var actions:Dictionary={}
var failed:=0
var presses:=0
var next:=0.
var begin:=-1.
var limit:=5150.
var action:String
var last_pending:StringName
var last_dash:=false
var position_in_race:=0
var number:=0
var take:=-1
var live:=false
var last_ramp:=-INF
var ramp_during_gold:=false
var reactions:=0
var photo_calls:=0
var last_live:StringName
var observed_rank:=0

func _ready() -> void:
	Audio.cue.connect(_heard)
	g.arcade.event.connect(_action)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--routes="): routes=arg.trim_prefix("--routes=").split(",")
		if arg.begins_with("--take="): take=int(arg.trim_prefix("--take="))
	if not routes.size(): routes=PackedStringArray(["jump","skip","boost"])
	_start()

func _start() -> void:
	route=routes[number]
	number+=1
	previous=g.profile.drive_lines.duplicate()
	spoken.clear()
	reactions=0
	photo_calls=0
	last_ramp=-INF
	ramp_during_gold=false
	actions.clear()
	presses=0
	next=0.
	begin=-1.
	action=route.trim_prefix("open_")
	last_pending=&""
	last_dash=false
	limit=5150.
	var chapter:=1 if route.begins_with("open_") or route in ["jump","skip","change","decline"] else 0
	var city:=route.begins_with("city")
	if city: limit=11600.
	if route.begins_with("open_"): limit=5700.
	if action in ["tail","yield","ram"]: limit=7800.
	if route.begins_with("uv"):
		chapter=2
		city=route=="uvcity"
		limit=g.Book.FINISH-200.+(20000. if city else 0.)
	print("ROUTE ",route)
	g.begin_story(chapter,false,0.,431)
	if not city:
		g.story.enter(chapter,true)
		g.start_run()
	if take>=0: t.banter.rng.seed=take
	if route=="uvphoto":
		var rng:=RandomNumberGenerator.new()
		rng.seed=431
		t.outer._plan(t.outer.PHOTO,rng)
	Input.action_press("gas")
	live=true

func _heard(id:StringName) -> void:
	if not live or not Audio.TOWER.has(id): return
	if route.begins_with("uv"):
		if id in [&"live_flash",&"live_shot",&"live_snap",&"live_miss"] or "miles_photo" in id or "miles_lens" in id or "miles_camera" in id or "miles_ready" in id:
			photo_calls+=1
		elif id.begins_with("live_"):
			reactions+=1
			if id in spoken: fail("repeat "+id)
			if g.elapsed-t.live.observed>1.: fail("late "+id)
			if t.live.expected and t.live.expected!=g.traffic.rank: fail("outdated rank "+id)
			spoken.append(id)
	if String(id).begins_with("riff_"):
		if id in spoken or previous.has(id): fail("played twice "+id)
		if String(id).begins_with("riff_jump") or String(id).begins_with("riff_skip"):
			if g.elapsed-last_ramp>1.: fail("late ramp comment "+id)
		spoken.append(id)
	print("LISTEN ",route," ",id," ",roundi(g.distance)," t=",snappedf(g.elapsed,.01))

func _action(key:StringName,value:StringName,_s:float,_x:float,_v:float) -> void:
	if not live: return
	if route.begins_with("uv") and ((key==&"reward" and value in [&"upper",&"near",&"shift_near"]) or (key==&"boost_start" and value==&"manual")):
		print("MANEUVER ",value," s=",roundi(_s)," t=",snappedf(g.elapsed,.01)," gates=",t.live.gates," radio=",Audio.radio_key," left=",snappedf(Audio.radio_left,.01))
	if key in [&"launch",&"bypass"]:
		last_ramp=g.elapsed
		if Audio.radio_key==&"gold" and Audio.radio_left>1.: ramp_during_gold=true
	if key in [&"launch",&"bypass",&"damage",&"scrape",&"clip",&"boost_start"] or (key==&"reward" and value in [&"near",&"kill",&"shift_near"]):
		_record(String(key)+"/"+String(value))

func _record(key:String) -> void:
	actions[key]=actions.get(key,0)+1
	print("ACTION ",route," ",key," s=",roundi(g.distance)," t=",snappedf(g.elapsed,.01)," nitro=",roundi(g.arcade.energy)," radio=",Audio.radio_key," left=",snappedf(Audio.radio_left,.1)," rest=",roundi(t.banter.rest)," quiet=",snappedf(t.banter.silence,.1))

func _tap(key:Key) -> void:
	_key(key,true)
	_key(key,false)

func _key(key:Key,down:bool) -> void:
	var ev:=InputEventKey.new()
	ev.physical_keycode=key
	ev.pressed=down
	ev.set_meta("replay",true)
	Input.parse_input_event(ev)
	Input.flush_buffered_events()

func _drive() -> void:
	var s:float=g.distance
	var now:float=g.elapsed
	g._story_line()
	var x:float=g.target
	var e=g.traffic.nearest(s)
	var gas:=true
	var brake:=false
	if route.begins_with("uv"):
		if e and e.portal and e.anchor-s<maxf(165.,g.speed*1.25): x=e.x
		if now>32. and now<34. and g.speed>70.: brake=true
		if g.arcade.energy>72. and now>next and now>12. and not brake:
			_tap(KEY_SPACE)
			next=now+6.
	if action=="smash":
		if s<900.: x=-4.2
		if e and e.kind==&"patrol" and e.anchor-s<165.: x=e.x
		if s>700. and s<1450. and now>=next:
			_tap(KEY_SPACE)
			next=now+1.15
	elif route in ["jump","skip","change","decline","cityjump","cityskip"]:
		if e and e.ramp_truck and e.anchor-s<330.:
			var jump:=route.ends_with("jump") or (route=="change" and s>3350.) or (route=="decline" and s<3350.)
			x=e.x if jump else (-4.2 if e.x>=0. else 4.2)
		if route in ["jump","skip","change","decline"]:
			if s>1655. and s<4480. and g.speed>(88. if s<2830. else 119.): gas=false
			if s>1655. and s<1800. and g.speed>91.: brake=true
	elif action in ["boost","tap","brake","empty","dash","cityboost","release","agree","hold","bank","yield","ram","tail","save","ride"]:
		var allowed:bool=(g.arcade.energy>=60. if action!="empty" else g.speed>50.)
		var start:=2450. if route.begins_with("open_") else 1450.
		if route.begins_with("open_"):
			if s<900.: x=-4.2
			if s>=1600. and s<2640.: x=-4.2
			if action=="ram" and e and e.anchor-s<190. and e.kind in [&"patrol",&"hauler"]: x=e.x
			if action=="empty":
				x=6.8 if s<3000. else (-4. if s<3710. else 4.2)
				if s>4780.: x=-4.2
			if action=="dash" and presses==8 and Audio.radio_key==&"riff_dash_c" and Audio.radio_left>.05: next=now+.3
			if action in ["tail","ride","save"]:
				if s>410. and g.speed>101.: gas=false
				if action=="tail" and e and e.kind==&"hauler" and e.anchor-s>75.: x=e.x
		if begin<0. and allowed and (s>start or route=="empty" or route=="cityboost"):
			begin=now
			next=now
		if action=="yield" and t.banter.first>=2.3 and g.speed>60.:
			brake=true
		if action=="yield" and t.banter.first>=2.3 and g.speed<=60. and g.speed>45.: gas=false
		if action=="save" and t.banter.ask!=&"" and String(t.banter.ask).begins_with("riff_full") and Audio.radio_left<=0. and presses==0:
			Input.action_press("gas")
			gas=true
			_tap(KEY_SPACE)
			presses+=1
		if action=="release" and Audio.radio_key==&"riff_boost_c" and Audio.radio_left<.2 and presses==3: brake=true
		if begin>=0. and now>=next and presses<(48 if action=="empty" else 9) and action not in ["ride","yield","tail","save","bank"]:
			if action=="dash":
				var dir:=KEY_D if presses%2==0 else KEY_A
				_tap(dir)
				_tap(dir)
				next=now+.61
			else:
				_record("key")
				if action=="hold":
					_key(KEY_SPACE,true)
				else: _tap(KEY_SPACE)
				next=now+(.22 if action in ["tap","empty"] else 1.32)
			presses+=1
			if action=="hold": next=INF
			if action=="release" and presses==3: next=INF
		if action=="brake" and presses>0 and next-now>.65 and next-now<1.:
			brake=true
	var steer:=clampf((x-g.pilot.lateral)*.48-g.pilot.velocity*.023,-1.,1.)
	Input.action_release("left_bank")
	Input.action_release("right_bank")
	if absf(steer)>.001: Input.action_press("left_bank" if steer<0. else "right_bank",absf(steer))
	if gas: Input.action_press("gas")
	else: Input.action_release("gas")
	if brake: Input.action_press("brake")
	else: Input.action_release("brake")

func _physics_process(_dt:float) -> void:
	if not live: return
	if g.phase==g.Phase.RUNNING:
		var b=t.banter
		if route.begins_with("uv") and (last_live!=t.live.pending or observed_rank!=g.traffic.rank):
			last_live=t.live.pending
			observed_rank=g.traffic.rank
			print("WATCH ",last_live," rank=",observed_rank," s=",roundi(g.distance)," t=",snappedf(g.elapsed,.01)," radio=",Audio.radio_key," left=",snappedf(Audio.radio_left,.01)," next=",t.outer.cursor)
		if b.pending!=last_pending:
			if b.pending!=&"": print("QUEUED ",route," ",b.pending," t=",snappedf(g.elapsed,.01)," at=",roundi(g.distance))
			last_pending=b.pending
		if g.pilot.dash>0. and not last_dash: _record("dash")
		if route=="open_yield" and g.traffic.rank!=position_in_race:
			position_in_race=g.traffic.rank
			print("RANK ",position_in_race," s=",roundi(g.distance)," t=",snappedf(g.elapsed,.1)," brake=",snappedf(b.brake,.1)," speed=",roundi(g.speed))
		last_dash=g.pilot.dash>0.
		if g.pilot.release>0: _record("drift/"+str(g.pilot.release))
		if g.distance<limit and g.elapsed<(250. if route.begins_with("uv") else 80.):
			_drive()
			return
	elif g.phase!=g.Phase.RESULTS: return
	live=false
	if action=="hold": _key(KEY_SPACE,false)
	print("DRIVER ",route," ",roundi(g.distance)," ",actions," observed=",t.banter.runs," heard=",spoken)
	_verify()
	if number<routes.size():
		call_deferred("_start")
		return
	print("ROUTES DONE ",number," failed=",failed)
	set_physics_process(false)
	if Engine.get_write_movie_path().is_empty(): get_tree().quit(int(failed>0))
	else: Audio.finish_capture()

func fail(msg:String) -> void:
	print("FAIL ",route," ",msg)
	failed+=1

func _verify_exchange(question:StringName,answer:StringName,topic:String) -> void:
	var prefix:="riff_"+topic+"_"
	var yes:=StringName(prefix+"yes")
	var no:=StringName(prefix+"no")
	if previous.has(question):
		# Same save, second drive: the challenge is single-use. Require
		# the next observation and reject replies to an unasked question.
		if spoken.has(question) or spoken.has(yes) or spoken.has(no):
			fail("stale exchange "+question)
		for suffix in ["c","d","a","b"]:
			var alt:=StringName(prefix+suffix)
			if not previous.has(alt):
				if not spoken.has(alt): fail("missing fresh observation "+alt)
				break
		return
	if not spoken.has(question) or spoken.find(answer)<=spoken.find(question) or (spoken.has(yes) and spoken.has(no)):
		fail("expected a real question and answer "+answer)

func _verify() -> void:
	if g.distance<limit: fail("did not finish")
	if route.begins_with("uv"):
		print("UV calls=",reactions," photo=",photo_calls," rank=",g.traffic.rank)
		if reactions==0: fail("no live response")
		if route=="uvphoto" and (photo_calls!=0 or not t.outer.settled): fail("photo chatter or missed line")
	if route in ["jump","skip","change","decline"]:
		var jumps:int=actions.get("launch/hauler",0)
		var skipped:int=actions.get("bypass/ramp",0)
		if jumps+skipped!=3: fail("expected three ramp decisions")
		var reply:StringName={"jump":&"riff_jump_yes","skip":&"riff_skip_no","change":&"riff_skip_yes","decline":&"riff_jump_no"}[route]
		var question:=&"riff_jump_a" if route in ["jump","decline"] else &"riff_skip_c"
		if take==431: _verify_exchange(question,reply,"jump" if question==&"riff_jump_a" else "skip")
	if route in ["cityjump","cityskip","cityboost"]:
		var key:=route.trim_prefix("city")
		if route=="cityboost":
			if t.banter.runs.get(&"boost",0)<3: fail("opening boosts")
			if _heard_group(key): fail("boost chatter crowded the delivery or navigation")
		else:
			if actions.get("launch/hauler",0)+actions.get("bypass/ramp",0)!=1 or t.banter.runs.get(StringName(key),0)!=1:
				fail("one optional jump after the fork")
			if ramp_during_gold or _heard_group(key): fail("no ramp or repeated jump comment during navigation")
		if not (t.heard.has(&"gold") or t.heard.has(&"quick_gold")) or t.plan!=-1: fail("missing directions")
	if route=="open_hold" and (t.banter.runs.get(&"boost",0)!=1 or t.banter.runs.has(&"tap")): fail("held key counted twice")
	if route=="open_tap":
		var fresh:=&"riff_boost_c" if previous.has(&"riff_boost_d") else &"riff_boost_d"
		if not spoken.has(fresh) or not t.banter.runs.has(&"tap"): fail("rapid taps "+fresh)
	if route=="open_empty" and not _heard_group("empty"): fail("empty tank")
	if route=="open_brake" and not _heard_group("brake"): fail("boost and brake")
	if route=="open_yield" and (not _heard_group("yield") or not spoken.has(&"riff_lead")): fail("yield and retake")
	if route=="open_save" and (not _heard_group("full") or not spoken.has(&"riff_spend")): fail("save and spend")
	if route=="open_tail" and not _heard_group("tail"): fail("slipstream")
	if route=="open_smash" and not _heard_group("ram"): fail("takedown")
	if route=="open_dash" and not (spoken.has(&"riff_dash_l") or spoken.has(&"riff_dash_r")): fail("answered dash direction")
	if route in ["open_boost","open_release"]:
		var answer:=&"riff_boost_yes" if route=="open_boost" else &"riff_boost_no"
		_verify_exchange(&"riff_boost_c",answer,"boost")
	if t.banter.openings>2: fail("chatter limit")

func _heard_group(key:String) -> bool:
	for id in spoken:
		if String(id).begins_with("riff_"+key+"_"): return true
	return false
