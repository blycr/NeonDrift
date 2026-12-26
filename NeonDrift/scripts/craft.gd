extends Node3D
const Geo = preload("res://scripts/geometry.gd")
const Track = preload("res://scripts/track.gd")
const Interceptor = preload("res://scripts/interceptor.gd")
const MAX_LATERAL := 13.5
const AIR_STEER := 10.5
const LAND_SETTLE := .36
const LAND_BLEND := .42
const LAND_CORNER_MAX := 1.5
const RELEASE_BLEND := .24
const AIR_MARGIN := 2.05
var shell := Node3D.new()
var coat := Interceptor.finish()
var heat:=Geo.paint(preload("res://shaders/heat.gdshader"))
var jet := Geo.paint(preload("res://shaders/wake.gdshader"))
var ions := Geo.paint(preload("res://shaders/ions.gdshader"))
var ribbons: MeshInstance3D
var velocity := 0.0
var lateral := 0.0
var power := 0.0
var roll_direction := 1.0
var debris := MultiMesh.new()
var cinders:=Geo.paint(preload("res://shaders/impact_spark.gdshader"))
var impact_style:=&""
var fragments := PackedVector3Array()
@onready var sweep: ShapeCast3D = $HullSweep

func _ready() -> void:
	shell.name = "Interceptor"
	add_child(shell)
	Geo.place(shell,"Monocoque",Interceptor.build(coat))
	var trails := Geo.new()
	var vapour := Geo.new()
	for i in [-1,0,1]:
		var center := Vector3(i*1.215,.024,2.412)
		for layer in 4:
			var surface:=vapour if layer==2 else trails
			var scale_xy := [.48,.74,.96,.235]
			var radius := Vector3(.386,.173 if i==0 else .239,0)*float(scale_xy[layer])
			for j in 24:
				var a := TAU*j/24.
				var b := TAU*(j+1)/24.
				var p := Vector3(cos(a),sin(a),0)*radius
				var q := Vector3(cos(b),sin(b),0)*radius
				for k in 16:
					var u := k/16.
					var w := (k+1)/16.
					var start := center+Vector3.BACK*u
					var end := center+Vector3.BACK*w
					var tag := Color(layer/3.,float(i+1)*.5,0.)
					var f := j/24.
					var g := (j+1)/24.
					surface.triangle(start+p,start+q,end+q,tag,0,Vector2(f,u),Vector2(g,u),Vector2(g,w))
					surface.triangle(start+p,end+q,end+p,tag,0,Vector2(f,u),Vector2(g,w),Vector2(f,w))
	ribbons = Geo.place(shell,"IonWake",trails.mesh(jet))
	ribbons.extra_cull_margin = 6.
	heat.render_priority=-3
	Geo.place(ribbons,"HeatSheath",vapour.mesh(heat)).extra_cull_margin=6.
	var rng := RandomNumberGenerator.new()
	rng.seed = 1903
	var spray := Geo.new()
	for i in 84:
		var side := -1. if i%2 else 1.
		var tint := Color(rng.randf(),rng.randf(),rng.randf())
		var p := Vector3(side*(1.22+tint.g*.35),tint.b*.28-.14,2.39)
		var w := Vector3.RIGHT*rng.randf_range(.006,.016)
		var length := Vector3.BACK*rng.randf_range(.06,.33)
		spray.quad(p-w,p+w,p+length+w,p+length-w,tint)
	Geo.place(ribbons,"IonSpray",spray.mesh(ions)).extra_cull_margin = 5.
	var sliver := Geo.new()
	for width:Vector3 in [Vector3.RIGHT*.021,Vector3.UP*.021]:
		var tip:=Vector3.FORWARD*.25
		sliver.quad(tip-width,tip+width,-tip+width,-tip-width,Color.WHITE)
	debris.transform_format = MultiMesh.TRANSFORM_3D
	debris.mesh = sliver.mesh(cinders)
	debris.instance_count = 156
	debris.visible_instance_count = 0
	for i in debris.instance_count:
		fragments.append(Vector3(rng.randf_range(-15,15),rng.randf_range(-4,15),rng.randf_range(-6,18)))
	var sparks := MultiMeshInstance3D.new()
	sparks.name = "ImpactShards"
	sparks.multimesh = debris
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sparks)

