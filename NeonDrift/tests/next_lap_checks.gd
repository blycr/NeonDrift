extends Node
## lap_clear and lap_demo run in different processes with one isolated
## profile. Steer, hold gas and press boost through normal player controls.
var mode:String
@onready var g=get_parent()
@onready var t=g.tower
var failures:=0
var calls:Array[StringName]=[]
var age:=-1.
var pressed:=false

func check(ok:bool,what:String) -> void:
	if ok: return
	failures+=1
	print("FAIL ",what)

func _ready() -> void:
	Audio.cue.connect(_cue)
	if mode=="lap_checks":
		set_physics_process(false)
		call_deferred("_checks")
		return
	g.begin_story(0,false,0.,431)
	if mode=="lap_demo":
		check(g.profile.cleared and t.trip.last.get("fork")==-1 and t.trip.last.get("order")==-1,"loaded previous complete run")
	Input.action_press("gas")

func _cue(id:StringName) -> void:
	if not Audio.TOWER.has(id): return
	calls.append(id)
	if String(id).begins_with("lap_"):
		age=g.elapsed-t.committed_at
		print("LAP CALL ",id," decision age=",age," frame=",Engine.get_process_frames())

func _physics_process(_dt:float) -> void:
	if g.phase==g.Phase.RESULTS:
		check(g.ui.page==&"summary" and g.profile.save_ok and g.profile.cleared and g.eclipse.hp==0,"cleared all five chapters")
		check(g.profile.previous_run.get("fork")==-1 and g.profile.previous_run.get("order")==-1,"first fork obeyed")
		check(g.profile.previous_run.get("high",false) and g.profile.previous_run.get("waited",false),"high road and waited for three")
		check(g.profile.previous_run.has("guide") and g.profile.previous_run.guide==g.profile.previous_run.get("river"),"met the convoy")
		print("LAP CLEAR ",g.profile.previous_run," at ",g.distance," failures=",failures)
		get_tree().quit(int(failures>0))
		return
	if g.phase!=g.Phase.RUNNING: return
	var s:float=g.distance
	var steer:float=g._story_line()
	var lane:float=g.target
	if not g.story.link:
		match g.story.chapter:
			0:
				if s>7300. and s<9450.:
					lane=(1. if mode=="lap_demo" else -1.)*g.Track.WING*g.road.course.fan(s)
				if mode=="lap_demo" and s>9650. and Audio.radio_left<=0.:
					check(t.chosen==1 and t.plan==-1 and t.clean,"went right after advice to go left")
					var expected:=&"lap_turn" if t.trip.followed() else &"lap_right"
					check(calls.count(expected)==1 and age>=1.35 and age<2.45,"one delayed reply")
					print("LAP DEMO ",calls," failures=",failures)
					set_physics_process(false)
					if Engine.get_write_movie_path().is_empty(): get_tree().quit(int(failures>0))
					else: Audio.finish_capture()
					return
			1:
				if s>11480. and s<13030.: lane=g.road.energy_line(s-g.road.HIGH)
			2:
				# Give the FLOW from the tunnel time to wear off before the count.
				if s>21500. and s<23000. and g.speed>96. and not t.counting: Input.action_release("gas")
				else: Input.action_press("gas")
				if t.heard.has(&"count_go") and not pressed:
					g.arcade.tap_nitro()
					pressed=true
			3:
				if s>=38200. and s<39780. and t.plan!=t.NONE:
					lane=t.plan*g.Track.WING*g.Track.window(s,38200.,38500.,39500.,39780.)
			4:
				if g.eclipse.armed: g.arcade.tap_nitro()
	if not g.boss(): steer=clampf((lane-g.pilot.lateral)*.48-g.pilot.velocity*.023,-1.,1.)
	Input.action_release("left_bank")
	Input.action_release("right_bank")
	if absf(steer)>.001: Input.action_press("left_bank" if steer<0. else "right_bank",absf(steer))

const GOOD:={"fork":-1,"order":-1,"high":true,"waited":true,"river":-1,"guide":-1}

func _chapter(n:int) -> void:
	Audio.silence()
	g.story.enter(n)
	t.begin(g)
	g.pilot.lateral=0.
	g.speed=120.
	g.elapsed=10.
	g.distance=g.story.offset+1600.

func _start(card:Dictionary) -> void:
	g.profile.previous_run=card.duplicate(true)
	t.new_flight()
	_chapter(0)

func _fork(plan:int,side:int) -> void:
	g.distance=7090.
	g.arcade.shields=3 if plan<0 else 1
	t._plaza(g.distance,7089.,.016)
	check(t.plan==plan,"actual spoken order")
	Audio.silence()
	t.quiet=0.
	g.elapsed+=8.
	g.distance=8100.
	g.pilot.lateral=side*g.Track.WING
	t._plaza(g.distance,8099.,.016)
	g.elapsed+=1.2
	g.distance=8244.
	t._plaza(g.distance,8243.,.016)
	check(not Audio.radio_active(),"let the pilot commit before speaking")
	g.elapsed+=.25
	g.distance=8274.
	t._plaza(g.distance,8273.,.016)

func _bridge(up:bool) -> void:
	_chapter(1)
	t.story_cue(3)
	Audio.silence()
	t.quiet=0.
	g.pilot.upper=up
	g.distance=g.road.HIGH
	t._viaduct(g.distance,g.distance-1.)
	g.elapsed+=1.8
	g.distance+=216.
	t._viaduct(g.distance,g.distance-1.)
	if up:
		g.distance=13021.
		t._viaduct(g.distance,13019.)
		g.distance=15200.
		t.introduced[g.events.PACK]=true
		t._viaduct(g.distance,g.distance-1.)
	t.complete()

