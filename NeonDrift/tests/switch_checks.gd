extends Node
# Fixed keyboard sequences. This harness never writes the hull transform, speed,
# charge, aim or camera, and never feeds steering back from game state.
var mode:String
var g
var id:=0
var tick:=0
var cuts:=[0,1,2,3,4]
var actions:={}
var held:={}
const MAP:={KEY_W:"gas",KEY_S:"brake",KEY_A:"left_bank",KEY_D:"right_bank",KEY_SPACE:"thrust"}
var failures:=0
var first:=true
var previous:=Basis.IDENTITY
var peak:=0.
var high:=0.
var low:=0.
var rails:=0
var crossed:=0
var height:=0.
var lifted:=false
var cleared:=false
var side:=0.
var route:=0
var stills:=false
var max_step:=0.
var last_y:=0.
const LABELS:=["bridge","grid","pulse","under","over","gap","drain","lower","night"]
const START:=[14500.,21305.,27980.,32980.,32980.,27980.,27980.,14500.,21305.]
const CITY:=[1,2,2,3,3,2,2,1,2]
const LENGTHS:=[604,741,532,778,708,528,520,717,763]
const BUTTONS:={"W":KEY_W,"S":KEY_S,"D":KEY_D,"A":KEY_A,"N":KEY_SPACE}
const INPUTS:=[
	"W0-1300 R90-188",
	"W0-1300 A119-130 D295-310 A625-636",
	"W0-1300 L148-172",
	"W0-1300",
	"W0-1300 R125-218",
	"W0-1300 R148-172",
	"W0-1300",
	"W0-1300 L102-195",
	"W0-1300 A119-130 S231-250 D315-329 A645-656"
]

func _ready() -> void:
	g=get_parent()
	set_physics_process(false)
	process_physics_priority=-32
	call_deferred("_start")

func check(ok:bool,what:String) -> void:
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",what)

func _key(k:int,pressed:bool) -> void:
	var ev:=InputEventKey.new()
	ev.physical_keycode=k
	ev.keycode=k
	ev.pressed=pressed
	ev.set_meta("replay",true)
	Input.parse_input_event(ev)
	Input.flush_buffered_events()

func _start() -> void:
	if mode=="switch_check": cuts=[0,1,2,3,4,5,6,7,8]
	if mode=="switch_geometry":
		g.set_physics_process(false)
		_geometry()
		_endless()
		get_tree().quit(failures)
		return
	stills=mode.ends_with("_stills") and DisplayServer.get_name()!="headless"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			cuts.clear()
			for value in a.trim_prefix("--shots=").split(","): cuts.append(int(value))
	g.arcade.event.connect(_log)
	_begin()
	set_physics_process(true)

func _begin() -> void:
	id=cuts.pop_front()
	tick=0
	first=true
	peak=0.
	max_step=0.
	high=0.
	low=0.
	height=0.
	lifted=false
	cleared=false
	rails=0
	crossed=0
	route=0
	for k in BUTTONS.values(): _key(k,false)
	g.begin_story(CITY[id],false,START[id])
	var e=g.events.schedule[0]
	side=e.side
	actions.clear()
	held.clear()
	var line:String=INPUTS[id]
	if id==0: line=line.replace("W0","W12")
	_queue(line,LABELS[id],e.start)

func _queue(line:String,label:String,at:float) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--inputs="):line=a.trim_prefix("--inputs=").replace(","," ")
	line=line.replace("R","D" if side>0. else "A").replace("L","A" if side>0. else "D")
	print("SWITCH ",label," at=",at," side=",side," controls=",line)
	for op in line.split(" "):
		var span:=op.substr(1).split("-")
		for j in 2:
			var k:=int(span[j])
			if not actions.has(k): actions[k]=[]
			actions[k].append(BUTTONS[op[0]]*(1 if j==0 else -1))

func _log(kind:StringName,source:StringName,s:float,x:float,value:float) -> void:
	if kind==&"scrape" and source==&"rail": rails+=1
	if kind in [&"damage",&"scrape"]: print("CONTACT ",LABELS[id]," ",tick," ",kind," ",source," ",s," ",x," ",value)

func _drive_keys() -> void:
	for code in actions.get(tick,[]):
		if code>0: held[code]=true
		else: held.erase(-code)
		_key(absi(code),code>0)
	# A hidden MovieWriter window can lose focus while a key is held. Restore
	# the current input sample only, without generating another double tap.
	for code in held:
		if not Input.is_action_pressed(MAP[code]): Input.action_press(MAP[code])