var air := 0.
var rise := 0.
var dive := false
const WAVE_LIFE := .32
const WAVE_RADIUS := 10.
var wave := 0.
var wave_center := Vector2.ZERO
var wave_upper := false
var dash := 0.
var side := 1.
var cooldown := 0.
# The signed slip angle follows the road. Grip blends separately so a
# last bit of visible tail motion cannot keep pulling the ship sideways.
var drift_turn := 0.
var drift_rate := 0.
var drift_grip := 0.
var jet_arc := 0.
var bank_glow := 0.
var support_height := 0.
var supported := false
var air_drift := 0.
var release_blend := 0.
var slide := 0.
var apex := 0.
var deck := 0.
var upper := false
var launch_lock := 0.
var landing := 0.
var landing_corner := 0.
var shards := 0.
var thrown := Vector3.ZERO
const DRIFT_TIMES := [.17,.45,.83]
const DRIFT_MIN_TURN := .125
const DRIFT_GRACE := .52
const DRIFT_COLORS := [Color("27dfff"),Color("ad67ff"),Color("ffb523")]
var bank_time:=0.
var bank_direction:=0.
var bank_level:=0
var grace:=0.
var launch_tier:=0
var launch_time:=0.
var release:=0
var sonic_wave:=0.
var supersonic:=false
var sonic_ready:=true

const LAUNCH_DURATION:=[0.,.38,.59,.84]

func launch_envelope() -> float:
	if launch_time<=0.: return 0.
	var age:float=LAUNCH_DURATION[launch_tier]-launch_time
	return (.31+.23*launch_tier)*smoothstep(0.,.112,age)*(1.-smoothstep(.12,.38,age))

func launch_burst() -> float:
	if launch_time<=0.: return 0.
	var age:float=LAUNCH_DURATION[launch_tier]-launch_time
	return (.4+.19*launch_tier)*smoothstep(0.,.115,age)*smoothstep(0.,.27,launch_time)

func cancel_bank() -> void:
	bank_time=0.
	bank_direction=0.
	bank_level=0
	grace=0.

func auto_drift(axis:float,turn:float,speed:float,braking:bool) -> bool:
	if braking or speed<32. or dash>0. or rail_lock>.26:
		cancel_bank()
		return false
	# Once turned in, let the pilot straighten the stick or countersteer.
	# Each arc pays out once, including a direct change into an opposite bend.
	if bank_direction!=0.: return bank_direction*turn>=DRIFT_MIN_TURN
	return speed>=42. and absf(turn)>=.18 and axis*signf(turn)>.25

func update_bank(held:bool,axis:float,turn:float,speed:float,dt:float,limit:=Track.LIMIT,origin_x:=0.) -> void:
	release=0
	launch_time=maxf(0.,launch_time-dt)
	sonic_wave=maxf(0.,sonic_wave-dt)
	if dash>0. or rail_lock>.26 or speed<32.:
		cancel_bank()
		return
	if air>0. or rise!=0.:
		if not held: cancel_bank()
		return
	if not held:
		if bank_level>0 and grace>0.:
			release=bank_level
			launch_tier=release
			launch_time=LAUNCH_DURATION[release]
			spring_speed=-2.-release*.85
			Audio.play_once(&"slingshot",float(release)-2.)
		cancel_bank()
		return
	if absf(turn)<DRIFT_MIN_TURN or absf(lateral-origin_x)>=limit-.05:
		grace-=dt
		if grace<=0.: cancel_bank()
		return
	grace=DRIFT_GRACE
	bank_direction=signf(turn)
	# Count a short pre-hold only on a valid corner touchdown. At high
	# speed a short arc can otherwise end before the first charge.
	bank_time+=air_drift*.85
	var apex_factor:=1.+.8*smoothstep(limit-5.,limit-1.45,signf(turn)*(lateral-origin_x))
	if axis*turn<0.: apex_factor*=.75
	bank_time=minf(DRIFT_TIMES[2],bank_time+dt*apex_factor)
	if bank_level<3 and bank_time>=DRIFT_TIMES[bank_level]:
		bank_level+=1

