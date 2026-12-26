extends Node3D
## One run seed owns the optional events. Resetting a chapter never
## consumes the traffic director's RNG or changes a previously seen route.
const Track=preload("res://scripts/track.gd")
const Book=Track.Book
const Supply=preload("res://scripts/supply.gd")
enum { NONE, TIDE, DROP, PACK, BRIDGE, PULSE, TITAN, GRID, FALL, MIRROR, RALLY, PLAZA, CLOUDS, OMEN }
var horizons:=preload("res://scripts/horizons.gd").new()
var works:=preload("res://scripts/switchyard.gd").new()
const AQUA:=Color("3cffe7")
const GOLD:=Color("ffb951")
const WARNING:=550. # >2 seconds of preview even at 264 m/s
const RADIUS:=1.85
const TIDE_RATE:=.44
const GUIDE_LEAD:=.105

class Event:
	var kind:int
	var start:float
	var length:float
	var side:float
	var phase:float
	var bias:float
	func end() -> float: return start+length

var game
var seed_id:=0
var chapter:=-1
var schedule:Array[Event]=[]
var water:Array[Vector4]=[]
var pads:Array[Vector4]=[]
var active:Event
var carrier:=Supply.new()
var next_sector:=0
var matching:=false
var following:=false
var tide_lane:=-1
var endless:=false
var strength:=0.
var ride:=0.
var charge_time:=0.
var tone_wait:=0.
var phase:=0.
var lanes:=Vector2.ZERO
var pad_at:=Vector4.ZERO
var pool_at:=Vector4.ZERO
var convoy:=0.
var hint:=""
var accent:=AQUA

func setup(root) -> void:
	game=root
	add_child(carrier)
	carrier.setup(root.vistas.river,root.traffic.art)
	add_child(works)
	works.setup(root)
	add_child(horizons)
	horizons.setup(root)
	game.traffic.events=self

func new_trip() -> void:
	seed_id=randi()
	# A supplied route code is useful for film takes and reproducible reports.
	if not game.check_id.is_empty(): seed_id=431
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--route=") and arg.substr(8).is_valid_int():
			seed_id=arg.substr(8).to_int()

func _slot(rng:RandomNumberGenerator,kind:int,at:float,length:float,bias:=0.) -> void:
	var e:=Event.new()
	e.kind=kind
	e.side=-1. if rng.randi()%2 else 1.
	e.phase=rng.randf_range(-1.15,1.15)
	e.start=at+rng.randf_range(0.,26.)
	e.length=length
	e.bias=bias
	schedule.append(e)

# Keep route codes and recorded inputs stable beyond the tutorial. Consume
# the old slot's length (variable currents only), side, phase and offset.
func _skip_opening_slot(rng:RandomNumberGenerator,variable_length:bool) -> void:
	if variable_length: rng.randf()
	rng.randi()
	rng.randf()
	rng.randf()

func _large(kind:int,at:float,length:float) -> void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=seed_id+int(at)*177
	var e:=Event.new()
	e.kind=kind
	e.side=1. if rng.randi()%2 else -1.
	e.phase=rng.randf_range(-1.,1.)
	e.start=at
	e.length=length
	if kind in [PULSE,GRID]: e.start+=rng.randf_range(-38.,38.)
	schedule.append(e)
	if kind>=FALL:
		var road=game.road.course
		road.sight=at
		road.sight_end=at+length
		road.delta=-53. if kind==FALL else (46. if kind==CLOUDS else 0.)
	if kind in [BRIDGE,TITAN,PLAZA]:
		var course=game.road.course
		course.atrium=kind==PLAZA
		course.fork=at
		course.merge=at+length
		course.express=e.side
		course.freight=kind==TITAN

# Reserve the whole width, including both branches of a moving current.
# Planning runs before the strip comes into view, so use the full schedule.
func overlaps_strip(first:float,last:float) -> bool:
	for e in schedule:
		if e.kind in [TIDE,BRIDGE,TITAN] and first<=e.end() and last>=e.start: return true
	for pad in pads:
		if first<=pad.x+pad.y and last>=pad.x: return true
	return false

