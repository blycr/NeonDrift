extends RefCounted
## Lan answers the driver's hands, not the course. One instruction per final
## stretch, a call on every white flash, quiet when he follows, and a tone
## that changes with every time he went against her tonight.
const Route=preload("res://scripts/night_route.gd")
const VIEW_FROM:=-2960.
const VIEW_UNTIL:=-1090.
const OK:=[&"ln_x_ok1",&"ln_x_ok2",&"ln_x_ok3",&"ln_x_ok4",&"ln_x_ok5"]
const BACK:=[&"ln_x_back1",&"ln_x_back2",&"ln_x_back3"]
const CUES:=3
var rng:=RandomNumberGenerator.new()
var played:={}
var prefix:=""
var pending:=&""
var pending_until:=-INF
var cue_beat:=-1
var last_cue:=0
var last_ok:=&""
var elapsed:=-INF
var lift:=0.
const DISPLAYS:=[&"vista_fire_a",&"vista_fire_b",&"vista_fire_c"]
const FIRST:=[&"fuse_first_a",&"fuse_first_b",&"play_win0"]
const CHAIN:=[&"fuse_chain_a",&"fuse_chain_b"]
# Read by night.gd. Kept so the mission code needs no voice branches.
var repaired:=-1
var launched:=""

func reset(mode:int) -> void:
	prefix="ln_%d_"%mode
	played.clear()
	pending=&""
	pending_until=-INF
	cue_beat=-1
	elapsed=-INF
	lift=0.
	repaired=-1
	launched=""

func _key(name:String) -> StringName:
	return StringName(prefix+name)

func _say(n,id:StringName,interrupt:=false) -> bool:
	if not Audio.sounds.has(id) or not n.g.tower.say(id,interrupt): return false
	elapsed=n.g.elapsed
	return true

# One beat has resolved. Defiance is an input against her call: steering off
# the line she asked for, lifting off the throttle, or a press away from the
# white flash. A miss with his hands where she wanted them stays silent.
func beat(n,success:bool,defied:bool,kind:="") -> void:
	var t=n.g.tower
	if prefix=="ln_0_" and n.u>=0.:
		# The same fuse also raises a generic scene event. Give it only one reply.
		if t.scene_calls.candidate in [&"play_win0",&"play_lose0"]: t.scene_calls.candidate=&""
		if not t.trip.audible() or n.g.demo or n.g.story.auto: return
		if success:
			var id:StringName
			if n.hits==n.target_count(): id=&"fuse_all"
			elif n.g.elapsed-elapsed<4.: return
			elif n.cursor>0 and not (n.feats & (1<<(n.cursor-1))): id=&"fuse_back"
			elif n.hits==1: id=FIRST[rng.randi_range(0,FIRST.size()-1)]
			elif n.hits==2: id=CHAIN[rng.randi_range(0,1)]
			if id!=&"" and not played.has(id):
				_queue(n,id)
				pending_until=n.g.elapsed+1.35
			return
		if not defied: return
		if n.cursor+1==n.target_count():
			t.defiance+=1
			if not played.has(&"play_lose0") and n.g.elapsed-elapsed>5.: _queue(n,&"play_lose0")
			return
	if success:
		if t.defiance>=3 and not t.jokes.has(&"ln_x_back"):
			t.jokes[&"ln_x_back"]=true
			_queue(n,BACK[rng.randi_range(0,BACK.size()-1)])
		elif n.g.elapsed-elapsed>8. and rng.randf()<.35:
			var options:=OK.filter(func(id): return id!=last_ok)
			last_ok=options[rng.randi_range(0,options.size()-1)]
			_queue(n,last_ok)
		return
	if not defied: return
	t.defiance+=1
	var tier:="1" if t.defiance<3 else ("3" if t.defiance<5 else "5")
	var id:=_key("d"+tier+(kind if tier!="5" else ""))
	if not Audio.sounds.has(id): id=_key("d"+tier)
	if played.has(id): return
	played[id]=true
	_queue(n,id)