func drift_charge() -> float:
	# Keep earned charge through the exit window, but only sound actual road contact.
	if air>0. or rise!=0. or grace<DRIFT_GRACE: return 0.
	return bank_time/DRIFT_TIMES[2]

# Signal the end of the current arc before the short release grace starts.
func exit_cue(course:Track,s:float,speed:float) -> bool:
	if bank_level==0 or grace<=0. or air>0. or rise!=0.: return false
	return bank_direction*course.turn_at(s+speed*.27/course.metric(s,lateral),lateral)<Track.MAX_CURVATURE*.16

func update_sonic(manual:bool,speed:float) -> void:
	supersonic=manual and speed>=750./3.6
	if speed<690./3.6: sonic_ready=true
	if supersonic and sonic_ready:
		sonic_ready=false
		sonic_wave=.36
		Audio.play_once(&"sonic_boom",3.)
var compression := 0.
var spring_speed := 0.
var kick := 0.
var shove := 0.
var lateral_load := 0.
var rail_lock := 0.
var rail_contact := 0.
var cleared_jump:=false
var touchdown:=false
var graze_age:=0.
var graze_side:=0.
var contact_age := 0.
var contact_side := 0.

func strike(direction:float, severity:float) -> void:
	cleared_jump=false
	air_drift=0.
	cancel_bank()
	launch_time=0.
	release_blend=0.
	sonic_wave=0.
	supersonic=false
	kick = severity
	shove = direction*severity
	spring_speed = -5.*severity
	contact_side = -direction
	contact_age = .24
	velocity = velocity*.18+direction*(5.+severity*6.)

func settle(dt:float) -> void:
	# Exact damped spring response, independent of partial steps after hitstop.
	var sn := sin(18.*dt)
	var cs := cos(18.*dt)
	var decay := exp(-10.*dt)
	var next := decay*(compression*cs+(spring_speed+10.*compression)*sn/18.)
	spring_speed = decay*(spring_speed*cs-(10.*spring_speed+424.*compression)*sn/18.)
	compression = next
	kick *= exp(-7.*dt)
	shove *= exp(-6.*dt)
	contact_age = maxf(0.,contact_age-dt)
	rail_lock = maxf(0.,rail_lock-dt)

func burst(x:float, direction:float, style:StringName) -> void:
	shards = .48
	impact_style=style
	thrown = Vector3(x-lateral,1.,direction)

func anchor_slam(s:float) -> void:
	wave_center=Vector2(lateral,s)
	wave_upper=upper

func jump() -> void:
	# Only the truck's physical ramp can launch a free arc.
	if air<=0. and launch_lock<=0.:
		slide = 0.
		rise = 15.
		launch_lock = .35

func _drift_response(dt:float,axis:float,turn:float,speed:float,held:bool,course:Track,s:float) -> void:
	var active:=held and air<=0. and rise==0. and dash<=0. and speed>=32. and absf(turn)>.01
	var direction:=signf(turn) if active else 0.
	var pace:=smoothstep(42.,196.,speed)
	var target:=0.
	if active:
		# Sample the chosen lane in travel time, including banked branches.
		# An approaching reverse bend helps unwind, but cannot turn us early.
		var bend:=absf(turn)
		if course:
			var step:=speed/course.metric(s,lateral)
			var near:=course.turn_at(s+step*.12,lateral)/Track.MAX_CURVATURE
			var far:=course.turn_at(s+step*.28,lateral)/Track.MAX_CURVATURE
			bend=maxf(0.,direction*(turn*.38+near*.37+far*.25))
		# Soft saturation leaves headroom for the tightest rain-city turns.
		var load:=bend*lerpf(.73,1.14,pace)
		var input_gain:=.94+.06*maxf(0.,axis*direction)-.23*maxf(0.,-axis*direction)
		target=direction*input_gain*load/sqrt(.43+load*load)
	var grip_time:=lerpf(.145,.092,pace) if active else .19
	drift_grip=move_toward(drift_grip,direction,dt/grip_time)
	# Exact critically damped spring. Keep angular velocity across the apex,
	# countersteer and S bends instead of restarting an ease at each sample.
	var rate:=lerpf(14.,19.,pace) if absf(target)>absf(drift_turn) else lerpf(11.,15.,pace)
	var offset:=drift_turn-target
	var impulse:=drift_rate+rate*offset
	var decay:=exp(-rate*dt)
	drift_turn=target+(offset+impulse*dt)*decay
	drift_rate=(drift_rate-rate*impulse*dt)*decay
	if not active and absf(drift_turn)<.001 and absf(drift_rate)<.015:
		drift_turn=0.
		drift_rate=0.

