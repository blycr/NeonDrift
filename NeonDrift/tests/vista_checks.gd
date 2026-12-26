extends "res://tests/switch_checks.gd"
# Only inputs are scripted. The chapter preview goes through normal seeding,
# spawn, acceleration and collision; no state feedback steers the flight.
const TITLES:=["Fracture","Zenith","Relay","Spires","Omen","Daybreak","Docks","Core","Draft","Brake","Ram"]
const MAPS:=[600,600,605,600,600,602,600,600,605,600,605]
const STAGES:=[1,3,3,0,2,0,0,0,3,1,3]
const FROM:=[14516.,33005.,33005.,7540.,22755.,5390.,7540.,7540.,33005.,14516.,33005.]
const END:=[546,788,789,844,776,687,937,910,778,702,617]
const KEYS:=[
	"W12-1200",
	"W0-1200",
	"W0-1200",
	"W0-1200 A145-227",
	"W0-1200 D745-798",
	"W0-1200 A97-126 D384-428",
	"W0-1200 D145-212",
	"W0-1200",
	"W0-1200 D243-266 A323-346",
	"W0-1200 S268-324 N395-402",
	"W0-1200 A243-265 N299-306 N365-372 D403-425"
]
var seen:=false
var max_guests:=0
var peak_at:=0
var count:=0

func _start() -> void:
	cuts=[0,1,10,3,4,5]
	if mode=="vista_check": cuts=[0,1,10,3,4,5,6,7,8,9,2]
	if mode=="vista_map":
		g.set_physics_process(false)
		_survey()
		get_tree().quit(failures)
		return
	super._start()

func _begin() -> void:
	id=cuts.pop_front()
	tick=0
	first=true
	peak=0.
	peak_at=0
	max_step=0.
	high=0.
	low=0.
	rails=0
	route=0
	max_guests=0
	seen=false
	for k in BUTTONS.values(): _key(k,false)
	g.begin_story(STAGES[id],false,FROM[id],MAPS[id])
	var e=g.events.schedule[0]
	side=e.side
	check(e.kind==[8,9,10,11,13,12,11,11,10,8,10][id],TITLES[id]+" live route "+str(MAPS[id]))
	actions.clear()
	held.clear()
	_queue(KEYS[id],TITLES[id],e.start)

func _log(kind:StringName,source:StringName,s:float,x:float,value:float) -> void:
	if kind==&"scrape" and source==&"rail": rails+=1
	if kind in [&"damage",&"scrape"]: print("CONTACT ",TITLES[id]," ",tick," ",kind," ",source," ",s," ",x," ",value)

