extends RefCounted
## Unattended player input for the story. Keep demo=false so the radio can
## ask questions and judge the same pickups, collisions and choices as usual.
const Track = preload("res://scripts/track.gd")
var rng := RandomNumberGenerator.new()
var choices := {}
var next_boost := 0.
var previous_branch := 0

func _init() -> void:
	rng.randomize()

func begin_stage(g) -> void:
	choices.clear()
	next_boost = rng.randf_range(8.,16.)
	previous_branch = 0
	print("OBSERVE route=",g.events.seed_id," stage=",g.night.race+1)

# Commit once per encounter. Never roll a new steering target each frame.
func pick(key:String, low:=0, high:=1) -> int:
	if not choices.has(key):
		choices[key] = rng.randi_range(low,high)
	return choices[key]

func event(kind:StringName,source:StringName,s:float,x:float,_value:float) -> void:
	if kind in [&"launch",&"bypass"] or (kind==&"reward" and source==&"air"):
		print("OBSERVE ",kind," ",source," s=",roundi(s)," x=",snappedf(x,.1))

func cue(id:StringName) -> void:
	if Audio.TOWER.has(id): print("OBSERVE radio=",id)

func step(g) -> void:
	if g.phase==g.Phase.RUNNING:
		Input.action_press("gas")
		var steer := _steer(g)
		_axis(steer)
		return
	Input.action_release("gas")
	if g.phase==g.Phase.ENDING and g.eclipse.free_flight():
		var choose:bool = g.tower.tape_choice() and g.eclipse.death>=18. and g.eclipse.death<18.6
		_axis(pick("tape",-1,1)*.8 if choose else g.eclipse.steer())
	else:
		_axis(0.)
	if g.phase==g.Phase.STANDINGS and g.ui.age>=5. and (Audio.radio_left<=0. or g.ui.age>=10.):
		g.continue_stage()
	if g.phase==g.Phase.RESULTS:
		if g.ui.page==&"retry" and g.ui.age>=3.: g.start_run()
		elif g.ui.page==&"summary" and g.ui.age>=9. and (Audio.radio_left<=0. or g.ui.age>=16.): g.begin_story(0)

func _axis(steer:float) -> void:
	Input.action_release("left_bank")
	Input.action_release("right_bank")
	if absf(steer)>.001:
		Input.action_press("left_bank" if steer<0. else "right_bank",absf(steer))

func _tap(g) -> void:
	var press := InputEventAction.new()
	press.action = &"thrust"
	press.pressed = true
	Input.parse_input_event(press)
	var release := InputEventAction.new()
	release.action = &"thrust"
	Input.parse_input_event(release)

func _steer(g) -> float:
	var s:float = g.distance
	var steer:float = g._story_line()
	if g.boss() or g.road.course.finale(s)>=0.:
		if (g.night.lit and not g.night.wall_tapped) or (g.eclipse.armed and g.arcade.nitro_left<=0.): _tap(g)
		return steer
	var branch:int = int(g.road.course.branch(s,g.pilot.lateral))
	if branch!=previous_branch:
		print("OBSERVE branch=",branch," s=",roundi(s))
		previous_branch=branch
	var line:float = g.target
	var e = g.traffic.nearest(s)
	var boost := false
	if g.flight.express:
		line = g.flight.lane
	elif not g.story.link and g.story.chapter==1 and s>=g.road.HIGH-190. and s<g.road.HIGH+g.road.SKY_LENGTH and pick("high"):
		line = g.road.energy_line(s-g.road.HIGH+25.)
	elif e and e.ramp_truck and e.anchor-s<320.:
		if pick("ramp%d"%e.serial)==1:
			line = e.x
			boost = e.express_ramp and e.anchor-s<171. and e.anchor>s and pick("fast%d"%e.serial)==1
		else:
			line = -4.2 if e.x>=0. else 4.2
	elif g.flight.arc>0. and s>=g.flight.arc and s<g.flight.arc+105. and g.pilot.air>0.:
		line = g.flight.arc_x if pick("air%d"%int(g.flight.arc)) else 0.
	elif not g.story.link:
		line = _city(g,s,line)
	if g.elapsed>=next_boost and g.arcade.energy>=35. and not (e and e.kind==&"laser"):
		next_boost = g.elapsed+rng.randf_range(6.,18.)
		boost = true
	if boost and g.arcade.energy>0. and g.arcade.nitro_left<=0.: _tap(g)
	return clampf((line-g.pilot.lateral)*.48-g.pilot.velocity*.023,-1.,1.)

func _city(g,s:float,line:float) -> float:
	match g.story.chapter:
		0:
			if s>=Track.Book.FIRST_CELLS-190. and s<Track.Book.FIRST_CELLS+140.:
				return 4.2 if pick("cells",0,3)==0 else 0.
			var lip:float = Track.Dusk.LIP
			if s>lip-75. and s<Track.Dusk.BANK+90.:
				return pick("gems",-1,1)*(2.4+3.*smoothstep(lip+35.,lip+150.,s))
			if s>=Track.FAN and s<Track.THROAT:
				return pick("plaza",-1,1)*Track.WING*Track.window(s,7470.,7980.,Track.JOIN,Track.THROAT-50.)
		1:
			var u:float = s-g.road.HIGH
			if u>=-190. and u<g.road.SKY_LENGTH:
				return -3.8
			for hole:float in g.road.GAPS:
				if s>hole-170. and s<hole+70. and pick("gap%d"%int(hole)):
					return 3.85 if hole==g.road.GAPS[0] else -3.85
		3:
			if s>=38050. and s<Track.Skyway.CLOSE:
				return pick("skyway",-1,1)*Track.WING*Track.window(s,38180.,38500.,Track.Skyway.JOIN,39740.)
	var course = g.road.course
	if course.fork>0. and s>course.fork-420. and s<course.merge+206.:
		return pick("bridge",-1,1)*Track.WING*course.interchange(s)
	var ev = g.events.active
	if ev and s>ev.start-170. and s<ev.end():
		if ev.kind==g.events.DROP:
			var cargo = g.events.carrier
			return cargo.x_at((s+25.-ev.start)/ev.length) if pick("drop%d"%int(ev.start)) else -signf(cargo.lane)*3.
		if ev.kind==g.events.TIDE:
			var lane := pick("current%d"%int(ev.start),-1,1)
			if lane>=0: return g.events.streams(clampf((s+25.-ev.start)/ev.length,0.,1.))[lane]
	return line