func maneuver(dt:float, axis:float, turn:float, speed:float, drift:bool, shift:bool, _pulse:bool, bus, s:float, limit:=Track.LIMIT, origin_x:=0., course:Track=null) -> void:
	touchdown=false
	settle(dt)
	dash = maxf(0.,dash-dt)
	cooldown = maxf(0.,cooldown-dt)
	wave = maxf(0.,wave-dt)
	launch_lock = maxf(0.,launch_lock-dt)
	if landing>0.:
		landing=maxf(0.,landing-dt)
		landing_corner=maxf(0.,landing_corner-dt)
		# If we settle into an arc, wait for its exit before restoring the
		# full speed-squared load. Once clear, later bends cannot renew it.
		if landing<=LAND_BLEND and landing_corner>0.:
			if absf(turn)>.18: landing=LAND_BLEND
			else: landing_corner=0.
	slide = maxf(0.,slide-dt)
	# Hold the chosen side for the impulse, even if the player countersteers.
	if dash<=0. and absf(axis)>.2: side = signf(axis)
	if shift and cooldown<=0. and bus.energy>=10.:
		bus.energy -= 10.
		dash = .2
		cooldown = .43
		Audio.play_once(&"approach")
	# Carry the hull along a fixed height profile over mandatory crossings.
	if support_height>0. and (supported or air<=support_height):
		supported=true
		air=support_height
		rise=0.
		slide=0.
		air_drift=minf(.14,air_drift+dt) if drift else 0.
	elif rise!=0. or air>0. or supported:
		air_drift=minf(.14,air_drift+dt) if drift and dash<=0. else 0.
		if supported:
			supported=false
			rise=-11.
			air=0.
		air = maxf(0.,air+rise*dt-15.*dt*dt)
		rise -= 30.*dt
		if air<=.0001:
			spring_speed = maxf(-9.,rise*(.39 if dive else .29))
			air = 0.
			rise = 0.
			landing = LAND_SETTLE+LAND_BLEND
			landing_corner = LAND_CORNER_MAX
			velocity *= .38
			if cleared_jump and absf(lateral-origin_x)<limit-.25:
				bus.build_flow(18. if dive else 12.,s,lateral)
				touchdown=true
				kick=maxf(kick,.52)
				spring_speed=minf(spring_speed,-6.2)
				bus.extend_burst(&"landing",.88)
				Audio.play_once(&"slingshot",-6.)
			cleared_jump=false
			if dive:
				wave = WAVE_LIFE
				anchor_slam(s)
				bus.reward(&"slam",s,lateral)
			dive = false
	update_bank(drift,axis,turn,speed,dt,limit,origin_x)
	if air==0.: air_drift=0.
	release_blend=maxf(0.,release_blend-dt)
	if release>0: release_blend=RELEASE_BLEND
	if air>0. or drift: release_blend=0.
	_drift_response(dt,axis,turn,speed,drift,course,s)
	if drift_turn*signf(turn)>.38 and (lateral-origin_x)*signf(turn)>limit-(Track.LIMIT-5.75) and speed>65.:
		apex += dt
		if apex>=.26:
			apex -= .26
			bus.reward(&"apex",s,lateral)
	else: apex = 0.

# Steering and revving at rest move the suspended shell, never the hull sweep.
# Latch short presses so a complete tap between ticks still rocks the craft.
var idle_bank:=0.
var idle_rev:=0.
var bank_tap:=0.
var rev_tap:=0.

func reset_idle() -> void:
	idle_bank=0.
	idle_rev=0.
	bank_tap=0.
	rev_tap=0.