func _physics_process(_dt:float) -> void:
	_drive_keys()
	var track=g.road.course
	var h=g.events.horizons
	var s:float=g.distance
	var x:float=g.pilot.lateral
	var y:float=track.level(s,true)+track.frame(s,x).origin.y-g.road.center.origin.y
	if not first:
		var angle:=rad_to_deg(previous.get_rotation_quaternion().angle_to(g.camera.basis.get_rotation_quaternion()))
		if angle>peak: peak_at=tick
		peak=maxf(peak,angle)
		max_step=maxf(max_step,absf(y-last_y))
	previous=g.camera.basis
	first=false
	last_y=y
	low=minf(y,low)
	high=maxf(y,high)
	if h.current:
		route=h.signed_exit
		match h.current:
			8: seen=seen or y< -52.
			9: seen=seen or (h.ceiling>.98 and h.racers[0].visible)
			10:
				max_guests=maxi(max_guests,g.traffic.visitors.filter(func(v):return v.live and v.active).size())
				seen=seen or g.traffic.joined==12
			11: seen=seen or h.illuminated==4
			12: seen=seen or h.weather>.98
			13: seen=seen or h.illuminated==3
	if tick%60==0:
		print("POS ",id," ",tick," ",roundi(s)," x=",snappedf(x,.1)," y=",snappedf(y,.1)," kmh=",roundi(g.speed*3.6)," action=",h.current," draft=",g.traffic.borrowed)
		if stills and tick>0:
			var shot:=get_viewport().get_texture().get_image()
			shot.resize(704,396)
			shot.save_jpg(OS.get_environment("NEON_PROOF")+"/%d_%03d.jpg"%[id,tick],.93)
	tick+=1
	count+=1
	if tick<=END[id] and g.phase==g.Phase.RUNNING: return
	print("REEL ",TITLES[id]," end=",roundi(s)," hits=",g.arcade.hits," rails=",rails," peak=",snappedf(peak,.01)," tick=",peak_at," step=",snappedf(max_step,.01)," exit=",route," joined=",g.traffic.joined," simultaneous=",max_guests," borrowed=",g.traffic.borrowed," frames=",count)
	check(not g.demo and not g.story.auto and g.phase==g.Phase.RUNNING and rails==0 and g.arcade.hits==0,TITLES[id]+" manual clear")
	check(seen and s>=track.sight_end,TITLES[id]+" complete")
	check(peak<5. and max_step<2.4,TITLES[id]+" camera and deck")
	if id in [3,6,7]: check(route==(-1 if id==3 else (1 if id==6 else 0)),TITLES[id]+" exit")
	if id==8: check(g.traffic.borrowed,"real guest slipstream")
	if id==10: check(g.arcade.takedowns>0 and g.traffic.borrowed,"slipstream and ram at speed")
	if id==3: check(g.arcade.gates==3,"three accelerators agree with radio")
	if not cuts.is_empty(): _begin()
	else:
		set_physics_process(false)
		g.set_physics_process(false)
		print("DONE failures=",failures)
		if failures>0: get_tree().quit(failures)
		else: Audio.finish_capture()

func _survey() -> void:
	for i in 6:
		g.begin_story(STAGES[i],false,FROM[i],MAPS[i])
		var track=g.road.course
		var safe:=true
		var error:=0.
		for j in 419:
			var s:float=FROM[i]+4.4*j
			track.advance(s)
			for offset in [0.,55.,109.,188.,262.,380.]:
				var at:float=s+offset
				var ix:=roundi(at/2.5)
				var k:int=ix-track.anchor
				var center:Vector4=track.ribbon[k*3]
				var p:=Vector3(center.x,center.y,center.z)
				var pose:Transform3D=track.frame(ix*2.5)
				error=maxf(error,p.distance_to(pose.origin))
				if offset<=109.: safe=safe and pose.origin.distance_to(track.frame(ix*2.5,0.,0.,true).origin)<.001
				if track.divided(ix*2.5):
					for side_x:float in [-1.,1.]:
						var z:Vector4=track.joints[k]
						var shift:=Vector2(z.x,z.y) if side_x<0. else Vector2(z.z,z.w)
						var rendered:=p+pose.basis.x*(side_x*25.2+shift.x)+pose.basis.y*shift.y
						error=maxf(error,rendered.distance_to(track.frame(ix*2.5,side_x*25.2).origin))
		check(error<.0001,TITLES[i]+" mesh vs collision max "+str(error))
		check(safe,TITLES[i]+" stable last 109 m")
	g.home()
	g.start_run()
	var kinds:={}
	var warning:=true
	var prior:=0.
	for i in 18500:
		var s:=4.4*i
		g.road.advance(s,i/60.,0.,0.)
		g.events.step(prior,s,1./60.)
		var evt=g.events.active
		if evt and evt.kind>=4 and not kinds.has(evt.kind):
			kinds[evt.kind]=true
			warning=warning and evt.start-s>=528.
		prior=s
	check(kinds.size()==10 and warning,"all ten major events at 950 km/h with two seconds notice")
	g.events.reset(true,4,40000.)
	check(g.events.schedule.is_empty() and not g.events.horizons.visible and g.road.course.delta==0.,"boss isolation")