func _checks() -> void:
	g.profile.previous_run={}
	g.begin_story(0,false,0.,431)
	g._enter(g.Phase.RUNNING)
	_fork(-1,1)
	check(not Audio.radio_key.begins_with("lap_"),"no invented decisions for legacy saves")
	check(t.trip.read({"fork":1.4,"order":"1","high":4,"guide":-5,"waited":[]}).is_empty(),"bad fields ignored")
	for row in [
		[-1,-1,-1,1,&"lap_right"],[1,1,1,-1,&"lap_left"],
		[-1,-1,-1,0,&"lap_middle_l"],[1,1,1,0,&"lap_middle_r"],
		[-1,-1,1,-1,&"lap_stuck_l"],[1,1,-1,1,&"lap_stuck_r"],
		[-1,0,-1,-1,&"lap_listen_m"],[-1,1,-1,-1,&"lap_listen_l"],
		[1,-1,1,1,&"lap_listen_r"],[-1,0,-1,0,&"lap_same_middle"]]:
		_start({"order":row[0],"fork":row[1]})
		_fork(row[2],row[3])
		check(Audio.radio_key==row[4],"fork "+str(row))
	_start(GOOD)
	_fork(1,1)
	check(not t.heard.has(&"swerve"),"a new order to repair isn't disobedience")
	_start(GOOD)
	Audio.voice_enabled=false
	_fork(-1,1)
	t.complete()
	check(not Audio.radio_active() and not t.trip.current.has("order") and not t.trip.last.has("said"),"muted advice has no caption or blame")
	Audio.voice_enabled=true
	_start(GOOD)
	_fork(-1,1)
	check(Audio.radio_key==&"lap_turn","remembers the count")
	_chapter(0)
	_fork(-1,1)
	check(not t.heard.has(&"lap_turn") and t.trip.current.is_empty(),"retry cannot repeat or commit the failed attempt")
	t.complete()
	check(t.trip.last.fork==-1 and t.trip.current.fork==1,"separate cards")
	_bridge(false)
	check(t.heard.has(&"lap_below") and t.memory.ignored==2,"second decision connects to first and counts for bluff")
	_chapter(4)
	t.sign_off()
	check(t.heard.has(&"lap_finish"),"last joke after two reversals")
	_start(GOOD)
	_fork(-1,1)
	t.complete()
	_bridge(true)
	check(t.heard.has(&"lap_above"),"gave the pilot the benefit of the doubt")
	_start({"high":false})
	_bridge(true)
	check(t.heard.has(&"lap_return"),"first time on top after taking the lower deck")
	for early in [false,true]:
		_start({"waited":early})
		_chapter(2)
		t.say(&"count_in")
		Audio.silence()
		t.quiet=0.
		t.counting=true
		t.jump_start=early
		t.boost_at=g.elapsed-.84
		t._countdown(23300.)
		check(t.heard.has(&"lap_early" if early else &"lap_wait"),"actual boost timing")
		t.complete()
		check(t.trip.current.get("waited")==(not early),"count result survives new reply")
	for side in [0,-1]:
		_start({"river":side,"guide":-1})
		_chapter(3)
		t.say(&"guide_right")
		Audio.silence()
		t.quiet=0.
		t.plan=1
		t.chosen=side
		t.committed_at=g.elapsed-1.4
		g.distance=38900.
		t._river(g.distance,g.distance-1.)
		check(t.heard.has(&"lap_straight" if side==0 else &"lap_swap"),"returns to previous rain city route")
	_start(GOOD)
	g.profile.complete(4,1234,88.)
	_fork(-1,1)
	var copy=g.Profile.new()
	copy.path=g.profile.path
	copy.load_data()
	check(copy.previous_run.fork==-1 and "lap_turn" in copy.previous_run.said,"immediate quit saves the line, not the unfinished route")
	g.profile.previous_run=copy.previous_run
	t.new_flight()
	_chapter(0)
	_fork(-1,1)
	check(not t.heard.has(&"lap_turn"),"previously played line stays retired after reload")
	t.complete()
	for case in [[0,true,0.],[0,false,7200.],[2,false,0.]]:
		g.begin_story(case[0],case[1],case[2],431)
		check(t.trip.last.is_empty(),"auto, preview, chapter select excluded")
	check(g.profile.previous_run.fork==-1,"previous clear intact")
	# At the next full ending replace the old directions and preserve only
	# one-off line receipts. Missing instructions must not leak across runs.
	g.begin_story(0,false,0.,431)
	g._enter(g.Phase.RUNNING)
	_fork(-1,1)
	t.complete()
	for i in 4: g.story.rows.append({"chapter":i})
	_chapter(4)
	g._enter(g.Phase.ENDING)
	g.arcade.score=4321
	g.story.finish(g)
	copy.load_data()
	check(copy.previous_run.get("fork")==1 and not copy.previous_run.has("waited"),"third trip reads only the most recent clear")
	check("lap_turn" in copy.previous_run.said,"one-time line remains retired")
	g.begin_story(0,false,0.,431)
	g._enter(g.Phase.RUNNING)
	_fork(-1,-1)
	check(t.heard.has(&"lap_listen_l"),"return to obedience after winning on the right")
	print("LAP CHECKS failures=",failures)
	get_tree().quit(int(failures>0))