func idle_press(event:InputEvent) -> void:
	if event.is_action_pressed("left_bank"): bank_tap=-.10
	if event.is_action_pressed("right_bank"): bank_tap=.10
	if event.is_action_pressed("thrust"): rev_tap=.13

func idle_controls(axis:float,rev:bool,dt:float) -> void:
	# The first impulse is stronger than a sustained, unloaded engine.
	if axis==0. and bank_tap!=0.: axis=signf(bank_tap)
	var burn:=1. if rev_tap>0. else (.48 if rev else 0.)
	idle_bank=move_toward(idle_bank,axis,dt*12.)
	idle_rev=move_toward(idle_rev,burn,dt*(16. if burn>idle_rev else 4.8))
	bank_tap=move_toward(bank_tap,0.,dt)
	rev_tap=maxf(0.,rev_tap-dt)

func reset() -> void:
	reset_idle()
	touchdown=false
	support_height=0.
	supported=false
	cleared_jump=false
	air_drift=0.
	cancel_bank()
	launch_time=0.
	launch_tier=0
	release=0
	supersonic=false
	sonic_ready=true
	sonic_wave=0.
	compression = 0.
	spring_speed = 0.
	kick = 0.
	shove = 0.
	lateral_load = 0.
	rail_lock = 0.
	rail_contact = 0.
	contact_age = 0.
	graze_age=0.
	air = 0.
	rise = 0.
	dive = false
	wave = 0.
	wave_center=Vector2.ZERO
	wave_upper=false
	dash = 0.
	side = 1.
	cooldown = 0.
	drift_turn = 0.
	drift_rate = 0.
	drift_grip = 0.
	jet_arc = 0.
	bank_glow = 0.
	release_blend = 0.
	slide = 0.
	apex = 0.
	deck = 0.
	upper = false
	launch_lock = 0.
	landing = 0.
	landing_corner = 0.
	shards = 0.
	impact_style=&""
	velocity = 0.0
	lateral = 0.0
	transform = Transform3D.IDENTITY
	debris.visible_instance_count = 0
	ribbons.visible = true
	shell.rotation = Vector3.ZERO
	coat.set_shader_parameter("impact",0.)
	animate(0.,0.,0.,0.)

