extends Node
## Invoke via -- --check=cycles|rendercycles|soak|stills|performance|inputs|graze|course|trace|fair|mechanics
## All artifacts go to the sibling Checks folder. No checks run in normal play.
const Track = preload("res://scripts/track.gd")
var mode: String
var max_pitch := 0.
var max_bank := 0.
var max_turn := 0.
var min_headroom := INF
var max_pose_error := 0.
var max_apex_error := 0.
var prev_distance := 0.
var prev_sector := -1
var tunnels := 0
var bridges := 0
var crests := 0
var sight_checks := 0
var right_turns := 0
var left_turns := 0
var prior_bend := 0.
var crossing := 0
const CROSSINGS := [154.,503.,1002.,1525.,2068.]
@onready var game = get_parent()
var frame := 0
var cycles := 0
var initial_runs := 0
var old_high := 0
var baseline := 0
var hits := 0
var last := 0
var timings := PackedFloat64Array()
var cpu_ms := PackedFloat64Array()
var gpu_ms := PackedFloat64Array()
var frame_rid: RID
var serial := -1
var nearest := INF
var changed := 0
var previous_x := 0.
var last_tier := -1
const STILLS := [44,58,71,85,104,236,246,252,255,284,396,402,407,412,432,457,475,501,514,529,533,539,543,548,555,649,1042,1111,1227,1249,1252,1254,1264,1272,1294,1451,1479,1698,1701,1705,1708,1712,1779,1784,1803,1859,2005,2386]
var still := 0
var damage_count := 0
var passes := {}
var boosts := {}
var wait_ticks := 0

func _event(kind: StringName, source: StringName, s: float, x: float, value: float) -> void:
	if kind==&"damage":
		damage_count += 1
	if kind==&"pass":
		passes[source] = passes.get(source,0)+1
	if kind==&"boost_start":
		boosts[source] = boosts.get(source,0)+1
	if (kind==&"damage" and mode!="cycles" and mode!="fair") or (mode in ["trace","stills"] and kind not in [&"spawn",&"combo"]):
		print("%.3fs %d | %s %s %.2f | at %.1f x %.2f | pilot %.1f x %.2f v %.1f" % [game.elapsed,frame+1,kind,source,value,s,x,game.distance,game.pilot.lateral,game.speed])

func _ready() -> void:
	game.crashed.connect(_on_crash)
	if mode in ["cycles","rendercycles","loop20"]:
		initial_runs = game.profile.runs
		old_high = game.profile.high
		game.start_run()
	elif mode in ["inputs","graze","mechanics","fair"]:
		game.start_run()
		game._launch()
		game.speed = game.BASE_SPEED
	game.arcade.event.connect(_event)
	if mode=="profile":
		frame_rid = get_viewport().get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(frame_rid,true)
		get_tree().physics_frame.connect(_physics_start)
		RenderingServer.frame_pre_draw.connect(_begin_render)
		RenderingServer.frame_post_draw.connect(_submitted)
	print("CHECK ",mode, " | ",get_window().size," | connected pads ",Input.get_connected_joypads().size())
	if mode == "stills":
		RenderingServer.frame_post_draw.connect(_capture)
	if mode == "rendercycles":
		RenderingServer.frame_post_draw.connect(_capture_wreck)

func _on_crash(at: float) -> void:
	hits += 1
	print("hit ",hits," at ",snappedf(at,.01)," m | speed ",snappedf(game.speed,.1)," | time scale ",Engine.time_scale)
	if game.demo or Engine.time_scale >= 1.0:
		_fail("unexpected crash or slow motion missing")

func _fail(message: String) -> void:
	push_error(message)
	get_tree().quit(1)