func protected_at(at:float) -> bool:
	for e in schedule:
		if e.kind>=FALL and at>e.start-480. and at<e.end()+154.: return true
		if e.kind in [BRIDGE,TITAN] and at>e.start-425. and at<e.end()+245.: return true
		if e.kind==GRID and at>e.start-215. and at<e.end()+160.: return true
		if e.kind==PULSE and at>e.start-544. and at<e.end()+125.: return true
	return false

func reset(enabled:bool,act:int,s:float) -> void:
	chapter=act
	active=null
	schedule.clear()
	pads.clear()
	water.clear()
	next_sector=2
	endless=enabled and act==-1
	convoy=0.
	strength=0.
	matching=false
	following=false
	tide_lane=-1
	pad_at=Vector4.ZERO
	pool_at=Vector4.ZERO
	hint=""
	carrier.clear()
	works.clear()
	horizons.clear()
	game.road.course.atrium=false
	game.road.course.sight=-5000.
	game.road.course.sight_end=-4000.
	game.road.course.delta=0.
	game.road.course.fork=-5000.
	game.road.course.merge=-4000.
	for key in ["tide","current_path","rain_pool","burst_pad","delivery"]:
		game.road.asphalt.set_shader_parameter(key,Vector4.ZERO)
	if not enabled or act==4: return
	var rng:=RandomNumberGenerator.new()
	rng.seed=seed_id+act*7717
	# These intervals are between the real corrected encounters. Keep
	# junctions, landings, the beat tunnel, radio set pieces and finale free.
	match act:
		0:
			# One optional pickup lesson before the fork. On cloud routes
			# the view has this stretch to itself. Currents start outside.
			if posmod(seed_id,7)==0:
				_skip_opening_slot(rng,false)
				_large(CLOUDS,5850.,900.)
			else:
				if seed_id%2==1: _skip_opening_slot(rng,true)
				_slot(rng,DROP,6045.,230.)
				if seed_id%2!=1: _skip_opening_slot(rng,true)
			if posmod(seed_id,7)==5: _large(PLAZA,Track.SPLIT,Track.JOIN-Track.SPLIT)
		1:
			_slot(rng,PACK,10160.,697.)
			if posmod(seed_id,6)==0: _large(FALL,14900.,550.)
			else: _large(BRIDGE,14950.,500.)
			var late:=DROP if rng.randi()%2 else TIDE
			_slot(rng,late,18585.,414.,5.5 if rng.randi()%2 else -5.5)
		2:
			if posmod(seed_id,8)==0: _large(OMEN,23300.,900.)
			else: _large(GRID,21670.,840.)
			_large(PULSE,28600.,224.)
			_slot(rng,TIDE,29140.,535.,4.9 if rng.randi()%2 else -4.9)
		3:
			_slot(rng,TIDE,32245.,632.,4.85)
			match posmod(seed_id,10):
				0: _large(MIRROR,33550.,900.)
				5: _large(RALLY,33550.,900.)
				_: _large(TITAN,33500.,700.)
			_slot(rng,PACK,35125.,455.)
			_rain(rng)
		-1: _extend(s)
	if act>=0: _outer(rng,act)
	while not schedule.is_empty() and schedule[0].end()+65.<s: schedule.pop_front()
	_select(s)
	if not game.check_id.is_empty():
		print("EVENT ROUTE ",seed_id," chapter ",act+1," ",schedule.map(func(e):return [e.kind,roundi(e.start),roundi(e.length),e.side,snappedf(e.phase,.01),e.bias]))

# Use the same route seed on retries. The open stretches before each jump
# have a clean exit beyond the current, including its random phase offset.
func _outer(rng:RandomNumberGenerator,act:int) -> void:
	var start:float=(act+1)*Book.LENGTH
	match act:
		0:
			_slot(rng,TIDE,Book.FIRST_CURRENT,620.,1.05)
			_slot(rng,PACK,start+5490.,770.)
			_slot(rng,TIDE,start+9070.,980.,-1.3)
			_slot(rng,DROP,start+12720.,376.)
			_slot(rng,TIDE,start+14455.,1030.)
		1:
			_slot(rng,PACK,start+1900.,740.)
			_slot(rng,TIDE,start+3700.,980.,-1.15)
			_slot(rng,DROP,start+7320.,388.)
			_slot(rng,TIDE,start+10880.,958.,1.2)
			_slot(rng,PACK,start+14480.,720.)
		2:
			_slot(rng,TIDE,start+3700.,1010.,1.2)
			_slot(rng,PACK,start+7260.,735.)
			_slot(rng,TIDE,start+10880.,970.,-1.15)
			_slot(rng,DROP,start+14500.,365.)
		3:
			_slot(rng,TIDE,start+85.,990.,-1.15)
			_slot(rng,PACK,start+3660.,775.)
			_slot(rng,TIDE,start+7280.,980.,1.2)
			_slot(rng,DROP,start+10900.,430.)
			_slot(rng,TIDE,start+14470.,1020.)