# Sweep the full hull through relative motion against the existing road,
# before advancing the floating origin. Includes glancing lateral impacts.
func drive(axis: float, travel: float, dt: float, course: Track, station: float, boost := 0., guide_velocity:=INF, pierce:=false) -> float:
	var turn := course.turn_at(station,lateral)/Track.MAX_CURVATURE
	var limit:=course.half_width(station)-Track.HULL_MARGIN
	var fan:=course.fan(station)
	# Lateral coordinates already follow the ribbon. Carry the chosen line in
	# flight, then ease the outward ground load back in after the skids settle.
	var flying:=air>0. or rise!=0.
	var ground:=0. if flying else 1.-smoothstep(0.,LAND_BLEND,landing)
	var force := -turn*pow(minf(2.,travel/maxf(dt,.0001)/110.),2.)*10.
	# The lateral integrator tracks a target velocity. An uncapped quadratic
	# term used to command 60+ m/s against 11.5 m/s of full stick authority.
	# Retain weight at turn-in, but allow a deliberate correction at full boost.
	if absf(force)>8.:
		force=signf(force)*(8.+4.5*(1.-exp(-(absf(force)-8.)/12.)))
	if axis*force<0.: force*=1.-.48*absf(axis)
	force*=1.-smoothstep(0.,RELEASE_BLEND,release_blend)
	force=0. if flying else lerpf(clampf(force,-1.6,1.6),force,ground)
	var previous_velocity := velocity
	var grip := (12. if absf(axis)<.05 else 9.8)-boost
	var steering:=MAX_LATERAL*(1.-boost*.15)
	if station<course.fork:
		steering+=course.interchange(station)*lerpf(3.,13.,smoothstep(118.,252.,travel/maxf(dt,.0001)))
	if flying:
		grip=16.
		steering=AIR_STEER
		velocity=clampf(velocity,-AIR_STEER,AIR_STEER)
	# Grip returns with the receding spray rather than snapping back in one tick.
	if slide>0.:
		var slip:=smoothstep(.0,.32,slide)
		# Landing in the outer part of a puddle must leave enough authority
		# to countersteer. The wet line itself still has reduced grip.
		if landing>0. and axis*lateral<0.:
			slip*=lerpf(1.,ground,smoothstep(Track.WIDTH,limit-AIR_MARGIN,absf(lateral)))
		grip*=lerpf(1.,.48,slip)
	var grip_mix:=0. if flying or dash>0. else smoothstep(0.,1.,absf(drift_grip))
	if grip_mix>0.:
		# Blend the same three forces on entry and on return to the road.
		var branch:=course.overhead(station)
		var half:=Track.LIMIT if branch else limit
		var line:=lateral-course.branch(station,lateral)*Track.WING if branch else lateral
		var direction:=signf(drift_grip)
		var inside:=smoothstep(half-5.6,half-1.1,direction*line)
		force=lerpf(force,drift_turn*lerpf(1.72,.04,inside),grip_mix)
		if axis*direction>0.: steering*=lerpf(1.,lerpf(.86,.32,inside),grip_mix)
		var catch:=maxf(smoothstep(.0,.38,landing),smoothstep(1.,9.,-velocity*direction))
		grip=lerpf(grip,lerpf(maxf(grip*.93,9.1),17.,catch),grip_mix)
	if dash>.075:
		velocity = side*31.
	else:
		if dash>.05: velocity *= .35
		# At top speed leave enough steering authority to pick either bridge.
		var open_floor:=fan*(1.-Track.window(station,Track.SPLIT-90.,Track.SPLIT,Track.JOIN,Track.JOIN+60.))
		steering+=open_floor*lerpf(3.,11.,smoothstep(120.,250.,travel/maxf(dt,.0001)))
		if course.district(station) and station>=Track.Skyway.OPEN and station<Track.Skyway.FORK:
			steering+=12.*smoothstep(120.,250.,travel/maxf(dt,.0001))*Track.window(station,38200.,38310.,38440.,38550.)
		# A strip steers through the same velocity, bounds and collision sweep.
		if is_finite(guide_velocity):
			velocity=guide_velocity
		else:
			velocity = lerpf(velocity,axis*steering+force,1.-exp(-grip*dt))
	# Brake only the outward component near the shoulder. Steering inward
	# remains immediate. Apply before the sweep so contacts stay physical.
	var at:=station+travel
	var bounds:=course.bounds(at,lateral)
	if grip_mix>0.:
		# Fade only the sideways approach to a rail. Countersteer stays immediate.
		var space:=bounds.y-lateral if velocity>0. else lateral-bounds.x
		var cap:=maxf(0.,space-.5)*6.5
		velocity=lerpf(velocity,clampf(velocity,-cap,cap),grip_mix)
	if travel<=.00001: velocity=0.
	if ground<1. and not upper:
		var pad:=AIR_MARGIN*(1.-ground)
		velocity=clampf(velocity,minf(6.,(bounds.x+pad-lateral)*9.),maxf(-6.,(bounds.y-pad-lateral)*9.))
	# Follow a contracting shoulder only in its outer band. No artificial
	# steering on entry, no penalty or sudden recentering at the exit.
	var narrowing:=minf(0.,course.half_width(at)-course.half_width(station))
	var band:=0. if station>=Track.JOIN and station<Track.THROAT or course.harbour(station)>0. and station>=Track.Skyway.JOIN else .55
	if course.interchange(station)>0. and station>=course.merge: band=0.
	var carry:=signf(lateral)*narrowing*smoothstep(limit*band,limit,absf(lateral))
	var dx := clampf(lateral+velocity*dt+carry,bounds.x,bounds.y)-lateral
	if absf(dx)<.0001 and (lateral<=bounds.x+.0001 or lateral>=bounds.y-.0001):
		velocity = 0.
	var load := clampf((velocity-previous_velocity)/maxf(.00001,dt)/125.,-1.,1.)
	lateral_load = lerpf(lateral_load,load,1.-exp(-16.*dt))
	var next := course.frame(station+travel,lateral+dx)
	var destination := next.origin+next.basis.y*(1.+deck+air)-course.frame(station).origin
	sweep.position.y = 1.
	sweep.target_position = sweep.to_local(destination)
	sweep.force_shapecast_update()
	# Keep the sweep for impact effects, but travel the full step on nitro.
	var fraction := sweep.get_closest_collision_safe_fraction() if sweep.is_colliding() and not pierce else 1.
	lateral += dx*fraction
	# A sustained brush is one contact until the hull actually clears the
	# shoulder. A timer alone used to kick the ship again every 0.42 seconds.
	var local_x:=lateral-course.branch(at,lateral)*Track.WING if course.overhead(at) else lateral
	if local_x*rail_contact<(Track.LIMIT if course.overhead(at) else limit)-1.25: rail_contact=0.
	var pose := course.frame(station+travel*fraction,lateral)
	transform = Transform3D(pose.basis,pose.origin-course.frame(station+travel*fraction).origin+pose.basis.y*(deck+air))
	return fraction