func _key(key: Key, pressed: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = key
	e.pressed = pressed
	Input.parse_input_event(e)

func _button(button: JoyButton, pressed: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	e.pressed = pressed
	Input.parse_input_event(e)

func _stick(axis: JoyAxis, value: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = value
	Input.parse_input_event(e)

func _physics_process(_delta: float) -> void:
	frame += 1
	if frame == 4:
		baseline = get_tree().get_node_count()
	if mode=="trace" and frame==3540:
		game.set_physics_process(false)
		Audio.finish_capture()
	if frame % (6000 if mode == "soak" else 600) == 0 and mode not in ["performance","profile"]:
		print("tick ",frame," | nodes ",get_tree().get_node_count()," | static bytes ",OS.get_static_memory_usage())
	match mode:
		"graze":
			_test_contacts()
		"mechanics":
			_mechanics()
		"fair":
			_fair()
		"course":
			if frame == 1:
				_check_large_distance()
		"cycles","rendercycles","loop20":
			_cycle()
		"inputs":
			match frame:
				1:
					_key(KEY_A,true)
					_key(KEY_W,true)
				37:
					print("A+W ",game.pilot.lateral," / ",game.speed)
					if game.pilot.lateral >= -4. or game.speed < 48.:
						_fail("keyboard")
					_key(KEY_A,false)
					_key(KEY_W,false)
					_key(KEY_D,true)
					_key(KEY_S,true)
				97:
					print("D+S ",game.pilot.lateral," / ",game.speed)
					if game.pilot.lateral < 3. or game.speed > 33.:
						_fail("brake or right steering")
					_key(KEY_D,false)
					_key(KEY_S,false)
					_stick(JOY_AXIS_LEFT_X,-.86)
					_stick(JOY_AXIS_TRIGGER_RIGHT,.95)
				165:
					print("stick/RT ",game.pilot.lateral," / ",game.speed)
					if game.pilot.lateral >= -2. or game.speed < 40.:
						_fail("analog")
					_stick(JOY_AXIS_LEFT_X,0.)
					_stick(JOY_AXIS_TRIGGER_RIGHT,0.)
					_stick(JOY_AXIS_TRIGGER_LEFT,1.)
				222:
					print("LT ",game.speed)
					if game.speed > 36.:
						_fail("LT")
					_isolate()
					_stick(JOY_AXIS_TRIGGER_LEFT,0.)
					_key(KEY_W,true)
					game.arcade.energy = 100.
					_key(KEY_SHIFT,true)
				231:
					if game.arcade.mode==&"manual" or game.arcade.energy<100.:
						_fail("Shift still bound")
					_key(KEY_SHIFT,false)
					_key(KEY_SPACE,true)
				233:
					_key(KEY_SPACE,false)
				250:
					if game.arcade.mode!=&"manual": _fail("Space tap")
				305:
					if game.arcade.mode==&"manual": _fail("boost timeout")
					_key(KEY_W,false)
					_stick(JOY_AXIS_TRIGGER_RIGHT,1.)
				310:
					_button(JOY_BUTTON_X,true)
					_stick(JOY_AXIS_LEFT_X,.99)
				313:
					_button(JOY_BUTTON_X,false)
				368:
					print("tap X | ",game.arcade.mode," | starts ",boosts," | speed ",game.speed," | x ",game.pilot.lateral)
					if game.arcade.mode!=&"manual" or game.speed<132. or game.pilot.lateral<6. or boosts.get(&"manual")!=2:
						_fail("boost or steer on pad")
						return
					print("PASS | synthetic keyboard + controller | Space X | v ",game.speed," | boosted x ",game.pilot.lateral)
					get_tree().quit()
		"soak":
			if frame==890 or frame==910: print("UI ",frame," ",game.ui.page)
			_check_course()
		"stills","performance","trace":
			if game.wait_for_beam:
				wait_ticks += 1
				if wait_ticks%60==1 and mode=="trace": print("waiting ",game.elapsed," at ",game.distance," speed ",game.speed)
			if last_tier != game.hud.tier:
				last_tier = game.hud.tier
				print("tier ",last_tier," at ",frame)

func _capture_wreck() -> void:
	if cycles>0 or still>2:
		return
	var ready_to_save: bool = (
		(still==0 and game.arcade.hits==3 and game.arcade.immunity<.44) or
		(still==1 and game.phase==game.Phase.CRASH and game.wreck_time>.23) or
		(still==2 and game.phase==game.Phase.RESULTS)
	)
	if ready_to_save:
		var path := ProjectSettings.globalize_path("res://../Checks/r4_wreck")+str(still)+".png"
		if get_viewport().get_texture().get_image().save_png(path)!=OK: _fail("wreck capture")
		still += 1

func _capture() -> void:
	if still < STILLS.size() and frame >= STILLS[still]:
		var path := ProjectSettings.globalize_path("res://../Checks/r4_")+str(STILLS[still])+".png"
		if get_viewport().get_texture().get_image().save_png(path) != OK:
			_fail("stills save failed")
		still += 1

var rebase_count := -1
var frame_report := PackedStringArray()
var peak_ms := 0.
var high_water := ""
var first_pipes := -1
var last_pipes := -1
var max_drive := 0
var max_nodes := 0
var max_draws := 0
var last_mem := 0
var first_tick := 0
var pre_draw := 0
var post_draw := 0

func _physics_start() -> void:
	if first_tick==0: first_tick = Time.get_ticks_usec()

func _begin_render() -> void:
	pre_draw = Time.get_ticks_usec()

func _submitted() -> void:
	post_draw = Time.get_ticks_usec()

func _sample(ms: float) -> void:
	var pipes := 0
	for k in range(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS,RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION+1):
		pipes += RenderingServer.get_rendering_info(k)
	var mem := OS.get_static_memory_usage()
	var nodes := get_tree().get_node_count()
	var draws := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var rebases: int = game.road.course.rebases
	if first_pipes<0:
		first_pipes = pipes
		last_pipes = pipes
		last_mem = mem
	max_drive = maxi(max_drive,game.drive_usec)
	max_nodes = maxi(max_nodes,nodes)
	max_draws = maxi(max_draws,draws)
	if ms>peak_ms or ms>20. or last_pipes!=pipes:
		var row := "frame %d s=%.1f wall=%.3f drive=%.3f cpu=%.3f gpu=%.3f rebase=%d pipes+=%d nodes=%d bytes+=%d draws=%d voices=%d"%[frame,game.distance,ms,game.drive_usec*.001,cpu_ms[-1],gpu_ms[-1],int(rebases!=rebase_count),pipes-last_pipes,nodes,mem-last_mem,draws,Audio.plays]
		# Partition wall time between consecutive process callbacks. The gap after
		# frame_post_draw includes presentation, the frame limiter and OS waits.
		var end := last+roundi(ms*1000.)
		var begin := first_tick if first_tick!=0 else end
		row += " | canvas/mesh/surface/draw/spec"
		for k in range(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS,RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION+1):
			row += "/"+str(RenderingServer.get_rendering_info(k))
		row += " | beforeDraw=%.3f render=%.3f interFrame=%.3f physicsToProcess=%.3f"%[(pre_draw-last)*.001,(post_draw-pre_draw)*.001,(begin-post_draw)*.001,(end-begin)*.001]
		if ms>peak_ms:
			peak_ms = ms
			high_water = row
		if ms>20. or last_pipes!=pipes: frame_report.append(row)
	rebase_count = rebases
	last_pipes = pipes
	last_mem = mem
	game.drive_usec = 0
	first_tick = 0

func _process(_dt: float) -> void:
	if mode not in ["performance","profile"] or frame < 180:
		return
	var now := Time.get_ticks_usec()
	if last > 0:
		timings.append((now-last)*.001)
		if mode=="profile":
			cpu_ms.append(RenderingServer.viewport_get_measured_render_time_cpu(frame_rid))
			gpu_ms.append(RenderingServer.viewport_get_measured_render_time_gpu(frame_rid))
			_sample(timings[-1])
		elif now-last>20000:
			print("slow frame ",frame," at ",game.distance," m | ",(now-last)*.001," ms")
	else:
		game.drive_usec = 0
		first_tick = 0
	last = now
	if frame >= 2700:
		var duration := 0.
		var over := 0
		for t in timings:
			duration += t
			if t > 20.:
				over += 1
		timings.sort()
		var n := timings.size()
		if mode=="profile":
			for row in frame_report: print(row)
			print("WORST ",high_water)
			print("PROFILE | drive max ",max_drive*.001," ms | pipelines ",first_pipes," -> ",last_pipes," | max draws ",max_draws," | max nodes ",max_nodes," | orphans ",Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
			cpu_ms.sort()
			gpu_ms.sort()
			print("VIEWPORT | render CPU ms P50/P99/max ",cpu_ms[n/2],"/",cpu_ms[int(n*.99)],"/",cpu_ms[-1],
				" | GPU ms P50/P99/max ",gpu_ms[n/2],"/",gpu_ms[int(n*.99)],"/",gpu_ms[-1])
		print("REALTIME | ",n," frames / ",duration," ms | avg fps ",n*1000./duration,
			" | p50 ",timings[n/2]," | p95 ",timings[int(n*.95)]," | p99 ",timings[int(n*.99)],
			" | max ",timings[-1]," | >20ms ",over," | draw calls ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			" | nodes ",get_tree().get_node_count()," | passed ",game.traffic.passed)
		get_tree().quit()

func _isolate() -> void:
	var d = game.traffic
	d.last = INF
	d.prev_s = game.distance
	d.prev_x = game.pilot.lateral
	for actor in d.actors:
		d._retire(actor)
	for item in d.items:
		item.active = false
		item.mesh.visible = false

func _arm(kind: StringName, station: float, x: float) -> void:
	var d = game.traffic
	var e = d.actors[0]
	d._place(e,kind,station,x,false,8)
	e.lead = d.PREVIEW

func _cycle() -> void:
	var goal := 20 if mode=="loop20" else 10
	if frame>720*goal:
		_fail("restart timeout")
		return
	if frame>5 and get_tree().get_node_count()!=baseline:
		_fail("node count changed")
		return
	var state = game.arcade
	if game.phase==game.Phase.ATTRACT:
		if game.ui.page!=&"menu" or game.profile.runs!=initial_runs+cycles:
			_fail("results back")
			return
		_key(KEY_DOWN,true)
		_key(KEY_DOWN,false)
		_key(KEY_ENTER,true)
		_key(KEY_ENTER,false)
		return
	if game.phase==game.Phase.RESULTS:
		if mode=="rendercycles" and cycles==0 and still<3:
			return
		if Engine.time_scale!=1. or game.ui.page!=&"results" or state.hits!=4 or not state.destroyed or state.shields!=0:
			_fail("incorrect final crash state")
			return
		cycles += 1
		if game.profile.runs!=initial_runs+cycles or game.new_record!=(state.score>old_high) or game.profile.high!=maxi(old_high,state.score):
			_fail("record, tie or double save")
			return
		old_high = game.profile.high
		if mode=="loop20" and cycles%2:
			_button(JOY_BUTTON_B,true)
			_button(JOY_BUTTON_B,false)
		elif cycles%2:
			_key(KEY_R,true)
			_key(KEY_R,false)
		else:
			_button(JOY_BUTTON_A,true)
			_button(JOY_BUTTON_A,false)
	elif game.phase==game.Phase.RUNNING:
		if game.elapsed<.04:
			if game.pilot.debris.visible_instance_count!=0 or not game.pilot.ribbons.visible or game.new_record or game.distance>3. or state.shields!=3 or state.best or state.hits or state.energy or state.immunity or state.boost_seconds or state.destroyed or game.sector!=0:
				_fail("incomplete reset")
				return
			_isolate()
		if cycles==goal:
			if game.elapsed<.21: return
			var orphans := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
			if hits!=goal or damage_count!=goal*4 or orphans>0:
				_fail("incorrect restarts or orphan nodes")
				return
			print("PASS | ",cycles," restarts | ",hits," wrecks | ",damage_count," contacts | ",baseline," nodes | orphans ",orphans)
			get_tree().quit()
			return
		if state.shields+state.hits!=3 or state.hits>3:
			_fail("wrong shields")
			return
		if state.immunity==0. and not game.traffic.actors[0].active and game.elapsed>.06:
			_arm(&"wall",game.distance+11.,game.pilot.lateral)

func _test_contacts() -> void:
	# Sweep a real static body on bends, grades, inside the tunnel and on a bridge.
	var tick := (frame-1)%21
	if crossing == CROSSINGS.size()*2:
		if hits != CROSSINGS.size():
			_fail("wrong collision total")
			return
		print("PASS | 142 m/s | ",hits," glancing hits + ",hits," clear passes | sending Q")
		_key(KEY_Q,true)
		crossing += 1
		return
	if crossing > CROSSINGS.size()*2:
		if tick > 4:
			_fail("Q did not exit")
		return
	var station: float = CROSSINGS[crossing/2]
	if tick == 0:
		game._enter(game.Phase.RUNNING)
		game.reset_run()
		game.distance = station-12.
		game.elapsed = 41.
		game.speed = 142.
		game.arcade.shields = 0
		game.arcade.reward(&"gate",game.distance,0.)
		var road = game.road
		var x := 3.41 if crossing%2==0 else 2.99
		game.pilot.lateral = x
		_isolate()
		road.advance(game.distance,game.elapsed,x,1.)
		_arm(&"wall",station,0.)
		var pose: Transform3D = road.course.frame(game.distance,x)
		game.pilot.transform = Transform3D(pose.basis,pose.origin+road.position)
	if tick==20:
		if crossing%2 == 0:
			if game.phase != game.Phase.RUNNING or game.distance < station+8. or game.arcade.near_misses!=1:
				_fail("clear pass or near miss failed")
		elif game.phase == game.Phase.RUNNING or absf(game.distance-station)>3.5:
			_fail("missed glancing contact")
		else:
			print("s ",station," pitch ",game.road.center.basis.z.y," bank ",game.road.center.basis.x.y)
		crossing += 1

func _check_large_distance() -> void:
	var path := Track.new()
	path.reset(game.ROUTE_SEED)
	var initial := path.frame(502.5,8.4)
	path.advance(1000000.)
	var worst := 0.
	var max_y := 0.
	for i in 100:
		var s := 1000050.+i*50.
		var before := path.frame(s+19.,-8.4).origin-path.frame(s).origin
		var normal := path.frame(s).basis
		path.advance(s)
		var after := path.frame(s+19.,-8.4).origin-path.frame(s).origin
		worst = maxf(worst,before.distance_to(after))
		max_y = maxf(max_y,absf(path.anchor_y))
		if not normal.is_equal_approx(path.frame(s).basis) or worst > .0001:
			_fail("large-coordinate rebase discontinuity")
			return
	path.reset(game.ROUTE_SEED)
	if not path.frame(502.5,8.4).is_equal_approx(initial):
		_fail("seed mismatch")
		return
	print("PASS | reset repeatable | 100 rebases past 1000 km | max translation error (m) ",worst," | max elevation ",max_y)
	get_tree().quit()

func _check_course() -> void:
	var s: float = game.distance
	var path: Track = game.road.course
	var x: float = game.pilot.lateral
	var bend := path.curvature(s)
	var section := Track.feature(s)
	if s <= prev_distance or not game.pilot.global_transform.is_finite() or absf(x)>Track.LIMIT+.001:
		_fail("stuck or outside track")
		return
	if frame > 4 and get_tree().get_node_count()!=baseline:
		_fail("node count changed")
		return
	var pose := path.frame(s,x)
	var error: float = (pose.origin+game.road.position).distance_to(game.pilot.position)
	max_pose_error = maxf(max_pose_error,error)
	max_bank = maxf(max_bank,absf(asin(pose.basis.x.y)))
	max_pitch = maxf(max_pitch,absf(asin(pose.basis.z.y)))
	max_turn = maxf(max_turn,absf(bend))
	if max_turn>Track.MAX_CURVATURE+.00001 or max_pitch>Track.MAX_PITCH+.00001 or error>.0001 or not pose.basis.is_equal_approx(game.pilot.basis):
		_fail("pose or limits")
		return
	if bend>.001 and prior_bend<=.001:
		right_turns += 1
	if bend<-.001 and prior_bend>=-.001:
		left_turns += 1
	prior_bend = bend
	if section!=Track.feature(prev_distance):
		tunnels += int(section==Track.TUNNEL)
		bridges += int(section==Track.BRIDGE)
	var back: float = s-(9.61-game._ratio()*1.17)
	if Track.feature(back)==Track.TUNNEL:
		var local: Vector3 = path.frame(back).inverse()*(game.camera.position-game.road.position)
		var gap := minf(8.22,6.6+10.5-absf(local.x))-local.y
		min_headroom = minf(min_headroom,gap)
		if gap<.5 or absf(local.x)>10.2 or local.y<.3 or game.camera.near>.15:
			_fail("camera clearance")
			return
	var b = game.traffic.nearest(s)
	if b and serial!=b.serial:
		if absf(previous_x-x)>1.3:
			changed += 1
		previous_x = x
		serial = b.serial
		if not path.visible_approach(b.anchor,b.from_x):
			_fail("occluded obstacle at "+str(b.anchor))
			return
		sight_checks += 1
	if b and absf(s-b.anchor)<2.9:
		nearest = minf(nearest,absf(x-b.x)-b.half-1.23)
	if Track.crest_distance(prev_distance)<0. and Track.crest_distance(s)>=0.:
		crests += 1
		max_apex_error = maxf(max_apex_error,absf(x))
		if b and b.anchor-s<168.:
			_fail("obstacle in blind zone")
			return
	if game.sector!=prev_sector:
		if game.sector!=prev_sector+1:
			_fail("sector sequence")
			return
		prev_sector = game.sector
	prev_distance = s
	if frame==36000:
		if not OS.get_cmdline_args().has("--demo") and (game.ui.page!=&"demo" or game.profile.runs!=0 or game.hud.visible):
			_fail("attract mode leaked into play")
			return
		print("ARCADE | contacts ",game.arcade.hits," | crashes ",hits," | cells ",game.arcade.cells," | repairs ",game.arcade.repairs," | gates ",game.arcade.gates," | best ",game.arcade.best," | near ",game.arcade.near_misses," | boost ",game.arcade.boost_seconds,"s | ",boosts," | ",passes," | changes ",changed," | apex ",max_apex_error," | min ",nearest)
		if damage_count!=0 or game.arcade.hits!=0 or passes.size()<5 or boosts.size()!=2 or tunnels<30 or bridges<30 or crests<60 or right_turns<40 or left_turns<40 or changed<45 or max_apex_error>1. or nearest<=0. or hits>0:
			_fail("coverage or line control")
			return
		print("PASS | 600s | ",s," m | passed ",game.traffic.passed," | changes ",changed," | sight ",sight_checks," | narrowest gap ",nearest)
		print("turns L/R ",left_turns,"/",right_turns," | tunnels ",tunnels," | bridges ",bridges," | crests ",crests," | sectors ",game.sector+1," | rebases ",path.rebases)
		print("max grade angle ",rad_to_deg(max_pitch)," | bank ",rad_to_deg(max_bank)," | curvature ",max_turn," | pose error m ",max_pose_error," | crest offset ",max_apex_error," | camera headroom ",min_headroom)
		get_tree().quit()

const D = preload("res://scripts/director.gd")
const State = preload("res://scripts/arcade.gd")
const DT := 1./60.
var min_lanes := 5
var min_budget := INF
var samples := 0
var paired := 0
var seen := {}
var max_live := 0
var min_warning := INF
var receiver := 0

# Independent lane occupancy oracle. Inflate every silhouette by the hull,
# include the entire lane-change intent and count even already struck actors.
func _mask(e: D.Actor) -> int:
	var lo := e.x-e.half
	var hi := e.x+e.half
	if e.kind==&"patrol":
		lo = minf(e.from_x,e.to_x)-e.half
		hi = maxf(e.from_x,e.to_x)+e.half
	var mask := 0
	for i in 5:
		var x := Track.lane_x(i)
		if x>lo-1.36 and x<hi+1.36:
			mask |= 1<<i
	return mask

func _fair() -> void:
	game.set_physics_process(false)
	var d: D = game.traffic
	var path: Track = game.road.course
	var state: State = game.arcade
	var rng := RandomNumberGenerator.new()
	rng.seed = 510820
	var times := 0
	var checked := 0
	var strings := 0
	const SEEDS := 72
	for run in SEEDS:
		var key := rng.randi()
		state.reset()
		game.road.reset(key)
		d.reset(state,key)
		var station := 0.
		var x := 0.
		var speed := 142. if run%3==0 else rng.randf_range(32.,112.)
		var goal := speed
		var last_anchor := 0.
		var last_id := -1
		var period := rng.randf_range(.4,1.32)
		for k in (12000 if run<5 else 3600):
			if run%3!=0 and k%154==0:
				goal = 142. if k%308==0 else rng.randf_range(23.,110.)
			speed = move_toward(speed,goal,(112. if goal>speed else 55.)*DT)
			station += speed*DT
			x = 8.52*sin(k*DT*period)
			path.advance(station)
			state.tick(DT,false,station,x)
			d.advance(station,x,speed,k*DT,DT,false)
			var front := d.nearest(station)
			if front and front.serial!=last_id:
				if last_id>=0:
					min_budget = minf(min_budget,(front.anchor-last_anchor)/142.)
				var visibility := path.visible_approach(front.anchor,front.from_x)
				if min_budget<1.479 or not visibility or front.anchor-station<165.:
					_fail("unreadable approach %d %.1f | budget %.2f | gap %.1f | sight %s" % [key,front.anchor,min_budget,front.anchor-station,visibility])
					return
				# A guided line must fit both the obstruction and an outer-lane racer.
				if front.kind!=&"laser" and ((front.line>=front.left-1.23 and front.line<=front.right+1.23) or absf(front.line)>4.45):
					_fail("blocked reward path")
					return
				last_anchor = front.anchor
				last_id = front.serial
				seen[front.kind] = seen.get(front.kind,0)+1
				checked += 1
				for p in d.items:
					if p.active and p.kind==&"cell" and p.s<last_anchor and p.s>last_anchor-90. and last_id>=4:
						strings += 1
						if absf(p.x-front.line)>.01 or front.kind==&"laser":
							_fail("misleading pickup")
							return
			for a in d.actors:
				if not a.active or not a.live: continue
				if a.kind==&"laser" and a.sweep_time>0.:
					min_warning = minf(min_warning,a.alarm_time-a.sweep_time)
					if min_warning<1.5:
						_fail("laser warning too short")
						return
				var free := 31 & ~_mask(a)
				for b in d.actors:
					if b==a or not b.live or not b.active: continue
					if absf(b.s-a.s)<=a.depth+b.depth+12.:
						free &= ~_mask(b)
						paired += 1
				var count := 0
				for lane in 5:
					if free & (1<<lane): count += 1
				min_lanes = mini(min_lanes,count)
				if count<2 or (free&14)==0:
					_fail("no inner corridor at %.1f" % a.s)
					return
				samples += 1
			times += 1
		max_live = maxi(max_live,d.pool_peak)
		if run%18==17: print("checked ",run+1," seeds | ",times," frames")
	if seen.size()!=4 or paired==0 or strings==0 or min_warning==INF:
		_fail("fairness test coverage")
		return
	print("PASS | ",SEEDS," seeds | frames ",times," | cross sections ",samples," | pair checks ",paired," | ",checked," approaches ",seen," | checked cells ",strings)
	print("min free lanes ",min_lanes," | min spacing at 142 m/s ",min_budget," s | min laser warning ",min_warning," s | peak actors ",max_live)
	get_tree().quit()

func _tally(shields: int, energy: float, chain: int, mult: float, best: int, cells: int, near: int, contacts: int, seconds: float) -> void:
	var a: State = game.arcade
	if shields!=a.shields or energy!=a.energy or chain!=a.chain or mult!=a.multiplier or best!=a.best or cells!=a.cells or near!=a.near_misses or contacts!=a.hits or seconds!=a.boost_seconds:
		_fail("counter signal mismatch")
	receiver += 1

func _mechanics() -> void:
	game.set_physics_process(false)
	_isolate()
	var d: D = game.traffic
	var a: State = game.arcade
	a.counters.connect(_tally)
	var e := d.actors[0]
	_arm(&"hauler",360.,4.2)
	d._motion(e,100.,0.,100.,DT)
	var old := e.s
	d._motion(e,110.,0.,100.,DT)
	var haul := (e.s-old)*10.
	if haul<25. or haul>34. or e.x!=4.2 or not e.live:
		_fail("hauler motion")
		return
	d.prev_s = e.s-8.
	d.prev_x = 4.2
	d._resolve(e,e.s+8.,4.2,false)
	if a.hits!=1 or a.damage_source!=&"hauler":
		_fail("relative sweep")
		return
	a.reset()
	_isolate()
	d.racer_start = 300.
	d._overtake(300.,-2.,75.)
	var r := d.racer
	if not r.active or r.s>=300. or absf(r.x)!=8.4:
		_fail("racer not announced from behind")
		return
	var side := r.x
	d.prev_s = 300.
	for i in 165:
		var next := d.prev_s+75.*DT
		d._motion(r,next,0.,75.,DT)
		if r.s-r.old_s<=75.*DT or r.x!=side:
			_fail("racer velocity or cut-in")
			return
		d.prev_s = next
	if r.s<=d.prev_s+10.:
		_fail("racer did not pull ahead")
		return
	r.s = d.prev_s-12.
	for i in 180:
		d._motion(r,d.prev_s+85.*DT,side,85.,DT)
		d.prev_s += 85.*DT
	if r.s-d.prev_s> -5.9:
		_fail("racer failed to yield")
		return
	_isolate()
	_arm(&"patrol",340.,8.4)
	var turns := 0
	var last_signal := 0
	var max_step := 0.
	var min_notice := INF
	for i in 505:
		var t := e.turn_time
		d._motion(e,239.+i*.13,0.,47.,DT)
		if t<0. or e.turn_time<t:
			last_signal = i
		if i==35 and (absf(e.shell.rotation.z)<.1 or not e.lamp.visible or e.x!=8.4):
			_fail("turn signal or tilt")
			return
		if t<1. and e.turn_time>=1.:
			min_notice = minf(min_notice,(i-last_signal)*DT)
			turns += 1
		if e.turn_time<1. and absf(e.x-e.from_x)>.001:
			_fail("early lane change")
			return
		max_step = maxf(max_step,absf(e.x-e.old_x))
	if min_notice<1. or turns<3 or max_step>.089:
		_fail("patrol timing")
		return
	print("PASS | hauler ",haul," m/s at 100 | racer pass and yield | patrol turns ",turns," | notice ",min_notice,"s | max step ",max_step)
	if D.laser_contact(Vector2(1.72,-5),Vector2(1.72,5)) or not D.laser_contact(Vector2(1.70,-5),Vector2(1.70,5)) or D.laser_contact(Vector2(1.69,2.38),Vector2(1.69,2.38)):
		_fail("laser tangent or corner")
		return
	for lane in [-4.2,4.2]:
		a.reset()
		_isolate()
		_arm(&"laser",500.,0.)
		d.prev_s = 45.
		d.prev_x = lane
		for i in 279:
			var s := 45.+(i+1)*100.*DT
			d.advance(s,lane,100.,i*DT,DT,false)
			if not e.active: break
			if e.sweep_time<0.:
				if e.x!=-D.SWEEP or not e.root.visible:
					_fail("arm not parked")
					return
			elif e.alarm_time-e.sweep_time<1.5 or absf(e.x-e.old_x)>9.2*DT+.001 or absf(e.slider.position.x-e.x)>.0001:
				_fail("arm clock or position")
				return
		if not e.resolved or a.hits!=int(lane>0.) or e.touched!=(lane>0.):
			_fail("laser outcome")
			return
		print("PASS | laser lane ",lane," | hits ",a.hits," | warning ",e.alarm_time-e.sweep_time,"s")
	a.reset()
	_isolate()
	d._string(5.,0.,9,2.)
	d._pickup(&"repair",24.,0.)
	d._pickup(&"gate",30.,0.)
	for k in 31:
		a.tick(DT,false,k,0.)
		d.advance(k+1,0.,60.,k*DT,DT,false)
	print("reward totals ",a.cells," | ",a.energy," | ",a.chain," | ",a.multiplier," | ",a.mode," | ",a.repairs," | ",a.gates)
	if a.cells!=9 or a.energy!=90. or a.chain!=10 or a.multiplier!=1.5 or a.mode!=&"gate" or a.repairs!=0 or a.gates!=1:
		_fail("string, surplus or gate")
		return
	var duration := 0.
	while a.mode==&"gate" and duration<2.:
		a.tick(DT,true,31.,0.)
		duration += DT
	if absf(duration-State.GATE_SECONDS)>.018 or a.mode!=&"manual":
		_fail("gate timer")
		return
	for k in 200: a.tick(DT,true,31.,0.)
	if a.energy!=0. or a.mode!=&"" or a.chain>=10 or a.best!=10:
		_fail("depletion or decay")
		return
	a.reward(&"near",31.,0.)
	if a.energy!=14. or a.near_misses!=1:
		_fail("near miss reward")
		return
	a.tick(DT,true,31.,0.)
	a.damage(&"patrol",31.,0.,0.)
	for k in 89:
		a.tick(DT,false,31.,0.)
		a.damage(&"racer",31.,0.,0.)
	if a.hits!=1 or a.shields!=2 or a.chain or a.multiplier!=1. or a.mode!=&"":
		_fail("immunity or interruption")
		return
	a.tick(DT,false,31.,0.)
	a.damage(&"racer",31.,0.,0.)
	a.reward(&"repair",31.,0.)
	if a.hits!=2 or a.shields!=2 or a.repairs!=1 or receiver<12:
		_fail("immunity expiry or repair")
		return
	print("PASS | cells ",a.cells," | full-shield surplus 12 | gate ",duration,"s | empty tank | decay | immunity 90 ticks | repair | counter events ",receiver)
	get_tree().quit()