func _extend(s:float) -> void:
	# Reserve an open-air slot before the endless encounter planner gets
	# there. Skip occasional sectors and avoid consecutive repeats.
	while next_sector*Track.PERIOD<s+3000.:
		var rng:=RandomNumberGenerator.new()
		rng.seed=seed_id+next_sector*19477
		var base:=next_sector*Track.PERIOD
		if next_sector%4==3:
			var pool:=[BRIDGE,PULSE,TITAN,GRID,FALL,OMEN,RALLY,PLAZA,MIRROR,CLOUDS]
			var kind:int=pool[posmod(seed_id+next_sector/4-1,pool.size())]
			var span:=600. if kind>=FALL else (224. if kind==PULSE else (620. if kind==TITAN else 500.))
			_large(kind,base+500.,span)
			next_sector+=1
			continue
		var kind:=1+posmod(next_sector+seed_id,3)
		if rng.randf()<.46: kind=1+posmod(kind,3)
		if not schedule.is_empty() and schedule[-1].kind==kind: kind=1+posmod(kind,3)
		if kind==DROP: _slot(rng,DROP,base+322.,505.)
		elif kind==PACK: _slot(rng,PACK,base+123.,708.)
		else: _slot(rng,TIDE,base+166.,904.)
		next_sector+=1

func reserved(at:float) -> bool:
	if chapter!=-1: return false
	if protected_at(at): return true
	for event in schedule:
		# Endless patrols can appear 410 * .48 metres before their anchor.
		var exit_room:=210. if event.kind==TIDE else 155.
		if at>event.start-128. and at<event.end()+exit_room: return true
	return false

func _rain(rng:RandomNumberGenerator) -> void:
	# The first pair teaches the signs. Select only existing straight sprint
	# windows. Pools leave the centre dry and end well ahead of the next ramp.
	for i in Book.PAD_STARTS.size():
		var at:float=30000.+Book.PAD_STARTS[i]
		if protected_at(at): continue
		if at>=Track.Skyway.OPEN or (at>32000. and at<33000.) or (at>35000. and at<35700.): continue
		var side:=1. if i==0 or rng.randi()%2 else -1.
		if i in [1,2,6]: side=1.
		if i==5: side=-1.
		var x:=side*(4.2 if i==0 else rng.randf_range(4.1,6.5))
		var span:=Book.PAD_LENGTH if i==0 else rng.randf_range(58.,82.)
		pads.append(Vector4(at,span,x,2.5))
	water.append(Vector4(30600.,128.,-4.2,2.5))
	for at:float in [31400.,33155.,33620.,34405.,35795.,36425.,37365.]:
		if protected_at(at): continue
		if rng.randf()<.18: continue
		var side:float=-1. if rng.randi()%2 else 1.
		if at==31400.: side=1.
		if at==34405.: side=-1.
		var lane:=side*rng.randf_range(5.8,7.65)
		water.append(Vector4(at+rng.randf_range(0.,38.),rng.randf_range(54.,98.),lane,2.1))

static func _near(zones:Array[Vector4],s:float) -> Vector4:
	for z in zones:
		if s<z.x-WARNING: break
		if s<z.x+z.y+24.:
			z.x-=s
			return z
	return Vector4.ZERO

static func touches(z:Vector4,x:float,reach:=0.) -> bool:
	return z.w>0. and z.x<=reach and z.x+z.y>0. and absf(x-z.z)<z.w