func animate(elapsed: float, dt: float, ratio: float, thrust: float, corner := 0., boost := 0., immune := 0.) -> void:
	var drift := clampf(velocity/MAX_LATERAL,-1.,1.)
	shards = maxf(0.,shards-dt)
	graze_age=maxf(0.,graze_age-dt)
	var tier := bank_level if bank_level>0 else (launch_tier if launch_time>0. else 0)
	bank_glow=lerpf(bank_glow,float(tier),1.-exp(-dt*16.))
	var slip:=smoothstep(0.,.74,absf(drift_turn))
	var spray_count:=roundi((24.+bank_glow*14.)*slip*smoothstep(0.,.8,bank_glow))
	var sparks := 110 if shards>0. else (64 if contact_age>0. else spray_count)
	if graze_age>0. and contact_age<=0. and shards<=0.: sparks=38
	var ink:=Vector3(1.75,.38,.042)
	if shards>0.:
		if impact_style==&"slam": ink=Vector3(.034,1.28,2.58)
		elif impact_style==&"ram": ink=Vector3(2.6,1.26,.12)
	if sparks>0:
		cinders.set_shader_parameter("ember",ink)
		cinders.set_shader_parameter("life",smoothstep(0.,.32,shards) if shards>0. else 1.)
	debris.visible_instance_count = sparks
	for i in sparks:
		var v := fragments[i]
		var t := .48-shards if shards>0. else fmod(elapsed+i*.047,.21)
		var p := shell.transform*Vector3(signf(drift_turn)*1.54,-.32,2.)
		if shards>0.:
			var flank:=1. if i%2 else -1.
			if impact_style==&"slam":
				var ray:=Vector3(cos(i*2.4),0.,sin(i*2.4))
				p=ray*(1.28+.056*absf(v.z))+Vector3.UP*.23
				v=ray*(9.+absf(v.x)) + Vector3(0.,2.+absf(v.y)*.62,13.)
			elif impact_style==&"ram":
				p=Vector3(flank*(.72+.036*absf(v.x)),.94,-2.)
				v=Vector3(flank*(7.+absf(v.x)),v.y*.64,26.+v.z)
			else:
				p=Vector3(thrown.x,.89,.05)
				v=Vector3(thrown.z*(11.+absf(v.x)),v.y,7.+v.z)
		elif contact_age>0.:
			t = .24-contact_age
			p = Vector3(contact_side*1.38,.87,-1.67+absf(contact_side)*1.9)
			v = Vector3(v.x*.36+contact_side*4.,v.y*.37,22.+v.z)
		elif graze_age>0.:
			t=.19-graze_age
			p=Vector3(graze_side*1.6,1.,.45)
			v=Vector3(v.x*.11+graze_side*2.,v.y*.17,v.z+23.)
		else: v = Vector3(v.x*.14,v.y*.27,14.+v.z)
		var size:=1.34 if shards>0. else .87
		debris.set_instance_transform(i,Transform3D(Basis.looking_at(v-Vector3.UP*22.*t).scaled(Vector3.ONE*size),p+v*t-Vector3.UP*11.*t*t))
	power = clampf(.16+ratio*.74+thrust*.31+.14*absf(idle_bank)+.54*idle_rev,0.,1.)
	boost=maxf(boost,idle_rev)
	var recoil := smoothstep(1.13,1.5,immune)
	coat.set_shader_parameter("impact",recoil*.17+smoothstep(.0,.17,immune)*(.032+.028*cos(immune*39.)))
	var pulse := sin(elapsed*43.)*.21+sin(elapsed*98.)*.25
	shell.position = Vector3(shove*.14,.994+compression+sin(elapsed*3.93)*.019-.046*absf(drift),kick*.46)
	shell.position+=Vector3(.16*idle_bank,.085*idle_rev,-.15*idle_rev)
	# Let the nose follow steering first, then let the tail swing out.
	# Ease the stick-induced lean as the road bank takes over.
	var lean:=clampf(-drift*.30-corner*.10-lateral_load*.14,-.48,.48)
	var pitch := clampf(rise*.012,-.26,.16)+.043+boost*.047+compression*.38-kick*.14
	var yaw:=-drift*lerpf(.17,.115,slip)-drift_turn*.51+shove*.24
	var roll:=lean*lerpf(1.,.68,slip)-drift_turn*.25-shove*.32
	var response:=Vector3(pitch+.042*idle_rev,yaw-.135*idle_bank,roll-.205*idle_bank)
	shell.rotation=shell.rotation.lerp(response,1.-exp(-lerpf(15.,11.,slip)*dt))
	# Corner is the signed curvature of this lane, normalized by MAX_CURVATURE.
	# Ease into the bend and soften the tightest turns, including on boost.
	var blend:=smoothstep(0.,1.,absf(drift_grip))
	var target_arc:=.73*corner/sqrt(.30+corner*corner)*blend
	jet_arc=lerpf(jet_arc,target_arc,1.-exp(-16.*dt))
	var wake:=Vector3((drift*.95+shell.rotation.y*1.45)*(1.-blend),
		jet_arc*cos(shell.rotation.z),-jet_arc*sin(shell.rotation.z))
	heat.set_shader_parameter("clock",elapsed)
	heat.set_shader_parameter("throttle",power+boost*.42)
	heat.set_shader_parameter("drift",wake)
	jet.set_shader_parameter("clock",elapsed)
	jet.set_shader_parameter("drift",wake)
	jet.set_shader_parameter("throttle",power+boost*.42)
	jet.set_shader_parameter("rudder",idle_bank)
	jet.set_shader_parameter("bank",bank_glow)
	jet.set_shader_parameter("mach",1. if supersonic else 0.)
	jet.set_shader_parameter("burst",boost)
	jet.set_shader_parameter("launch",launch_envelope())
	jet.set_shader_parameter("pulse",pulse)
	ions.set_shader_parameter("clock",elapsed)
	ions.set_shader_parameter("power",power+boost*1.8)
	ions.set_shader_parameter("drift",wake)
	coat.set_shader_parameter("throttle",power+boost*.8)
	coat.set_shader_parameter("pulse",pulse)

func impact(side: float) -> void:
	cinders.set_shader_parameter("ember",Vector3(2.2,.28,.02))
	cinders.set_shader_parameter("life",1.)
	roll_direction = -1.0 if side < 0.0 else 1.0
	ribbons.visible = false
	debris.visible_instance_count = debris.instance_count

func tumble(t: float) -> void:
	shell.rotation = Vector3(sin(t*PI)*.68,roll_direction*t*2.07,roll_direction*t*7.02)
	shell.position = Vector3(roll_direction*t*2.,1.+t*9.9-10.2*t*t,t*.55)
	coat.set_shader_parameter("impact",maxf(.0,.65-t*4.))
	coat.set_shader_parameter("throttle",maxf(.0,.8-t*2.))
	for i in fragments.size():
		var v := fragments[i]
		var p := Vector3(0,1.,-1.2)+v*t-Vector3.UP*11.*t*t
		var orient := Basis.looking_at(v-Vector3.UP*22.*t).scaled(Vector3.ONE*maxf(.01,1.-t)*(.36+.16*(i%6)))
		debris.set_instance_transform(i,Transform3D(orient,p))