func _physics_process(_dt:float) -> void:
	_drive_keys()
	var works=g.events.works
	var course=g.road.course
	var s:float=g.distance
	var x:float=g.pilot.lateral
	var pose:Transform3D=course.frame(s,x)
	var y:float=pose.origin.y-g.road.center.origin.y
	var arm:float=course.branch(s,x)
	if not first:
		peak=maxf(peak,rad_to_deg(previous.get_rotation_quaternion().angle_to(g.camera.basis.get_rotation_quaternion())))
		max_step=maxf(max_step,absf(y-last_y))
	if arm!=0.:
		if route!=int(arm): crossed+=1
		route=int(arm)
	if g.pilot.air>1.82: lifted=true
	if works.reaction==2: cleared=true
	last_y=y
	previous=g.camera.basis
	first=false
	height=maxf(height,g.pilot.air)
	high=maxf(high,y)
	low=minf(low,y)
	if tick%60==0:
		print("POS ",id," ",tick," ",roundi(s)," x=",snappedf(x,.1)," y=",snappedf(y,.1)," kmh=",roundi(g.speed*3.6)," air=",snappedf(g.pilot.air,.1)," focus=",works.reaction," dark=",snappedf(works.fade,.01))
	if stills and tick>0 and (tick%60==0 or (id==2 and tick>246 and tick<372 and tick%12==0) or (id in [3,4] and tick>384 and tick<530 and tick%18==0)):
		var shot:=get_viewport().get_texture().get_image()
		shot.resize(640,360)
		shot.save_jpg(OS.get_environment("NEON_PROOF")+"/%d_%03d.jpg"%[id,tick],.93)
	tick+=1
	if tick<=LENGTHS[id] and g.phase==g.Phase.RUNNING: return
	print("REEL ",LABELS[id]," distance=",roundi(s)," x=",snappedf(x,.1)," hits=",g.arcade.hits," rails=",rails," peak=",snappedf(peak,.01)," step=",snappedf(max_step,.01)," side=",route," air=",height," range=",low,"..",high," reaction=",works.reaction)
	check(not g.demo and not g.story.auto and g.phase==g.Phase.RUNNING and rails==0,"manual "+LABELS[id])
	match id:
		0,3,4,7:
			var target:=int(side) if id==0 or id==4 else (0 if id==3 else int(-side))
			check(route==target and crossed==absi(target) and s>course.merge,"choice and merge "+LABELS[id])
			check(peak<6. and max_step<2.2,"camera and deck continuity "+LABELS[id])
			if id==4: check(high>58.,"over the carrier")
			if id==3: check(high<.05 and low>-.05,"belly passage")
		1,8: check(works.lit and works.dark_peak>.99 and works.fade<.01,"blackout and recovery")
		2: check(cleared and lifted and g.pilot.air==0.,"kicker and landing")
		5: check(works.reaction==1 and not lifted,"clean magnetic gap")
		6: check(works.reaction==-1 and not lifted,"missed pulse dampens only")
	if not cuts.is_empty(): _begin()
	else:
		set_physics_process(false)
		g.set_physics_process(false)
		print("DONE failures=",failures)
		if failures>0: get_tree().quit(failures)
		else: Audio.finish_capture()

func _geometry() -> void:
	for c in [1,3]:
		g.begin_story(c,false)
		var t=g.road.course
		var worst:=0.
		var lock:=0.
		var motion:=0.
		var seam:=0.
		for dir:float in [-1.,1.]:
			t.express=dir
			t.reset(797,t.fork-580.)
			for i in range(int(t.fork-560.),int(t.merge+220.),7):
				t.advance(i)
				for ahead in [0.,40.,125.,280.,361.]:
					var station:float=floorf((i+ahead)/t.STEP)*t.STEP
					if not t.divided(station): continue
					var j:=roundi(station/t.STEP)-int(t.anchor)
					var base:Vector4=t.ribbon[3*j]
					var fx:Vector4=t.ribbon[3*j+1]
					var fy:Vector4=t.ribbon[3*j+2]
					var joint:Vector4=t.joints[j]
					for arm:float in [-1.,0.,1.]:
						var offset:float=arm*t.WING
						var gp:=Vector3(base.x,base.y,base.z)+Vector3(fx.x,fx.y,fx.z)*offset
						if arm!=0.:
							gp+=Vector3(fx.x,fx.y,fx.z)*(joint.x if arm<0. else joint.z)+Vector3(fy.x,fy.y,fy.z)*(joint.y if arm<0. else joint.w)
						var hull:Transform3D=t.frame(station,offset)
						worst=maxf(worst,hull.origin.distance_to(gp))
						var settled:Transform3D=t.frame(station,offset,arm,true)
						var diff:=hull.origin.distance_to(settled.origin)
						if ahead<=125.: lock=maxf(lock,diff)
						else: motion=maxf(motion,diff)
						if station<t.fork+1. or station>=t.merge-2.5: seam=maxf(seam,absf(t.shift_at(station,arm,true).y))
		print("GEOMETRY ",c," ribbon=",worst," locked=",lock," motion=",motion," seam=",seam)
		check(worst<.001 and lock<.001 and seam<.06 and motion>28.,"visible and drivable joints match in chapter "+str(c+1))

func _endless() -> void:
	g.home()
	g.start_run()
	var events=g.events
	var track=g.road.course
	var first_seen:={}
	var kinds:={}
	var warnings:=true
	var clear:=true
	var straight:=true
	var old:=0.
	for i in 7800:
		var s:=i*4.4
		g.road.advance(s,i/60.,0.,0.)
		events.step(old,s,1./60.)
		var e=events.active
		if e and e.kind>=events.BRIDGE:
			if not first_seen.has(e.start):
				first_seen[e.start]=e.start-s
				warnings=warnings and e.start-s>=528.
			kinds[e.kind]=true
			if e.kind==events.PULSE and absf(s-e.start)<132.:
				straight=straight and absf(track.curvature(s))<.00005 and absf(track.frame(s).basis.z.y)<.0001
			if e.kind in [events.BRIDGE,events.TITAN] and track.divided(s):
				clear=clear and track.branch(s,0.)==0. and track.bounds(s,0.).x< -9. and track.bounds(s,0.).y>9.
				straight=straight and absf(track.curvature(s))<.00005
		old=s
	check(kinds.has_all([events.BRIDGE,events.PULSE,events.TITAN,events.GRID]) and warnings,"all four switchyard events forecast at least 2 seconds before entry at 950 km/h")
	check(clear and straight,"endless clear centre and straight deployment windows")
	events.reset(false,-1,0.)
	check(events.works.fade==0. and not events.works.titan.visible and track.merge<0. and not events.active,"outage, crossing and vehicles clear on exit")