func surface(s:float,pilot,bus) -> void:
	pool_at=_near(water,s)
	pad_at=_near(pads,s)
	var mat:ShaderMaterial=game.road.asphalt
	mat.set_shader_parameter("rain_pool",pool_at)
	mat.set_shader_parameter("burst_pad",pad_at)
	if pilot.air>0. or pilot.rise>0. or pilot.deck>0.: return
	if touches(pool_at,pilot.lateral):
		if pilot.slide<=0.: Audio.play_once(&"wash")
		pilot.slide=.45
	elif touches(pad_at,pilot.lateral):
		bus.extend_burst(&"pad",.65)

func _select(s:float) -> void:
	if endless: _extend(s)
	if active and s<=active.end()+65.: return
	if active:
		carrier.clear()
		works.clear()
		if active.kind>=FALL: horizons.clear()
		convoy=0.
		active=null
		game.road.asphalt.set_shader_parameter("tide",Vector4.ZERO)
		game.road.asphalt.set_shader_parameter("delivery",Vector4.ZERO)
	while not schedule.is_empty() and schedule[0].end()+65.<s: schedule.pop_front()
	if schedule.is_empty() or schedule[0].start-s>WARNING: return
	active=schedule[0]
	tide_lane=-1
	lanes=Vector2.ZERO
	phase=active.phase
	ride=0.
	charge_time=0.
	tone_wait=0.
	accent=GOLD if active.kind==DROP else AQUA
	if active.kind==DROP: carrier.begin(active)
	if active.kind>=FALL: horizons.begin(active)
	elif active.kind>=BRIDGE: works.begin(active)

# The shader, contact check and steering all follow the same two curves.
func streams(u:float,advance:=0.) -> Vector2:
	var scale:=1. if absf(active.bias)<3. else .58
	var x:=active.bias+active.side*scale*2.52*sin(u*TAU-phase-advance)
	var split:=3.34*scale*Track.window(u,.13,.38,.60,.86)
	return Vector2(x-split,x+split)

# Measure a target in road coordinates. INF leaves the normal steering,
# grip and drift forces entirely in charge, including on the first manual tick.
func guide(s:float,step:float,dt:float,hands_free:bool) -> float:
	var p=game.pilot
	var velocity:=INF
	if hands_free and step>0. and p.dash<=0. and p.rail_lock<=0. and not game.arcade.destroyed:
		velocity=_strip_velocity(s,p.lateral,step/dt,dt)
	following=is_finite(velocity)
	if not following: tide_lane=-1
	return velocity

func _follow(target:float,margin:float,dt:float) -> float:
	var p=game.pilot
	var limit:float=p.MAX_LATERAL*1.35*smoothstep(0.,36.,game.speed)
	var desired:=clampf((target-p.lateral)/GUIDE_LEAD,-limit,limit)
	# Catch a ship still sliding out after steering is released at the edge.
	# Retain the regular suspension response everywhere inside the stripe.
	var carry:=exp(-19.*dt)*smoothstep(0.,.58,margin)
	return lerpf(desired,p.velocity,carry)

func _strip_velocity(s:float,x:float,pace:float,dt:float) -> float:
	var p=game.pilot
	var deck=game.flight
	# Reserve the lane as soon as the nose crosses its entrance this tick.
	# Traffic uses the same swept hull and resolves before the next tick.
	var reach:float=pace*dt+game.traffic.BODY_S
	# The gold shortcut rides on a physical support above the road.
	if deck.express and p.supported and s+reach>=deck.entry+deck.START and s<deck.entry+deck.EXIT:
		return _follow(deck.lane,deck.HALF_WIDTH-absf(x-deck.lane),dt)
	if p.air>0. or p.rise!=0. or p.deck>0. or p.supported: return INF
	if not pads.is_empty():
		var pad:=_near(pads,s)
		if touches(pad,x,reach): return _follow(pad.z,pad.w-absf(x-pad.z),dt)
	if not active or s+reach<active.start or s>=active.end(): return INF
	if active.kind in [BRIDGE,TITAN]:
		var stripe:=active.side*Track.WING
		var margin:=3.55-absf(x-stripe)
		return _follow(stripe,margin,dt) if margin>0. else INF
	if active.kind!=TIDE: return INF
	var u:=maxf(0.,s-active.start)/active.length
	var here:=streams(u)
	# Choose once on entry. Releasing the wheel after steering onto the
	# other branch chooses again. Never aim for the gap between the lanes.
	if tide_lane<0: tide_lane=0 if x<(here.x+here.y)*.5 else 1
	var room:=RADIUS-absf(x-here[tide_lane])
	if room<=0.: return INF
	# Anticipate both forward travel and the moving wave. Stop the lookahead
	# at the exit so the ship leaves along the road instead of swinging out.
	return _follow(guide_ahead(s,pace,GUIDE_LEAD),room,dt)