func _queue(n,id:StringName) -> void:
	# A scripted answer and the scene observation describe the same beat.
	n.g.tower.scene_calls.clear_beat()
	pending=id
	pending_until=n.g.elapsed+2.4

func _cue(n) -> void:
	if not n.timed() or not n.lit or n.cursor==cue_beat or n.g.tower.defiance>=5: return
	cue_beat=n.cursor
	# Never the same call twice in a row.
	var pick:=rng.randi_range(1,CUES if last_cue==0 else CUES-1)
	if last_cue>0 and pick>=last_cue: pick+=1
	last_cue=pick
	_say(n,_key("cue%d"%pick),true)

# Keep optional chatter out of the seconds before her instruction or the next mark.
func reserved(n,seconds:float) -> bool:
	if n.race not in range(8) or n.u< -2700.: return false
	var reach:float=n.u+maxf(n.g.speed,n.g.arcade.FLOW_SPEED)*seconds
	if not played.has("in") and n.u<410.: return reach>=VIEW_UNTIL
	if n.mode==5: return n.u<Route.ECHO_MID+400. and reach>=Route.ECHO_MID-200.
	var marks:Array=n.BEATS[n.mode]
	if n.cursor>=marks.size(): return false
	var mark:Vector3=marks[n.cursor]
	return reach>=mark.x-(.88*n.g.speed if n.timed() else mark.z*(1.-n.HOLD))

func step(n) -> void:
	var g=n.g
	var t=g.tower
	if not t.trip.audible():
		pending=&""
		return
	_cue(n)
	if n.mode==5 and n.echo.second>=0. and not n.echo.complete and not g.throttle: lift+=g.get_physics_process_delta_time()
	if Audio.radio_left>0. or t.quiet>0. or t.damage_age<1.1: return
	if pending!=&"":
		if g.elapsed<=pending_until and _say(n,pending): played[pending]=true
		pending=&""
		return
	if not n.special:
		if not g.throttle or g.speed<24. or t.choices.pending!=&"": return
		if n.race==0 and n.u<VIEW_FROM and not played.has("fire") and n.art.fireworks_in_view(g.distance):
			var sighting:StringName=DISPLAYS[rng.randi_range(0,DISPLAYS.size()-1)]
			if t.banter._listening() and not t.impacts.pending and g.elapsed-t.banter.last_comment>5. and t.banter._room(t,sighting,true) and t._banter(sighting):
				played["fire"]=true
				t.banter.last_comment=g.elapsed
				return
		if n.u<VIEW_FROM and n.race in [1,3] and not played.has("vista") and Route.vista(n.race,g.distance)>.94:
			var line:=&"vista_whale" if n.race==1 else &"vista_tugs"
			if not t.impacts.pending and t.banter._listening() and t.banter._room(t,line,true) and t._banter(line):
				played["vista"]=true
				t.banter.last_comment=g.elapsed
				return
		if n.race==1 and n.u>3200. and n.u<3900. and not played.has("vista") and t.banter._listening() and t.banter._room(t,&"vista_wind",true):
			if t._banter(&"vista_wind"):
				played["vista"]=true
				return
		if n.u<VIEW_UNTIL:
			if n.u>=VIEW_FROM and not played.has("vista") and not played.has("view") and t.outer.settled and g.elapsed>t.outer.result_until and t.outer.mission!=t.outer.PHOTO:
				var length:float=Audio.call_length(_key("view")) if Audio.sounds.has(_key("view")) else INF
				if n.u+maxf(g.speed,g.arcade.FLOW_SPEED)*length<VIEW_UNTIL and _say(n,_key("view")): played["view"]=true
			return
	if played.has("in"): return
	if n.mode==5:
		if n.echo.second>=0. and n.u<Route.ECHO_MID+300. and _say(n,_key("in")): played["in"]=true
	elif n.cursor==0 and n.u<(2.1 if n.special else 410.) and _say(n,_key("in")):
		played["in"]=true