# Traffic needs the same moving branch at the time the two hulls meet.
func guide_ahead(s:float,pace:float,seconds:float) -> float:
	if tide_lane<0 or not active or active.kind!=TIDE: return game.pilot.lateral
	var lead:=clampf((active.end()-s)/maxf(1.,pace),0.,seconds)
	var wave:=TIDE_RATE*lead*minf(1.,pace/game.BASE_SPEED)
	return streams((s+pace*lead-active.start)/active.length,wave)[tide_lane]

func _ride(s:float,dt:float) -> void:
	var u:=(s-active.start)/active.length
	phase+=dt*TIDE_RATE
	lanes=streams(u)
	var p=game.pilot
	var dx:=minf(absf(p.lateral-lanes.x),absf(p.lateral-lanes.y))
	matching=dt>0. and u>=0. and u<1. and dx<RADIUS and p.air<.28 and p.deck==0. and not game.arcade.destroyed
	if matching:
		var bus=game.arcade
		ride+=dt
		charge_time+=dt
		bus.energy=minf(100.,bus.energy+dt*25.)
		if charge_time>=.42:
			charge_time-=.42
			bus.reward(&"tide",s,p.lateral)
		# The scripted driver uses its own line and coasts through turns
		# to keep the recorded radio exchanges in sync.
		if not game.demo or (absf(game.road.course.curvature(s))<.00005 and absf(game.road.course.curvature(s+38.))<.00005):
			bus.extend_burst(&"tide",.18)
		if tone_wait<=0.:
			Audio.play_once(&"resonate",-8.)
			tone_wait=.9
	else: charge_time=maxf(0.,charge_time-dt*.75)
	if s>active.start-145. and u<1.:
		hint="光潮  ·  贴线冲刺" if not matching else "光潮  ·  冲刺回能"
	var mat:ShaderMaterial=game.road.asphalt
	mat.set_shader_parameter("tide",Vector4(active.start-s,active.length,active.side,phase))
	mat.set_shader_parameter("current_path",Vector4(active.bias,1. if absf(active.bias)<3. else .58,RADIUS,strength))

func step(old:float,s:float,dt:float) -> void:
	hint=""
	matching=false
	tone_wait=maxf(0.,tone_wait-dt)
	_select(s)
	if active:
		var d:=s-active.start
		match active.kind:
			FALL,MIRROR,RALLY,PLAZA,CLOUDS,OMEN:
				horizons.step(self,active,old,s,dt)
			BRIDGE,PULSE,TITAN,GRID:
				works.step(self,active,old,s,dt)
			TIDE: _ride(s,minf(dt,maxf(0.,s-old)/game.BASE_SPEED))
			DROP:
				matching=carrier.fly(game,active,old,s,dt)
				if d> -clampf(game.speed*1.95,255.,WARNING) and d<active.length:
					if d< -65.:
						hint="◀  左侧投送  ·  对准金线" if carrier.lane<0. else "右侧投送  ·  对准金线  ▶"
						if carrier.lane==0.: hint="正中投送  ·  对准金线"
					else: hint="飞艇投送  ·  沿金线接取"
			PACK:
				convoy=Track.window(d,-118.,68.,active.length-130.,active.length)
				if d> -96. and tone_wait<=0.:
					Audio.play_once(&"overflight",-9.)
					tone_wait=30.
				if convoy>.35 and game.traffic.can_suggest_draft(s,game.speed): hint="追光车队  ·  跟车借尾流"
				matching=convoy>.35 and game.traffic.drafting
	strength=move_toward(strength,1. if matching else 0.,dt*(8. if matching else 4.5))
