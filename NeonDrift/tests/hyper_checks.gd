extends Node
var mode := ""
var g
var failures := 0

func _ready() -> void:
	g = get_parent()
	call_deferred("_run")

func check(ok:bool, label:String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1

func _run() -> void:
	g.set_physics_process(false)
	if mode=="hyper_shatter_film":
		await _shatter_film()
	elif mode=="hyper_sound_wall":
		await _sound_wall()
	elif mode=="hyper_relay":
		await _relay_drive()
	elif mode in ["hyper_nitro","hyper_shatter"]:
		await _nitro_contacts()
	elif mode=="hyper_eclipse":
		await _eclipse()
	elif mode=="hyper_zenith":
		await _zenith()
	elif mode=="hyper_jialing":
		_jialing()
	elif mode in ["hyper_atrium","hyper_atrium_movie","hyper_atrium_view"]:
		await _atrium()
	elif mode in ["hyper_review","hyper_duel"]:
		await _review()
	elif mode in ["hyper_view","hyper_gpu"]:
		await _views()
	elif mode=="hyper_p1":
		await _p1()
	elif mode=="hyper_music":
		await _music()
	elif mode=="hyper_p0":
		await _p0()
	elif mode=="hyper_contact":
		await _contact()
	elif mode=="hyper_polish":
		_polish()
	elif mode=="hyper_landing":
		_landing()
	elif mode=="hyper_models":
		await _models()
	elif mode=="hyper_feel":
		await _feel()
	else:
		await _controls()
	print("HYPER CHECK failures=",failures)
	get_tree().quit(failures)

func _eclipse() -> void:
	_driving_stage(4)
	var b=g.eclipse
	var a=g.arcade
	var frames:Dictionary={}
	for i in 8200:
		Input.action_press("gas")
		var steer:float=b.steer()
		Input.action_release("left_bank")
		Input.action_release("right_bank")
		if absf(steer)>.001: Input.action_press("left_bank" if steer<0. else "right_bank",absf(steer))
		if b.armed and b.beat-b.ring_time>.35: a.tap_nitro()
		g._drive(Engine.time_scale/60.)
		var label:=""
		if b.wave==0 and b.beat>b.ring_time-1.19: label="trail"
		if b.armed: label="ready"
		if b.hit_age>.21 and b.hit_age<.32: label="impact"
		if b.phase==1 and b.raid<0. and b.beat>1.74 and b.beat<1.98: label="cross"
		if b.phase==2 and b.beat>1.83 and b.beat<1.97: label="dive"
		if b.finish and b.streak==0 and b.beat>1.35: label="gates"
		if b.streak==2 and b.beat>.52: label="core"
		if label!="" and not frames.has(label):
			frames[label]=true
			await _p0_frame("Eclipse_"+label)
		if b.death>=0. or a.destroyed: break
	check(b.hp==0 and b.missed==0,"side lane nitro through finale")
	check(g.flight.collected>=24,"pickup trails")
	check(a.hits==0,"clear attack route "+str(a.damage_source))
	check(frames.size()==7,"all combat shots")
	Engine.time_scale=1.

func _zenith() -> void:
	var out:=OS.get_environment("NEON_PROOF")
	var city=g.vistas.river
	# Matched viewpoints for material inspection, separate from keyboard runs.
	for at:int in [36881,36910,36945,35400,35830,36300,36830,37049,37710,37863,38250,38400,38520,38630,38750,38840,38950,39050,39200,39350]:
		g.begin_story(3,false,at)
		g.world_time=13.3
		g._update_display()
		g.hud.hide()
		g.pilot.hide()
		g.ui.open(&"")
		if at==36881 or at==36945:
			var pose:Transform3D=city.lifter.global_transform
			var offset:=Vector3(35.,24.,83.) if at==36881 else Vector3(-56.,21.,79.)
			g.camera.global_position=pose*offset
			g.camera.look_at(pose.origin,pose.basis.y)
			g.camera.fov=54.
		elif at==36910:
			g.camera.global_position+=Vector3.UP*14.
			g.camera.look_at(city.lifter.global_position)
			g.camera.fov=54.
		elif at==35400 or at==37863:
			var origin:Transform3D=g.road.global_transform*g.road.course.frame(at)
			g.camera.global_position=origin*Vector3(0.,11.,12.)
			g.camera.look_at(origin*(Vector3(-52.,4.,0.) if at==35400 else Vector3(14.,10.,-44.)))
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var pic:=get_viewport().get_texture().get_image()
		check(pic.save_jpg(out.path_join(str(at)+".jpg"),.96)==OK,"city still "+str(at))

func _jialing() -> void:
	var preview:=mode=="hyper_jialing_view"
	var movie:=mode=="hyper_jialing_movie"
	var out:=OS.get_environment("NEON_PROOF")
	g.begin_story(3,false,g.Book.RIVER_PREVIEW)
	var stamps:=[35170,35295,35370,35440,35550,35690,35810,35950,36140,36270,36450,36600,36780,36855,36940,36990,37066,37140,37320,37480,37620,37700,37800,37895,38010,38140,38280,38430,38580,38770,38950,39100,39260,39430]
	var last:=0
	var hits:=0
	var outside:=0
	var path=g.road.course
	var city=g.vistas.river
	var grade:=0.
	var peak:=-INF
	var river:=0.
	var deviation:=0.
	var underside:=INF
	var lowest_roof:=INF
	var high_road:=-INF
	var error:=0.
	for node:MeshInstance3D in [city.crown,city.boroughs[0],city.boroughs[1]]:
		lowest_roof=minf(lowest_roof,node.position.y-node.mesh.get_aabb().end.y)
	var positions:PackedVector3Array=city.lifter.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var anchors:={}
	for s in range(35150,39700,5):
		var moved:bool=path.advance(s)
		var pose:Transform3D=path.frame(s)
		var sea:float=pose.origin.y+path.anchor_y
		peak=maxf(peak,sea)
		if s==city.BRIDGE: river=sea
		if absi(s-city.Zenith.CENTER)<320: high_road=maxf(high_road,sea)
		if s>=path.Skyway.FORK and s<=path.Skyway.JOIN:
			for side:float in [-1.,1.]:
				var segment:Transform3D=path.frame(s,side*path.WING)
				var baked:Transform3D=city.skyway.lane(side).poses[int(path.Skyway.index(s))]
				var offset:Vector3=city._pose(roundi(path.anchor*path.STEP)).origin
				error=maxf(error,(segment.origin+offset).distance_to(baked.origin))
		if moved:
			city.advance(path,s,g.sky,pose.origin,0.)
			deviation=maxf(deviation,pose.origin.distance_to(city.position+city._pose(s).origin))
		if abs(s-city.TRANSIT)<=175:
			city.advance(path,s,g.sky,pose.origin,0.)
			var craft:Transform3D=city._level(city.STATION).affine_inverse()*city.lifter.transform
			for point in positions:
				var p:=craft*point
				if absf(p.x)<path.HALF: underside=minf(underside,p.y)
		g.traffic._score(s,264.)
		for e in g.traffic.actors:
			if not e.active or e.grid>=0: continue
			anchors[e.serial]=e.anchor
			if s>e.anchor: g.traffic._retire(e)
		for item in g.traffic.items:
			if item.active and s>item.s: item.active=false
		if (s>=35375 and s<=35625) or (s>=36810 and s<=37155) or (s>=37745 and s<=38105) or (s>=38375 and s<=38670) or (s>=39095 and s<=39300):
			grade=maxf(grade,maxf(absf(pose.basis.z.y),absf(path.curvature(s))))
	check(peak-river>210.,"ridge to river drop %.2f m"%(peak-river))
	check(deviation<.002,"city and road aligned across every rebase %.6f m"%deviation)
	check(underside>11.,"lowest hull point across the road %.2f m"%underside)
	check(lowest_roof-high_road>30.,"rotating districts clear road by %.2f m"%(lowest_roof-high_road))
	check(error<.004,"outer deck alignment through rebasing %.5f m"%error)
	_skyway(path,city)
	check(grade<.00005 and anchors.get(17)==36860.,"preview ramp, landing and boosts stay level and straight")
	check(anchors.size()==9 and not anchors.has(18) and not anchors.has(20) and anchors.has(24),"river preview skips the two patrols crossing green pads and keeps the final convoy")

func _skyway(path,city) -> void:
	var gates:=0
	var strikes:=0
	# Sweep the actual meshes, including the couriers' wider flight envelope.
	for node in city.get_children():
		if node.name.begins_with("ThroughTower"): gates+=1
		elif not node.name in ["GlassCanyon","UpperQuay"]: continue
		var mesh:=TriangleMesh.new()
		mesh.create_from_faces(node.mesh.get_faces())
		var inv:Transform3D=node.transform.affine_inverse()
		var bounds:AABB=node.mesh.get_aabb().grow(30.)
		for side:float in [-1.,1.]:
			for pose:Transform3D in city.skyway.lane(side).poses:
				var local:=inv*pose
				if not bounds.has_point(local.origin): continue
				for h:float in [-1.,0.,2.,4.,6.,9.,11.,13.,15.,17.]:
					var half:=13. if h<9. else 10.
					if mesh.intersect_segment(local*Vector3(-half,h,0.),local*Vector3(half,h,0.)):
						strikes+=1
	check(gates==4 and strikes==0,"four tower openings, street and airship envelope intersections %d"%strikes)
	for side:float in [-1.,1.]:
		var wing:float=side*path.WING
		path.reset(0,38400.)
		var length:=0.
		var min_axis:=1.
		var worst:=0.
		var clearance:=INF
		var inverted:=0.
		var parallel:=0.
		var street:=0.
		var last_camera:=Basis.IDENTITY
		var last_pos:=Vector3.ZERO
		var speed_error:=0.
		for i in range(-1,path.Skyway.COUNT+1):
			var s:float=path.Skyway.FORK+path.Skyway.SAMPLE*i
			path.advance(s)
			var pose:Transform3D=path.frame(s,wing)
			var prev:=pose.origin+Vector3(path.anchor_x,path.anchor_y,path.anchor_z)
			if i>0 and i<path.Skyway.COUNT:
				length+=last_pos.distance_to(prev)
				var ratio:float=last_pos.distance_to(prev)/path.Skyway.SAMPLE
				speed_error=maxf(speed_error,absf(path.metric(s-path.Skyway.SAMPLE*.5,wing)-ratio))
			last_pos=prev
			g.camera.follow(path,s,wing,0.,1.,0.)
			var camera:Basis=g.camera.basis
			if i>=0:
				var angle:=rad_to_deg(camera.get_rotation_quaternion().angle_to(last_camera.get_rotation_quaternion()))
				worst=maxf(worst,angle)
			last_camera=camera
			min_axis=minf(min_axis,camera.x.dot(pose.basis.x))
			if i>=0 and i<path.Skyway.COUNT:
				var f:Transform3D=city.skyway.lane(side).poses[i]
				var p:Vector3=city.dock_axis.affine_inverse()*f.origin
				var radial:float=Vector2(p.x,p.z).length()-path.HALF-289.
				var vertical:float=p.y-130.-path.HALF*absf(f.basis.x.y)
				clearance=minf(clearance,maxf(radial,vertical))
				if s>path.Skyway.INVERT and s<=path.Skyway.RETURN:
					if f.basis.y.y<-.95 and absf(f.basis.x.y)<.001: street+=path.Skyway.SAMPLE*path.metric(s,wing)
					if absf(p.x)<17. and f.basis.y.y<-.999 and city.Zenith.ALTITUDE-p.y>15.:
						parallel+=path.Skyway.SAMPLE*path.metric(s,wing)
				if pose.basis.y.y<-.99: inverted+=path.Skyway.SAMPLE*path.metric(s,wing)
			if i in [0,path.Skyway.COUNT-1]:
				var trunk:Transform3D=path.frame(s)
				check(pose.origin.distance_to(trunk*Vector3(wing,0.,0.))<.004 and pose.basis.y.dot(trunk.basis.y)>.999,"level skyway junction at %.0f"%s)
		check(clearance>2.,"rotating ring margin %.2f m"%clearance)
		check(speed_error<.05,"local arc length error %.4f"%speed_error)
		check(street>1000. and inverted>460.,"%.0f m of %.0f m inverted, %.0f m nearly level"%[street,length,inverted])
		check(parallel>205.,"%.0f m alongside main deck"%parallel)
		check(min_axis>.98 and worst<3.2,"screen right %.4f, worst camera step %.3f deg"%[min_axis,worst])

func _atrium() -> void:
	var path=g.road.course
	var preview:=mode=="hyper_atrium_view"
	var movie:=mode=="hyper_atrium_movie"
	var out:=OS.get_environment("NEON_PROOF")
	if not movie and not preview: _road_geometry()
	for route:int in [-1,1,0,2]:
		var bridge:=route==2
		g.begin_story(1 if bridge else 0,false,g.Book.LIFT_PREVIEW if bridge else g.Book.COURT_PREVIEW)
		g.ui.open(&"")
		var stamps:=[13130.,13380.,13580.,13690.,13790.,14020.,14220.] if bridge else [7490.,7730.,7900.,8020.,8120.,8280.,8520.,8700.,8910.,9180.,9340.]
		var choice:=0.
		var hits:=0
		var peak:=0.
		var jump:=0.
		var checks:=true
		var max_speed:=0.
		var outside:=0
		var passed_gate:=0
		for i in 1500:
			if bridge:
				if i==6: _key(KEY_SHIFT,true)
				if i==178: _key(KEY_A,true)
				if i==202: _key(KEY_A,false)
				if i==337: _key(KEY_W,true)
				if i==339: _key(KEY_W,false)
				if i==560: _key(KEY_SHIFT,false)
			elif route!=0:
				if i==166: _key(KEY_A if route<0 else KEY_D,true)
				if i==264: _key(KEY_A if route<0 else KEY_D,false)
			var old:float=g.distance
			var x:float=g.pilot.lateral
			var n:int=g.arcade.gates
			_step(1)
			var s:float=g.distance
			if g.arcade.gates>n and path.split(s): passed_gate+=1
			if old<path.SPLIT and s>=path.SPLIT: choice=path.branch(s,g.pilot.lateral)
			if path.split(s) and path.branch(s,g.pilot.lateral)!=choice: checks=false
			if absf(g.pilot.lateral)>path.half_width(s)-path.HULL_MARGIN+.001: outside+=1
			for car in g.traffic.rivals:
				if car.live and absf(car.x)>path.half_width(car.s)-path.HULL_MARGIN+.001: outside+=1
			peak=maxf(peak,absf(g.pilot.lateral))
			max_speed=maxf(max_speed,g.speed*3.6)
			jump=maxf(jump,absf(g.pilot.lateral-x))
			if g.arcade.hits>hits:
				print("TOUCH ",route," tick ",i," ",g.arcade.damage_source," x ",g.pilot.lateral," s ",s)
				hits=g.arcade.hits
			if i%60==0: print("ROUTE ",route," tick ",i," s ",roundi(s)," x ",snappedf(g.pilot.lateral,.1)," y ",snappedf(g.pilot.position.y,.1)," kmh ",roundi(g.speed*3.6)," cells ",g.arcade.cells)
			if movie and i%2==1:
				g._update_display()
				await get_tree().process_frame
			if preview and not stamps.is_empty() and s>=stamps.front():
				g._update_display()
				await RenderingServer.frame_post_draw
				await RenderingServer.frame_post_draw
				var stamp:=int(stamps.pop_front())
				check(get_viewport().get_texture().get_image().save_jpg(out.path_join("route%d_%d.jpg"%[route,stamp]),.94)==OK,"capture "+str(stamp))
			if s>=(14290. if bridge else 9460.) or g.arcade.destroyed: break
		g._clear_controls()
		print("TRIP ",route," selected ",choice," peak ",peak," step ",jump," km/h ",max_speed," hits ",hits," gates ",passed_gate," cells ",g.arcade.cells," outside ",outside)
		check(not g.demo and g.distance>=(14290. if bridge else 9460.),"complete keyboard take "+str(route))
		check(checks and outside==0 and jump<1.,"continuous legal road and field "+str(route))
		check(hits==0,"no contact in take "+str(route))
		if bridge: continue
		check(choice==route,"steering selects exit "+str(route))
		check(passed_gate==(3 if route<0 else 0),"only gold bridge pays gates "+str(route))
		if route>0: check(g.arcade.cells>=20,"supply trail pays on lower bridge")

func _road_geometry() -> void:
	var track=g.road.course
	g.begin_story(0)
	var alignment:=0.
	var high:=0.
	var wide:=0.
	var thin:=INF
	# Compare the GPU ribbon data with the actual driving frame across rebases.
	for at in range(5550,9451,25):
		g.road.advance(at,0.,0.,0.)
		var k:=roundi(at/track.STEP)-int(track.anchor)
		var width:float=track.ribbon[3*k+1].w
		wide=maxf(wide,width*2.)
		thin=minf(thin,width*2.)
		alignment=maxf(alignment,absf(width-track.half_width(at)))
		if track.split(at):
			var h:float=track.ribbon[3*k+2].w
			high=maxf(high,h)
			for side:float in [-1.,1.]:
				var mid:Transform3D=track.frame(at)
				var deck:Transform3D=track.frame(at,track.WING*side)
				var offset:=Vector3(side*(track.WING+track.FLARE*h),-side*h,0.)
				alignment=maxf(alignment,deck.origin.distance_to(mid*offset))
	check(alignment<.001 and wide>111.9 and thin<21.,"deck and GPU width match, 112 m plaza")
	check(absf(high-42.)<.001,"84 m vertical separation")
	var p=g.pilot
	var edges:=true
	var max_delta:=0.
	for entry:float in [7800.,8980.]:
		for x:float in [-1.,-.46,-.24,0.,.24,.46,1.]:
			for kmh:float in [420.,780.,950.]:
				g.road.reset(123,entry)
				p.reset()
				p.lateral=x*(track.half_width(entry)-track.HULL_MARGIN-.05)
				var s:=entry
				p.jump()
				var dest:=8440. if entry<8000. else 9490.
				while s<dest:
					var before:float=p.lateral
					var step:=kmh/216.
					p.maneuver(1./60.,0.,0.,kmh/3.6,false,false,false,g.arcade,s,track.half_width(s)-track.HULL_MARGIN)
					var f:float=p.drive(0.,step,1./60.,track,s)
					s+=step
					max_delta=maxf(max_delta,absf(p.lateral-before))
					var bounds:Vector2=track.bounds(s,p.lateral)
					if f<1. or p.lateral<bounds.x-.001 or p.lateral>bounds.y+.001: edges=false
					g.road.advance(s,0.,p.lateral,0.,p.air)
				if p.air>0. or p.rail_lock>0.: edges=false
	check(edges and max_delta<.68,"42 jump and contraction cases at 420, 780 and 950, peak step %.3f m"%max_delta)
	g.begin_story(1,false,g.Book.LIFT_PREVIEW)
	var movement:=0.
	var error:=0.
	var locked:=0.
	for at in range(13050,14250,10):
		g.road.advance(at,0.,0.,0.)
		for ahead in range(0,401,25):
			var s:=at+ahead
			var k:=roundi(s/track.STEP)-int(track.anchor)
			var gpu:Vector4=track.ribbon[k*3]
			var pose:Transform3D=track.frame(s)
			var base:Transform3D=track.frame(s,0.,0.,true)
			error=maxf(error,pose.origin.distance_to(Vector3(gpu.x,gpu.y,gpu.z)))
			var delta:=pose.origin.distance_to(base.origin)
			movement=maxf(movement,delta)
			if ahead<=track.LOCK_DISTANCE: locked=maxf(locked,delta)
	check(error<.001 and movement>12.,"moving leaves follow collision frame")
	check(locked<.001,"bridge locked before 155 m")
	g.home()
	check(not track.split(8500.) and track.half_width(7770.)==track.HALF,"no plaza or moving deck in endless")

# Repeatable keyboard takes. Seek only between chapters, then leave traffic and damage live.
func _review() -> void:
	var shots:=[
		[0,3600.,480,{52:KEY_SHIFT,135:-KEY_SHIFT,163:KEY_SHIFT,190:KEY_SPACE,267:-KEY_SPACE,283:-KEY_SHIFT,396:KEY_W,398:-KEY_W,428:KEY_W,430:-KEY_W,441:KEY_SHIFT,455:-KEY_SHIFT}],
		[1,11900.,342,{88:KEY_W,90:-KEY_W,256:KEY_W,258:-KEY_W}],
		[3,30600.,360,{14:KEY_SHIFT,78:-KEY_SHIFT,93:KEY_SHIFT,135:KEY_SPACE,178:KEY_D,200:-KEY_D,219:-KEY_SPACE,227:-KEY_SHIFT,261:KEY_SHIFT,338:-KEY_SHIFT}]
	]
	if mode=="hyper_duel":
		# Play the opening from its actual spawn using keyboard events only.
		shots=[[0,3600.,720,{
			52:KEY_SHIFT,111:KEY_A,136:-KEY_A,127:-KEY_SHIFT,143:KEY_A,145:-KEY_A,150:KEY_A,152:-KEY_A,
			142:KEY_SHIFT,154:KEY_SPACE,215:-KEY_SHIFT,232:KEY_SHIFT,261:-KEY_SPACE,
			190:KEY_D,255:-KEY_D,310:KEY_SPACE,351:-KEY_SHIFT,358:KEY_SHIFT,402:-KEY_SHIFT,414:-KEY_SPACE,
			419:KEY_SHIFT,508:KEY_W,510:-KEY_W,545:KEY_W,547:-KEY_W,
			531:KEY_A,555:-KEY_A,573:-KEY_SHIFT,590:KEY_SHIFT,
			630:KEY_SPACE,688:-KEY_SHIFT,707:-KEY_SPACE
		}]]
	for take in shots:
		g.begin_story(take[0])
		g.ui.open(&"")
		var at:float=take[1]
		while g.distance+5.<at:
			g.distance+=5.
			g.road.advance(g.distance,1.,0.,1.)
			g.arcade.immunity=1.
			g.traffic.advance(g.distance,0.,g.BASE_SPEED,1.,5./g.BASE_SPEED,false)
		if at!=3600.:
			g.pilot.reset()
			g.arcade.reset()
			g.hud.reset_feedback()
			g.distance=at
			g.elapsed=22.
			g.world_time=22.
			if take[0]==1:
				g.pilot.upper=true
				g.pilot.lateral=4.2
				g.pilot.deck=0.
			g.road.advance(at,g.world_time,g.pilot.lateral,1.)
			g.traffic.prev_s=at
			g.traffic.prev_x=g.pilot.lateral
			g.camera.offset=g.pilot.lateral
		check(not g.demo,"manual replay "+str(take[0]))
		var sky_hits:=0
		var land_hits:=0
		var land_tick:=-300
		var kills:=0
		var styles:=[]
		var rank:int=g.traffic.rank
		for i in take[2]:
			if take[3].has(i):
				var code:int=take[3][i]
				_key(absi(code),code>0)
			var before:int=g.arcade.hits
			var rail:float=g.pilot.rail_lock
			var flying:bool=g.pilot.air>0.
			_step(1)
			if flying!=(g.pilot.air>0.):
				if flying:
					land_tick=i
					if absf(g.pilot.lateral)>g.Track.LIMIT-1.: land_hits+=1
				print("AIR chapter ",take[0]+1," tick ",i," ",("land" if flying else "lift")," s ",snappedf(g.distance,.1)," x ",snappedf(g.pilot.lateral,.01)," vx ",snappedf(g.pilot.velocity,.01)," kmh ",roundi(g.speed*3.6))
			if g.arcade.takedowns>kills:
				var impact=g.traffic.wrecks[g.traffic.next_wreck-1]
				styles.append(impact.style)
				print("BREAK tick ",i," style ",impact.style," kmh ",roundi(g.speed*3.6))
				kills=g.arcade.takedowns
			if g.traffic.rank!=rank:
				rank=g.traffic.rank
				var gaps:=PackedInt32Array()
				for car in g.traffic.rivals:
					gaps.append(roundi(car.s-g.distance) if car.live else -999)
				print("POS ",take[0]," tick ",i," rank ",rank," kmh ",roundi(g.speed*3.6)," gaps ",gaps)
			if g.pilot.rail_lock>rail:
				if g.pilot.air+g.pilot.deck>0.:sky_hits+=1
				if i-land_tick<=75:land_hits+=1
				print("RAIL chapter ",take[0]," tick ",i," height ",g.pilot.air+g.pilot.deck," speed ",g.speed*3.6)
			if g.pilot.slide>.44 and i%8==0:print("WATER tick ",i," x ",g.pilot.lateral)
			if g.pilot.launch_time>0. and g.pilot.release: print("DRIFT release tick ",i," tier ",g.pilot.release)
			if g.arcade.hits>before:
				print("CONTACT chapter ",take[0]," tick ",i," ",g.arcade.damage_source," x ",g.pilot.lateral," deck ",g.pilot.deck)
				for e in g.traffic.actors:
					if e.live and absf(e.s-g.distance)<10.:print("CLOSE ",e.grid," ",e.kind," dx ",e.x-g.pilot.lateral," z ",e.s-g.distance," deck ",e.deck," old ",e.old_x)
			if i%60==0 or g.pilot.release>0:
				print("TAKE ",take[0]," tick ",i," kmh ",roundi(g.speed*3.6)," hits ",g.arcade.hits," ram ",g.arcade.takedowns," energy ",g.arcade.energy," drift ",g.pilot.release," x ",g.pilot.lateral)
			if i%2==1:
				g._update_display()
				await get_tree().process_frame
			if g.arcade.destroyed:break
		check(sky_hits==0,"no aerial rail penalty "+str(take[0]))
		check(land_hits==0,"clear rail at touchdown and 1.25 seconds after landing "+str(take[0]))
		if mode=="hyper_duel":
			check(&"dash" in styles and &"ram" in styles and &"slam" in styles,"three distinct takedown inputs")
			check(g.arcade.flow_count>0 and g.arcade.peak_speed>=264.,"keyboard run earns flow")
			check(g.arcade.hits==0,"clean opening without immunity override")
		if take[0]==0:check(g.arcade.takedowns>=1,"replay keeps player takedown")
		else:check(g.arcade.hits==0,"passing rival clears pilot "+str(take[0]))
		g._clear_controls()

func _models() -> void:
	g.begin_story(0)
	g.ui.open(&"")
	g._update_display()
	g.hud.hide()
	g.pilot.hide()
	g.traffic.hide()
	var preview := MeshInstance3D.new()
	g.add_child(preview)
	preview.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	preview.position=Vector3(0,1.55,0)
	g.camera.fov=36.
	for name_key in [&"interceptor",&"racer",&"patrol",&"hauler",&"eclipse"]:
		if name_key==&"eclipse":
			preview.hide()
			g.begin_story(4)
			g.eclipse.age=11.
			g.eclipse._start()
			g.eclipse.beat=4.8
			for j in 14:
				g._drive(1./60.)
				g._update_display()
			g.pilot.hide()
			g.hud.hide()
			var focus:Vector3=g.eclipse.art.ship.global_position
			g.camera.global_position=focus+Vector3(9,-7,109)
			g.camera.look_at(focus+Vector3.UP*4.)
			g.camera.fov=44.
		else:
			preview.mesh=g.pilot.shell.get_node("Monocoque").mesh if name_key==&"interceptor" else g.traffic.art.designs[name_key]
			var span:float=preview.mesh.get_aabb().size.z
			g.camera.position=preview.position+Vector3(.89,.69,1.57)*span
			g.camera.look_at(preview.position)
		for j in 5: await RenderingServer.frame_post_draw
		var image:=get_viewport().get_texture().get_image()
		check(image.save_png(OS.get_environment("APPDATA")+"/full%s.png"%name_key)==OK,"model "+name_key)
		image.resize(800,450)
		image.save_png(OS.get_environment("APPDATA")+"/sample%s.png"%name_key)

func _views() -> void:
	var bench := mode=="hyper_gpu"
	var viewport := get_viewport().get_viewport_rid()
	if bench:
		Engine.max_fps=0
		RenderingServer.viewport_set_measure_render_time(viewport,true)
		print("DEVICE ",RenderingServer.get_video_adapter_name()," ",get_viewport().size)
	for spec in [[0,3800.,0.],[1,11820.,0.],[1,12250.,4.2],[1,16100.,0.],[2,25980.,0.],[3,31570.,0.],[4,41000.,0.]]:
		g.begin_story(spec[0])
		g.ui.open(&"")
		if not g.boss():
			while g.distance+5.<spec[1]:
				g.distance+=5.
				g.road.advance(g.distance,1.,0.,1.)
				g.arcade.immunity=1.
				g.traffic.advance(g.distance,0.,g.BASE_SPEED,1.,5./g.BASE_SPEED,false)
		g.pilot.reset()
		g.arcade.reset()
		g.hud.reset_feedback()
		g.distance=spec[1]
		g.speed=g.BASE_SPEED
		g.elapsed=10.
		g.pilot.lateral=spec[2]
		g.pilot.upper=spec[1]==12250.
		g.road.advance(g.distance,1.,0.,1.)
		g.traffic.prev_s=g.distance
		g.traffic.prev_x=g.pilot.lateral
		if g.boss():
			g.eclipse.age=11.
			g.eclipse._start()
			g.eclipse.beat=4.8
		for j in 14:
			g._drive(1./60.)
			g._update_display()
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var shot=get_viewport().get_texture().get_image()
		if bench:
			check(shot.save_png(OS.get_environment("APPDATA")+"/full%d.png"%spec[1])==OK,"1080p capture")
		shot.resize(800,450)
		check(shot.save_png(OS.get_environment("APPDATA")+"/road%d.png"%spec[1])==OK,"save frame")

		if not bench: continue
		var stats := PackedFloat32Array()
		var wall := PackedFloat32Array()
		var before := Time.get_ticks_usec()
		for sample in 115:
			g.world_time+=1./60.
			g.arcade.shields=3
			var tick_start:=Time.get_ticks_usec()
			g._drive(1./60.)
			var drove:=Time.get_ticks_usec()
			g._update_display()
			var drawn:=Time.get_ticks_usec()
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			if now-before>80000:
				print("HITCH s=",g.distance," sample ",sample," ms dispatch/drive/display/draw ",[(tick_start-before)*.001,(drove-tick_start)*.001,(drawn-drove)*.001,(now-drawn)*.001]," draft ",g.traffic.drafting," air ",g.pilot.air," damage ",g.arcade.hits)
			if sample>=25:
				stats.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
				wall.append((now-before)*.001)
			before=now
		stats.sort()
		wall.sort()
		var total:=0.
		for ms in wall: total+=ms
		print("LIGHT ",spec[1]," FPS ",snappedf(90000./total,.1)," GPU median/p95 ",stats[45]," ",stats[85]," wall p95 ",wall[85]," slowest ",wall[-1])

func _controls() -> void:
	g.begin_story(4)
	var a=g.arcade
	var p=g.pilot
	var d=g.traffic
	var b=g.eclipse
	a.energy=100.
	Input.action_press("thrust")
	for i in 150: g._drive(1./60.)
	check(g.speed>195. and a.energy<65.,"manual boost exceeds 700 km/h and drains")
	Input.action_release("thrust")
	p.reset()
	a.energy=50.
	Input.action_press("right_bank")
	Input.action_press("shift_side")
	await get_tree().physics_frame
	g._drive(1./60.)
	Input.action_release("shift_side")
	Input.action_release("right_bank")
	for i in 7: g._drive(1./60.)
	check(p.lateral>3. and a.energy==40.,"side impulse")
	var e=d.actors[0]
	d._place(e,&"patrol",g.distance,p.lateral+2.,false,5)
	a.shields=1
	var chain:int=a.chain
	d._resolve(e,g.distance,p.lateral,false)
	check(a.shields==2 and a.chain>chain and a.takedowns==1 and not e.active,"takedown")
	a.stop=0.
	p.reset()
	Input.action_press("jump")
	await get_tree().physics_frame
	g._drive(1./60.)
	Input.action_release("jump")
	await get_tree().physics_frame
	for i in 23: g._drive(1./60.)
	check(p.air>3.,"jump")
	Input.action_press("jump")
	await get_tree().physics_frame
	g._drive(1./60.)
	Input.action_release("jump")
	await get_tree().physics_frame
	for i in 12: g._drive(1./60.)
	check(p.air==0. and p.wave>0. and a.gate_time>0.,"slam wave and boost")
	g.begin_story(1)
	g.distance=11901.
	p.lateral=4.2
	g._terrain(11899.)
	g.distance=12250.
	g._terrain(12248.)
	check(p.upper and p.deck==8.,"sky route")
	p.reset()
	g.distance=14400.
	g.road.advance(g.distance,0.,0.,1.)
	g._terrain(14398.)
	check(a.hits==1,"broken bridge")
	g.road.advance(16100.,1.,0.,1.)
	check(g.road.course.frame(16100.).basis.x.y>.99,"vertical banking")
	g.begin_story(3)
	var road=g.road.course
	var s:=30410.
	var turn:float=road.curvature(s)/g.Track.MAX_CURVATURE
	g.road.advance(s,0.,0.,1.)
	for i in 40: p.drive(0.,2.,1./60.,road,s)
	check(absf(p.lateral)>6.,"corner throws hull out")
	p.reset()
	p.lateral=signf(turn)*6.1
	for i in 24:
		p.maneuver(1./60.,0.,turn,120.,true,false,false,a,s)
		p.drive(0.,2.,1./60.,road,s)
	check(a.energy>0. and p.lateral*turn>0.,"apex charges")
	g.begin_story(4)
	b.age=8.
	b._start()
	p.lateral=b.gate_x
	b.pilot_x=p.lateral
	b.beat=b.ring_time-.01
	b.step(.02)
	check(b.armed and b.hp==b.HP,"gate arms only")
	for i in 145: b.step(1./60.)
	check(b.hp==b.HP and not b.armed,"no automatic damage")
	b.hp=1
	b.finish=true
	b.streak=2
	b.beat=b.ring_time-.01
	p.lateral=6.
	b.step(.02)
	check(b.streak==0 and b.hp==1,"miss resets finale")
	p.lateral=0.
	for i in 3:
		b.beat=b.ring_time-.01
		b.step(.02)
	check(g.speed>999./3.6 and b.pierce>=0.,"three gates push past 999 km/h")

func _key(code:Key, down:bool) -> void:
	var ev := InputEventKey.new()
	ev.set_meta("replay",true)
	ev.physical_keycode = code
	ev.pressed = down
	Input.parse_input_event(ev)
	Input.flush_buffered_events()

func _step(n:int) -> void:
	for i in n:
		g.world_time+=1./60.
		g._drive(1./60.)

func _feel() -> void:
	var d=g.traffic
	var a=g.arcade
	var p=g.pilot
	g.begin_story(0)
	check(not g.demo and d.rivals.size()==5 and d.rank==4,"five rivals at manual start")
	_step(1)
	check(is_equal_approx(g.speed*3.6,420.) and g.camera.fov==75.,"420 cruise / FOV 75")
	for k in [KEY_S,KEY_C,KEY_F,KEY_J,KEY_CTRL]:
		_key(k,true)
		_step(1)
		check(p.air==0. and not Input.is_action_pressed("drift") and is_equal_approx(g.speed*3.6,420.),"removed "+OS.get_keycode_string(k))
		_key(k,false)
	a.energy=100.
	_key(KEY_D,true)
	_step(3)
	_key(KEY_D,false)
	_step(4)
	_key(KEY_D,true)
	_step(1)
	check(p.dash>0. and p.velocity>25.,"double D")
	_key(KEY_D,false)
	_step(28)
	_key(KEY_A,true)
	_step(2)
	_key(KEY_A,false)
	_step(4)
	_key(KEY_A,true)
	_step(1)
	check(p.dash>0. and p.velocity< -25.,"double A")
	_key(KEY_A,false)
	_key(KEY_SHIFT,true)
	_step(2)
	check(Input.is_action_pressed("drift") and not Input.is_action_pressed("shift_side"),"Shift drift only")
	_key(KEY_SHIFT,false)
	_key(KEY_W,true)
	await get_tree().physics_frame
	_step(1)
	_key(KEY_W,false)
	await get_tree().physics_frame
	_step(21)
	check(p.air>3.,"W jump")
	_key(KEY_W,true)
	await get_tree().physics_frame
	_step(1)
	_key(KEY_W,false)
	await get_tree().physics_frame
	_step(12)
	check(p.wave>0.,"W slam")

	g.begin_story(0)
	a.energy=100.
	_key(KEY_SHIFT,true)
	_key(KEY_SPACE,true)
	var reached:=0
	var last:=75.
	var smooth_fov:=true
	for i in 72:
		_step(1)
		if reached==0 and g.speed*3.6>=750.: reached=i+1
		if g.camera.fov<last or g.camera.fov-last>1.1: smooth_fov=false
		last=g.camera.fov
	print("SPEED hits=",a.hits," x=",p.lateral," 750 at ",reached/60.," s km/h@1.2=",g.speed*3.6," FOV=",last)
	check(reached>0 and reached<=72 and g.speed*3.6>=750. and a.hits==0 and smooth_fov and last==102.,"boost timing and FOV ramp")
	_key(KEY_SPACE,false)
	_key(KEY_SHIFT,false)
	_step(1)
	g.hud.refresh(g.speed,g.distance,g.elapsed,0.)
	check(g.hud.tier!=2,"mode exits hyperspace on release")
	g.begin_story(0)
	# Isolate the wake from pickups and simultaneous drafting.
	for item in d.items: item.active=false
	for car in d.rivals: car.s=g.distance+220.
	var lead=d.rivals[0]
	lead.s=g.distance+72.
	lead.x=0.
	a.energy=0.
	for i in 60:
		lead.x=p.lateral
		_step(1)
		if i==0: check(is_equal_approx(g.speed*3.6,520.),"instant 520")
	check(d.draft_source==lead and d.stream.visible,"wake tied to lead craft")
	print("DRAFT energy after one second ",a.energy)
	check(a.energy>=35. and g.camera.wind>0.,"wake rate and camera")
	lead.s=g.distance+180.
	_step(1)
	check(d.draft_source==null and not d.stream.visible and not d.drafting,"clear wake on leaving range")
	_driving_stage(4)
	# The approach is straight and contains neither pickups nor traffic.
	a.energy=100.
	_key(KEY_SPACE,true)
	_step(72)
	print("STRAIGHT Space only km/h@1.2=",g.speed*3.6," boost remaining=",a.energy)
	check(g.speed*3.6>750. and a.energy<65. and a.hits==0,"Space only straight acceleration")
	_key(KEY_SPACE,false)
	_driving_stage(4)
	var prev_pitch:=0.
	for kind in [&"near",&"kill",&"slam"]:
		var before:float=g.elapsed
		a.reward(kind,g.distance,0.)
		var synth=Audio.shots[posmod(Audio.cursor-2,Audio.shots.size())]
		check(synth.get_meta("sound",&"")==&"strike_synth" and synth.pitch_scale>prev_pitch and a.flash==1.,str(kind)+" pitch and flash")
		prev_pitch=synth.pitch_scale
		_step(3)
		check(is_equal_approx(g.elapsed-before,.010),str(kind)+" 40 ms stop")
	g.begin_story(1)
	g.road.advance(12100.,0.,0.,1.)
	p.lateral=4.2
	p.air=0.
	g.road.upper_contacts(g.road.HURDLES[0]-3.,g.road.HURDLES[0]+1.,p,a)
	check(a.hits==1,"low hurdle contact")
	a.immunity=0.
	p.air=3.5
	g.road.upper_contacts(g.road.HURDLES[1]-4.,g.road.HURDLES[1]+3.,p,a)
	check(a.hits==1,"jump clears hurdle")
	var last_at:=0.
	var longest:=0.
	for c in g.road.sky_cells:
		longest=maxf(longest,-c.position.z-last_at)
		last_at=-c.position.z
	var missed:=0
	for cell in g.road.sky_cells:
		if absf(cell.position.x-4.2)>=1.65:missed+=1
	check(missed>=15,"upper cells reward steering")
	for bar in g.road.HURDLES:
		check(is_equal_approx(g.road.energy_line(bar),4.2),"jump arc returns to centre")
	p.upper=true
	g.distance=g.road.HIGH+g.road.HURDLES[0]-80.
	g.speed=160.
	check(is_equal_approx(g.hud.jump_window(),.5),"hurdle warning tracks speed")
	p.upper=false
	g.distance=g.road.GAPS[0]-160.
	d.drafting=true
	check(is_equal_approx(g.hud.jump_window(),1.),"bridge warning survives draft")
	check(maxf(longest,g.road.SKY_LENGTH-last_at)/g.BASE_SPEED<2. and g.road.sky_cells.size()>=70,"sky line supply spacing")
	_pack_replay()

func _pack_replay() -> void:
	# Fixed key sequences, no AI steering. Measure reachability in the traffic
	# simulation separately from player survival and campaign transitions.
	for chapter in [0,1,2,3,-1]:
		if chapter<0:
			g.home()
			g.start_run()
			g._launch()
		else:
			g.begin_story(chapter)
			g._launch()
		_key(KEY_W,true)
		var d=g.traffic
		var gap:=0.
		var worst:=0.
		var high:=6
		var low:=1
		var samples:=0
		for i in 5400:
			if chapter>=0 and g.distance>=g.story.offset+g.Book.FINISH-6.: break
			var j:=i%480
			if j==0: _key(KEY_SHIFT,true)
			if j==10: _key(KEY_D,true)
			if j==44: _key(KEY_D,false)
			if j==90: _key(KEY_SPACE,true)
			if j==120: _key(KEY_A,true)
			if j==178: _key(KEY_A,false)
			if j==212: _key(KEY_SPACE,false)
			if j==308: _key(KEY_D,true)
			if j==346: _key(KEY_D,false)
			if j==380: _key(KEY_SHIFT,false)
			g.arcade.shields=3
			_step(1)
			high=mini(high,d.rank)
			low=maxi(low,d.rank)
			var nearby:=false
			for car in d.rivals:
				if not car.live or absf(car.deck-g.pilot.deck)>1.5: continue
				var ds:float=car.s-g.distance
				var dx:=absf(car.x-g.pilot.lateral)
				if (ds>8. and ds<d.WAKE_RANGE and dx<2.25) or (absf(ds)<6. and dx<6.5):
					nearby=true
			if nearby and g.pilot.air<1.:
				gap=0.
				samples+=1
			else: gap+=1./60.
			worst=maxf(worst,gap)
		for k in [KEY_W,KEY_SHIFT,KEY_SPACE,KEY_A,KEY_D]: _key(k,false)
		print("GRID chapter=",chapter+1," max gap=",worst," rank range=",high,"..",low," opportunities(frames)=",samples)
		check(worst>0. and high<low and samples>0,"overtakes and wake opportunities")

func _surface_checks() -> void:
	var d=g.traffic
	var a=g.arcade
	var p=g.pilot
	var speeds:=[]
	# Two unassisted approaches to the same outside rail.
	for velocity in [2.,24.]:
		_driving_stage(3)
		Input.action_press("gas")
		g.speed=g.BASE_SPEED
		g.distance=30410.
		g.road.advance(g.distance,0.,0.,0.)
		d.prev_s=g.distance
		for car in d.actors:
			d._retire(car)
			car.recovery=10.
		d.last=39600.
		var turn:float=g.road.course.curvature(g.distance)/g.Track.MAX_CURVATURE
		var side:float=-signf(turn)
		p.lateral=side*g.Track.LIMIT
		p.air=3.
		check(not g._hits_rail(turn),"no rail above deck")
		p.air=0.
		p.velocity=-side*2.
		check(not g._hits_rail(turn),"steering away clears rail")
		p.lateral-=side*.01
		p.velocity=side*velocity
		_step(1)
		speeds.append(g.speed)
		check(p.rail_lock>0. and p.contact_side==side and a.hits==0 and g.hud.note.contains("KM/H"),"rail feedback without shield damage")
		_step(1)
		check(g.speed>=speeds.back(),"rail impulse cannot repeat each tick")
	check(speeds[0]>speeds[1],"light rail brush retains more speed")
	for speed in [g.BASE_SPEED,216.,a.FLOW_SPEED]:
		g.begin_story(0)
		# The ramp reads the run speed when setting vertical launch velocity.
		g.speed=speed
		var e=d.actors[0]
		var start:float=g.distance
		d._place(e,&"hauler",start+11.,0.,false,0,true)
		e.live=true
		var gap:=11.
		var clear:=true
		var top:=0.
		for j in 85:
			p.maneuver(1./60.,0.,0.,speed,false,false,false,a,start)
			e.old_s=e.s
			gap-=speed*(1.-e.ratio)/60.
			e.s=start+gap
			d._resolve(e,start,0.,false)
			if absf(gap)<3.5 and p.air<2.7: clear=false
			top=maxf(top,p.air)
		# Cruise clears five metres. Above 210 m/s the launch impulse saturates.
		var peak:=5.03 if speed==g.BASE_SPEED else 5.84
		check(e.launched and clear and a.hits==0 and p.air==0. and absf(top-peak)<.06,"ramp roof clearance and landing at "+str(roundi(speed*3.6)))
	g.begin_story(0)
	a.energy=50.
	p.maneuver(.016,1.,0.,120.,false,true,false,a,g.distance)
	p.maneuver(.016,-1.,0.,120.,false,false,false,a,g.distance)
	check(p.side==1. and a.energy==40.,"countersteering cannot reverse a paid shift")
	g.begin_story(0)
	a.reward(&"slam",g.distance,0.)
	a.tick(.01,false,g.distance,0.)
	check(g.hud.speed_mode()=="SLAM BOOST","slam labelled separately")
	a.reward(&"gate",g.distance,0.)
	a.reward(&"slam",g.distance,0.)
	check(a.gate_time==a.GATE_SECONDS and g.hud.speed_mode()=="GATE BURST","slam does not truncate gate")
	g.begin_story(3)
	g.distance=g.story.offset+g.Book.PAD_STARTS[0]+10.
	p.lateral=4.2
	g._terrain(g.distance-2.)
	a.tick(.01,false,g.distance,p.lateral)
	check(g.hud.speed_mode()=="BOOST PAD","green pad supplies the burst")
	p.lateral=-4.2
	g.distance=30615.
	p.air=1.
	g._terrain(30613.)
	check(p.slide==0.,"no water contact in air")
	p.air=0.
	g._terrain(30613.)
	check(p.slide>0.,"water contact at road height")

# Isolate the two opposite bends of Rain Canyon. Leave the real steering,
# speed, road sweep and rail code running, without incidental traffic.
func _landing_setup(at:float,x:float,kmh:int) -> void:
	_key(KEY_W,false)
	g.begin_story(3)
	_key(KEY_W,true)
	var d=g.traffic
	for e in d.actors:
		d._retire(e)
		e.recovery=10.
	for item in d.items:
		item.active=false
		item.mesh.hide()
	d.next_id=g.Book.BOOK[3].size()
	d.next_gate=g.Book.BOOSTS[3].size()
	d.next_repair=g.Book.REPAIRS[3].size()
	g.distance=at
	g.speed=kmh/3.6
	g.road.advance(at,0.,x,0.)
	d.prev_s=at
	d.prev_x=x
	g.pilot.lateral=x
	g.arcade.energy=100.
	if kmh==950: g.arcade.flow_left=4.
	elif kmh==780:
		_key(KEY_SPACE,true)
		g.arcade.tap_nitro() # This fixture advances _drive directly without the grid.

func _landing() -> void:
	var p=g.pilot
	var d=g.traffic
	for peak in [30410.,30695.]:
		for kmh in [420,780,950]:
			for source in ["jump","slam","ramp"]:
				var at:float=peak-kmh/3.6*(.52 if source=="slam" else 1.)
				_landing_setup(at,0.,kmh)
				if source=="ramp":
					var truck=d.actors[0]
					d._place(truck,&"hauler",at+16.,0.,false,0,true)
					truck.lead=300.
				else:
					p.jump()
				var landed:=-1
				var took_off:=false
				var rail:=false
				var offset:=0.
				var peak_x:=0.
				for j in 110:
					if source=="slam" and j==25:
						# Exercise a steep forced landing without rebinding the gas pedal.
						p.dive=true
						p.rise=-34.
					_step(1)
					if p.air>0.: took_off=true
					if took_off and p.air==0. and landed<0:
						landed=j
						offset=p.lateral
					rail=rail or p.rail_lock>0.
					peak_x=maxf(peak_x,absf(p.lateral))
					if landed>=0 and j-landed>=36: break
				if kmh==780: _key(KEY_SPACE,false)
				print("LAND ",peak," ",kmh," ",source," tick ",landed," offset ",snappedf(offset,.01)," peak ",snappedf(peak_x,.01)," rail ",rail)
				check(landed>0 and not rail and peak_x<g.Track.LIMIT-.75 and g.arcade.hits==0,"stable "+source+" "+str(kmh)+" at "+str(peak))
			# W is throttle. A truck launches the hull. Steering into a turn
			# starts the automatic drift, which pays out at the bend exit.
			_landing_setup(peak-kmh/3.6,0.,kmh)
			p.jump()
			_step(58)
			var inward_key:=KEY_D if g.road.course.curvature(peak)>0. else KEY_A
			_key(inward_key,true)
			_step(1)
			check(p.air>0. and p.bank_level==0,"no midair bank "+str(kmh))
			_step(1)
			_key(inward_key,false)
			check(p.air==0. and absf(p.drift_turn)>0. and absf(p.drift_turn)<.17 and p.bank_time>0. and absf(p.lateral)<.15,"first tick drift %d at %d"%[kmh,peak])
			var charged:=false
			var released:=false
			var peak_drift:=0.
			var entry_ok:=true
			for j in 155:
				_step(1)
				if j<20:
					charged=charged or p.bank_level>0
					peak_drift=maxf(peak_drift,absf(p.drift_turn))
					entry_ok=entry_ok and absf(p.lateral)<1. and p.rail_lock==0.
				if p.release>0 and p.release_blend>0.:
					released=true
					break
			check(charged and peak_drift>.4 and entry_ok,"controlled entry %d at %d"%[kmh,peak])
			check(released and p.rail_lock==0.,"bank release %d at %d"%[kmh,peak])
			if kmh==780: _key(KEY_SPACE,false)
			_landing_setup(peak,0.,kmh)
			var direction:=signf(g.road.course.curvature(peak))
			var key:=KEY_D if direction>0. else KEY_A
			_key(key,true)
			_step(12)
			_key(key,false)
			check(direction*p.velocity>1. and p.lateral*direction>0.,"countersteering %d at %d"%[kmh,peak])
			if kmh==780: _key(KEY_SPACE,false)
	_landing_setup(31050.-950./3.6,0.,950)
	p.jump()
	_step(2)
	_step(60)
	check(p.air==0. and p.drift_turn==0. and p.air_drift==0. and p.bank_time==0.,"straight landing earns no drift charge")
	for side in [-1.,1.]:
		var at:float=(30410. if side>0. else 30695.)-264.
		_landing_setup(at,side*(g.Track.LIMIT-.04),950)
		var outward:=KEY_D if side>0. else KEY_A
		var inward:=KEY_A if side>0. else KEY_D
		p.velocity=side*31.
		_key(outward,true)
		p.jump()
		_step(2)
		_step(55)
		_key(outward,false)
		_step(4)
		check(p.air==0. and p.lateral*side>4. and absf(p.lateral)<g.Track.LIMIT-1.5 and p.rail_lock<=0.,"outside launch keeps its lane with shoulder room "+str(side))
		_key(inward,true)
		_step(10)
		check(p.velocity*side< -6. and absf(p.lateral)<g.Track.LIMIT-2.67,"steer in immediately after landing "+str(side))
		_key(inward,false)
		_step(112)
		check(p.landing==0. and p.landing_corner==0.,"landing load fully restored "+str(side))
		_landing_setup(30100.,0.,420)
		p.jump()
		_step(2)
		_key(outward,true)
		_step(23)
		_key(outward,false)
		_step(38)
		check(p.lateral*side>3. and p.lateral*side<4.8 and p.air==0.,"steering in flight chooses a new lane "+str(side))
	_landing_setup(30100.,0.,420)
	check(p.landing==0. and p.landing_corner==0.,"restart clears landing state")
	var barrier=d.actors[0]
	d._place(barrier,&"wall",g.distance+12.,0.,false,0)
	barrier.lead=300.
	_step(2)
	var body=barrier.wall.body
	var physical:Transform3D=PhysicsServer3D.body_get_state(body.get_rid(),PhysicsServer3D.BODY_STATE_TRANSFORM)
	check(physical.origin.distance_to(body.global_position)<.01,"moving barrier pose is current before the next sweep")
	_step(8)
	check(g.arcade.hits==1 and g.arcade.damage_source==&"wall","a real head-on barrier still hits")
	_key(KEY_W,false)

func _polish() -> void:
	var d=g.traffic
	var p=g.pilot
	var a=g.arcade
	g.begin_story(0)
	var s:float=g.distance
	var car=d.rivals[0]
	# A slow overtake spends several ticks alongside the player before the
	# rear-yield guard takes over. The actual closest side earns the pass.
	for shift in [false,true]:
		g.begin_story(0)
		d._place(car,&"racer",s+6.,-3.4,false,-1)
		car.live=true
		for i in range(5,-8,-1):
			p.dash=.15 if shift and i==0 else 0.
			p.side=1.
			car.old_s=car.s
			car.old_x=car.x
			car.s=s+i
			car.x=-2.89-.23*absf(i)
			d._resolve(car,s,0.,false)
		check(a.hits==0 and a.near_misses==1 and p.graze_side<0.,"one clean overtake on the left")
		check(a.energy==(50. if shift else 32.) and a.stop==.04,"closest approach sets shift bonus and freeze")
		for i in range(-6,8):
			car.old_s=car.s
			car.s=s+i
			d._resolve(car,s,0.,false)
		check(a.near_misses==1 and a.hits==0,"no delayed award on rival return")
	g.begin_story(0)
	d._place(car,&"racer",s+2.,2.9,false,-1)
	car.live=true
	car.s=s
	d._resolve(car,s,0.,false)
	car.old_s=car.s
	car.s=s+7.
	d._resolve(car,s,0.,false)
	check(a.near_misses==0,"backing out of a pass cannot farm near misses")
	g.begin_story(0)
	var truck=d.actors[0]
	d._place(truck,&"hauler",s+11.,0.,false,0,true)
	truck.live=true
	var gap:=11.
	var clear:=true
	var pressed:=false
	for i in 45:
		var pulse:bool=not pressed and p.air>.45
		pressed=pressed or pulse
		p.maneuver(1./60.,0.,0.,g.BASE_SPEED,false,false,pulse,a,s)
		truck.old_s=truck.s
		gap-=g.BASE_SPEED*(1.-truck.ratio)/60.
		truck.s=s+gap
		d._resolve(truck,s,0.,false)
		if absf(gap)<3.5 and p.air<2.7: clear=false
	check(pressed and clear and p.air==0. and a.hits==0 and a.chain==1,"early dive clears the hauler before slamming once")
	g.begin_story(0)
	p.air=.1
	p.rise=-23.
	p.dive=true
	for i in 7:
		p.maneuver(1./60.,0.,0.,a.FLOW_SPEED,false,false,false,a,s+i*a.FLOW_SPEED/60.)
	s+=6.*a.FLOW_SPEED/60.
	d.prev_s=s
	d._place(car,&"racer",s+7.,2.,false,-1)
	d._resolve(car,s,0.,false)
	check(a.takedowns==0,"slam does not travel thirty metres with the player")
	d._place(car,&"racer",p.wave_center.y,1.,false,-1)
	d._resolve(car,s,0.,false)
	check(a.takedowns==0,"late arrivals cannot be hit by fading shockwave")
	g.begin_story(0)
	s=g.distance
	for i in 2:
		var pursuer=d.rivals[i]
		d._place(pursuer,&"racer",s-18.,-3. if i==0 else 3.,false,-i-1)
		pursuer.live=true
		pursuer.pace=g.speed+24.
	g.hud._scan()
	check(g.hud.rear_strength.x>.5 and g.hud.rear_strength.y>.5 and g.hud.rear_colors[0]!=g.hud.rear_colors[1],"independent left and right closing cues")
	d.rivals[0].pace=g.speed-.1
	d.rivals[1].deck=8.
	g.hud._scan()
	check(g.hud.rear_strength==Vector2.ZERO,"ignore opening gaps and the other deck")
	g.begin_story(0)
	d._place(car,&"racer",s+8.,0.,false,-1)
	car.live=true
	g.hud._scan()
	check(g.hud.label=="RACER  01","nearby car carries its number on the ground")
	p.air=3.
	g.hud._scan()
	check(g.hud.label.is_empty(),"car below the jump cannot cover the cockpit")
	for id in [&"edge_left",&"edge_right"]:
		var clip:AudioStreamWAV=Audio.sounds[id]
		var pcm:=clip.data
		var l:=0
		var r:=0
		for j in range(0,pcm.size(),4):
			l+=absi(pcm.decode_s16(j))
			r+=absi(pcm.decode_s16(j+2))
		check(clip.stereo and mini(l,r)>0 and (l>2*r if id==&"edge_left" else r>2*l),"stereo impulse "+str(id))
	g.begin_story(3)
	p.lateral=-4.2
	g.distance=30608.
	var heard:int=Audio.heard.get(&"wash",0)
	for j in 8: g._terrain(g.distance-2.)
	check(Audio.heard.get(&"wash",0)==heard+1 and p.slide>0.,"one splash on entering standing water")
	p.jump()
	check(p.slide==0. and p.rise>0.,"leaving the surface clears hydroplaning")
	g.begin_story(0)
	s=g.distance
	d._place(truck,&"hauler",s+55.,0.,false,0,true)
	truck.live=true
	d._update_visuals(s,0.)
	var cue:Vector4=g.road.asphalt.get_shader_parameter("ramp_guide")
	check(is_equal_approx(cue.z,d.RAMP_CATCH) and cue.w>.9 and cue.y==55.-d.Art.RAMP_FOOT,"road light matches ramp width and entry")
	p.lateral=d.RAMP_CATCH+.01
	d._update_visuals(s,0.)
	cue=g.road.asphalt.get_shader_parameter("ramp_guide")
	check(cue.w<.5,"ramp shows when outside the catch zone")
	g.begin_story(4)
	check(g.road.asphalt.get_shader_parameter("ramp_guide")==Vector4.ZERO and p.impact_style==&"","retry clears contact effects")

func _contact() -> void:
	_surface_checks()
	_driving_stage(0)
	var d=g.traffic
	var a=g.arcade
	var p=g.pilot
	var s:float=g.distance
	var hulls:={}
	for car in d.rivals:
		var mesh:Mesh=car.shell.mesh
		var bounds:=mesh.get_aabb()
		check(not hulls.has(mesh) and mesh!=d.art.designs[&"racer"] and car.half==1.03 and car.depth==2.35 and
			maxf(absf(bounds.position.x),bounds.end.x)<=car.half+.02 and maxf(absf(bounds.position.z),bounds.end.z)<=car.depth+.001,
			"distinct hull fits rival contact envelope "+str(car.grid))
		hulls[mesh]=true
	var e=d.rivals[0]
	d._place(e,&"racer",s-6.,0.,false,-1)
	e.live=true
	e.s=s-2.
	d._resolve(e,s,0.,false)
	check(a.hits==0 and e.yielding,"rear approach yields")
	e.old_s=e.s
	e.s=s+1.
	d._resolve(e,s,0.,false)
	check(a.hits==0,"no delayed penalty during rear pass")
	d._place(e,&"racer",s-2.7,3.1,false,-1)
	e.live=true
	e.s=s-1.4
	e.x=2.15
	d._resolve(e,s,0.,false)
	check(e.yielding and a.hits==0,"clean rear-quarter repass yields")
	e.s=s+7.
	d._resolve(e,s,0.,false)
	check(not e.yielding,"rival is solid again after safely clearing the nose")
	check(not d.hull_contact(Vector2(1.95,-4.2),Vector2(1.95,-3.6),1.03,2.35),"tapered nose corner clears")
	check(d.hull_contact(Vector2(0.,-7.),Vector2(0.,7.),1.03,2.35),"sweep catches high speed crossing")
	# Offset into the hull. A wing-tip brush is tested separately below.
	d._place(e,&"racer",s,1.,false,-1)
	e.live=true
	p.air=1.55
	d._resolve(e,s,0.,false)
	check(a.hits==0,"airborne separation")
	p.air=0.
	d._resolve(e,s,0.,false)
	d._update_visuals(s,0.)
	check(a.hits==0 and a.rub_loss>.1 and a.rub_side<0. and e.root.visible,"rival impact pushes away, costs speed and car stays visible")
	var t:float=g.elapsed
	g._drive(.05)
	check(is_equal_approx(g.elapsed-t,.05),"rival impact has no contact freeze")
	# The upper deck is a left/right/left slalom. A clip costs energy
	# and scrubs speed without consuming a shield.
	for j in g.road.HURDLES.size():
		var bar:float=g.road.HURDLES[j]
		var side:=1. if j==1 else -1.
		g.begin_story(1)
		a.energy=50.
		p.lateral=4.2+side*1.71
		g.road.upper_contacts(bar-1.,bar+1.,p,a)
		check(a.hits==0 and a.rub_loss==0. and a.energy>50.,"clean slalom gate "+str(j))
		g.begin_story(1)
		a.energy=50.
		p.lateral=4.2-side*1.71
		g.road.upper_contacts(bar-1.,bar+1.,p,a)
		check(a.hits==0 and a.rub_loss>0. and a.energy==42.,"slalom gate clip "+str(j))
	g.begin_story(0)
	p.air=.1
	p.rise=-12.
	_step(4)
	check(p.compression<-.05,"landing compresses")
	_step(34)
	check(absf(p.compression)<.005,"landing settles")
	var speeds := []
	for dx in [0.,2.]:
		_driving_stage(0)
		Input.action_press("gas")
		g.speed=g.BASE_SPEED
		e=d.rivals[0]
		d._place(e,&"racer",g.distance+.5,dx,false,-1)
		e.live=true
		e.pace=g.BASE_SPEED
		_step(1)
		if dx==0.: check(a.hits==0 and a.shields==3 and e.touched and g.speed<g.BASE_SPEED*.8,"direct collision with a rival only costs speed")
		else: check(a.hits==0 and e.touched and p.contact_age>0. and g.speed<g.BASE_SPEED,"wing-tip contact scrubs speed without shield loss")
		speeds.append(g.speed*3.6)
		if DisplayServer.get_name()!="headless" and dx>0.:
			g._update_display()
			for i in 5: await RenderingServer.frame_post_draw
			var img:=get_viewport().get_texture().get_image()
			img.save_png(OS.get_environment("APPDATA")+"/contact.png")
			img.resize(800,450)
			img.save_png(OS.get_environment("APPDATA")+"/contact_small.png")
	print("CONTACT speeds ",speeds)
	check(speeds[1]>speeds[0]+60.,"glance retains more speed")
	_driving_stage(0)
	Input.action_press("gas")
	g.speed=g.BASE_SPEED
	var one=d.actors[0]
	var two=d.actors[1]
	d._place(one,&"wall",g.distance+4.,-7.,false,100)
	d._place(two,&"wall",g.distance+4.,0.,false,101)
	one.live=true
	two.live=true
	await get_tree().physics_frame
	_step(2)
	check(a.damage_source==&"wall" and two.touched and not one.touched,"only the swept barrier is hit")
	check(two.wall.body.visible,"wall remains visible at contact")

func _p0_frame(label:String) -> void:
	if DisplayServer.get_name()=="headless":return
	var holding_gas:=Input.is_action_pressed("gas")
	g.ui.open(&"")
	g._update_display()
	for i in 4: await RenderingServer.frame_post_draw
	# A window focus change can release the replay key while physics is paused.
	if holding_gas and not Input.is_action_pressed("gas"):
		print("Replay resumed W after capture: ",label)
		_key(KEY_W,true)
	var shot:=get_viewport().get_texture().get_image()
	check(shot.save_png(OS.get_environment("APPDATA")+"/"+label+".png")==OK,label)
	shot.resize(800,450)
	shot.save_png(OS.get_environment("APPDATA")+"/"+label+"_small.png")

func _driving_stage(city:int) -> void:
	g.begin_story(city)
	# These unit tests step _drive directly, so the countdown does not
	# receive physics ticks. Enter through the real green-light handler.
	if g.phase==g.Phase.COUNTDOWN: g._launch()

func _rolling_entry(station:float) -> void:
	_driving_stage(0)
	# Keep the real road, pedals and physics, but exclude wakes, currents and pickups.
	var d=g.traffic
	g.events.reset(false,-1,0.)
	g.distance=station
	g.road.advance(station,0.,0.,0.)
	d.prev_s=station
	for car in d.actors:
		d._retire(car)
		car.recovery=10.
	for item in d.items: item.active=false
	d.last=12000.
	g.speed=g.BASE_SPEED
	_key(KEY_W,true)

func _relay_drive() -> void:
	var n=g.night
	var visual:=DisplayServer.get_name()!="headless"
	for full in [false,true]:
		if full and visual: break
		if full: g.begin_express(3,true,0.)
		else: g.spotlight(7,true)
		if g.phase==g.Phase.COUNTDOWN: g._launch()
		var shots:={}
		var seen:=0
		var closest:=INF
		var farthest:=0.
		var passed:=true
		for tick in 24500:
			var i:int=n.cursor
			_step(1)
			if n.u<0.: continue
			if i<5:
				var e=g.traffic.rivals[i]
				var mark:Vector3=n.BEATS[7][i]
				var at:float=n.u-mark.x+mark.z
				var gap:float=e.s-g.distance
				if at>=0. and n.cursor==i:
					if n.guided>0.:
						closest=minf(closest,gap)
						farthest=maxf(farthest,gap)
					if n.progress>.23:
						seen|=1<<i
						passed=passed and e.root.visible and e.shell.mesh==g.traffic.art.GRID[i] and e.shell.material_override==null and e.air==0. and absf(e.root.transform.origin.distance_to(g.road.course.frame(e.s,e.x).origin)-1.04)<.08
				if visual and at>=-160.:
					for k:float in [-160.,65.,223.,360.]:
						var label:="lead_%d_%d"%[i,int(k)]
						if at<k or shots.has(label): continue
						shots[label]=true
						await _relay_frame(label)
			if visual:
				for k:float in [1345.,1420.,7400.,7810.,8060.,8410.]:
					var label:="finish_%d"%int(k)
					if n.u>=k and not shots.has(label):
						shots[label]=true
						await _relay_frame(label)
			if g.phase!=g.Phase.RUNNING: break
		print("RELAY full=",full," seen=",seen," hits=",n.hits," gap=",closest,"..",farthest," finish=",n.u," rank=",g.traffic.rank)
		check(seen==31 and passed,"five visible original road-level racers")
		check(n.hits==5 and n.feats==31 and n.won,"all five handoffs")
		check(closest>6. and farthest<g.traffic.WAKE_RANGE and farthest-closest>3.,"variable following distance")
		check(g.traffic.player_finish<INF,"relay reaches timed finish")
	if not visual: _relay_pedals()

func _relay_pedals() -> void:
	g.spotlight(7,false)
	if g.phase==g.Phase.COUNTDOWN: g._launch()
	var n=g.night
	var lead=g.traffic.rivals[0]
	_step(300)
	var released:=-1
	var gap:=0.
	var held:=0.
	Input.action_press("gas")
	for tick in 6500:
		var steer:float=n.steer()
		Input.action_release("left_bank")
		Input.action_release("right_bank")
		if absf(steer)>.001: Input.action_press("left_bank" if steer<0. else "right_bank",absf(steer))
		if released<0 and n.guided>110.:
			released=tick
			gap=lead.s-g.distance
			held=n.guided
			Input.action_release("gas")
		if released>=0 and tick==released+30:
			check(lead.s-g.distance>gap+2. and n.guided==held,"lifting opens the gap and pauses credit")
			Input.action_press("gas")
		_step(1)
		if g.phase!=g.Phase.RUNNING: break
	for action in ["gas","left_bank","right_bank"]: Input.action_release(action)
	check(released>=0 and n.hits==5 and n.feats==31,"late start, lift and rejoin with manual controls")

func _relay_frame(label:String) -> void:
	g._update_display()
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://"+label+".png")

func _wall_frame(test:String,frame:int) -> void:
	g._update_display()
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://wall_%s_%03d.png"%[test,frame])

func _sound_wall() -> void:
	var n=g.night
	var a=g.arcade
	var mark:float=n.BEATS[4][0].x
	var visual:=DisplayServer.get_name()!="headless"
	var nose:float=-g.pilot.shell.get_node("Monocoque").get_aabb().position.z
	if visual:
		for i in 4: await RenderingServer.frame_post_draw
	for test:String in ["tap","coast","early","lift","flow","empty","fast","last_tick"]:
		var entry:=320. if test=="fast" else 150.
		g.begin_story(2,false,2.*g.Book.LENGTH+n.Route.START+mark-entry,431)
		g.speed=a.STRIP_BOOST_SPEED if test=="fast" else g.BASE_SPEED
		a.energy=100.
		if test=="flow": a.flow_left=5.
		_key(KEY_W,true)
		var glass:int=Audio.heard.get(&"glass",0)
		var pressed:=false
		var clean:=true
		var hit:bool=test in ["tap","fast","last_tick"]
		var capture:bool=visual and test in ["tap","coast"]
		for frame in 240:
			var gap:float=mark-n.u-nose
			var now:bool=n.lit
			if test=="early": now=gap<110.
			if test=="last_tick": now=gap<=g.speed/60.
			if now and not pressed and test not in ["coast","flow"]:
				check(n.lit==(test!="early"),test+" press timing")
				pressed=true
				if test=="empty": a.energy=0.
				_key(KEY_SPACE,true)
				_key(KEY_SPACE,false)
			if test=="lift" and pressed and gap<58. and g.throttle: _key(KEY_W,false)
			_step(1)
			if capture and (gap<17. or frame%12==0): await _wall_frame(test,frame)
			if mark-n.u<=nose:
				print("WALL ",test," tick=",frame," nose=",nose," before=",gap," after=",mark-n.u-nose," boost=",a.mode)
				break
			clean=clean and n.cursor==0 and n.hits==0 and n.pulse==0. and n.gained==0 and Audio.heard.get(&"glass",0)==glass
		check(clean and n.cursor==1,test+" resolves on nose contact")
		check(n.hits==int(hit) and n.missed!=hit and (n.pulse>0.)==hit and n.gained==600*int(hit),test+" result on impact")
		check(Audio.heard.get(&"glass",0)==glass+int(hit),test+" sound on contact")
		if test=="flow": check(a.mode==&"flow","flow active at contact")
		if test=="early": check(a.mode==&"manual","early burst still active at contact")
		if test=="lift": check(g.tower.defiance==0,"an interrupted burst is not a late press")
		if not hit and not capture:
			_key(KEY_SPACE,true)
			_key(KEY_SPACE,false)
		for frame in 12:
			_step(1)
			if capture: await _wall_frame(test+"_after",frame)
		if capture: check((n.album.image!=null)==hit,test+" photo during shatter only")
		check(n.cursor==1 and not n.wall_tapped and n.hits==int(hit) and Audio.heard.get(&"glass",0)==glass+int(hit),test+" no delayed or duplicate shatter")
		_key(KEY_W,false)
	g.spotlight(4,true)
	for frame in 6000:
		_step(1)
		if n.cursor==n.target_count(): break
	check(n.hits==6 and n.feats==63,"demo must boost into all six walls")

func _shatter_film() -> void:
	_rolling_entry(3650.)
	g.start_grace=0.
	g.arcade.energy=100.
	g.ui.open(&"")
	var d=g.traffic
	for i in 3:
		var e=d._free()
		d._place(e,[&"wall",&"hauler",&"patrol"][i],g.distance+[74.,180.,286.][i],0.,false,1)
		e.lead=240.
	for tick in 148:
		if tick>=12 and g.arcade.nitro_left<=0. and g.arcade.energy>0. and d.next_wreck<3:
			g.arcade.tap_nitro()
		_step(1)
		if DisplayServer.get_name()!="headless":
			g._update_display()
			await RenderingServer.frame_post_draw
	_key(KEY_W,false)
	print("Impacts ",d.next_wreck," hits ",g.arcade.hits," station ",g.distance," lateral ",g.pilot.lateral)
	check(g.arcade.hits==0 and d.next_wreck==3,"three successive nitro impacts")

func _nitro_contacts() -> void:
	var d=g.traffic
	var a=g.arcade
	for kind in [&"wall",&"hauler",&"patrol",&"racer",&"laser"]:
		_rolling_entry(3650.)
		g.start_grace=0.
		a.energy=70.
		var e=d._free()
		d._place(e,kind,g.distance+(4. if kind==&"wall" else 9.),0.,false,1)
		if kind==&"laser": e.x=0.
		g.road.advance(g.distance,0.,0.,0.)
		_key(KEY_SPACE,true)
		_key(KEY_SPACE,false)
		var clean:=true
		for i in 6:
			var s:float=g.distance
			var v:float=g.speed
			_step(1)
			if kind==&"wall" and i==0: check(not e.active,"wall breaks on first nitro tick")
			var travel:float=g.speed/60./g.road.course.metric(s,g.pilot.lateral)
			if g.speed<v or g.distance-s<travel-.001 or a.stop>0.: clean=false
		var cleared:bool=e.active and absf(e.shove_speed)>0. if kind==&"racer" else not e.active and g.pilot.shards>0.
		check(clean and a.mode==&"manual" and a.hits==0 and a.shields==3 and cleared,"nitro through "+str(kind))
		if kind!=&"racer":
			var fx=d.wrecks[0]
			check(fx.visible and fx.flash.light_energy>0. and fx.pieces.visible,"impact flash and debris "+str(kind))
			if mode=="hyper_shatter":
				g.ui.open(&"")
				g._update_display()
				for frame in 4: await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("user://impact_%s.png"%kind)
			_step(5)
			var left:=false
			var right:=false
			for part:MeshInstance3D in fx.pieces.get_children():
				var center:Vector3=part.transform*part.get_meta("pivot")
				if center.x< -2.: left=true
				if center.x>2.: right=true
			check(left and right,"debris clears both sides "+str(kind))
			_step(40)
			check(not fx.visible,"debris expires "+str(kind))
		_key(KEY_W,false)
	for charge in [0.,2.]:
		_rolling_entry(3650.)
		g.start_grace=0.
		a.energy=charge
		_key(KEY_SPACE,true)
		_key(KEY_SPACE,false)
		_step(6)
		var wall=d._free()
		d._place(wall,&"wall",g.distance+9.,0.,false,1)
		g.road.advance(g.distance,0.,0.,0.)
		_step(5)
		check(a.hits==1 and a.shields==2,"wall damages after empty or spent nitro "+str(charge))
		_key(KEY_W,false)

func _p0() -> void:
	var p=g.pilot
	var a=g.arcade
	var d=g.traffic
	_driving_stage(0)
	for i in 100:p.update_bank(true,0.,0.,117.,1./60.)
	check(p.bank_level==0,"straight cannot bank")
	p.lateral=g.Track.LIMIT-1.5
	for i in 37:p.update_bank(true,0.,.7,117.,1./60.)
	check(p.bank_level==3,"inside line reaches tier three early on the widened road")
	p.strike(-1.,1.)
	check(p.bank_level==0 and p.launch_time==0.,"impact drops charge")
	var road=g.road.course
	# Three entry distances on the same right bend. Turn in briefly, then
	# straighten the stick. The curvature threshold releases the charge.
	for tier in range(1,4):
		_rolling_entry([0.,4580.,4545.,4490.][tier])
		_key(KEY_D,true)
		_step(6)
		_key(KEY_D,false)
		var early:=false
		for tick in 80:
			if road.turn_at(g.distance,p.lateral)<p.DRIFT_MIN_TURN*g.Track.MAX_CURVATURE: break
			_step(1)
			if p.release!=0: early=true
		check(not early and p.bank_level==tier and p.drift_turn>0. and p.dash==0.,"bank "+str(tier))
		if tier==3:await _p0_frame("drift")
		var before:float=g.speed
		if tier==2:
			# The last two full ticks are frozen. Re-gripping the steering
			# during hitstop must not discard or duplicate the pending exit.
			a.stop=.04
			_step(1)
			_key(KEY_D,true)
			_step(1)
			check(p.release==0 and p.bank_level==tier and g.speed==before,"hitstop preserves charge")
		_step(1)
		if tier==2: _key(KEY_D,false)
		print("EXIT ",tier," ",g.speed*3.6," KM/H")
		check(p.release==tier and is_equal_approx(g.speed-before,[0.,15.,27.,42.][tier]) and p.bank_level==0 and a.nitro_left==0.,"release "+str(tier))
		var repeated:=false
		var peak:=0.
		var widest:=0.
		# Sample the whole camera response, including the 112 ms ramp and recovery.
		for tick in 25:
			_step(1)
			if p.release!=0: repeated=true
			peak=maxf(peak,g.camera.launch)
			widest=maxf(widest,g.camera.fov)
			if tier==3 and tick==6: await _p0_frame("exit")
		check(is_equal_approx(peak,[0.,.54,.77,1.][tier]) and widest>75.,"tiered camera pull "+str(tier))
		check(not repeated and p.bank_level==0,"single impulse "+str(tier))
		check(g.camera.launch==0. and is_equal_approx(g.camera.fov,75.),"camera recovers "+str(tier))
		_key(KEY_W,false)
	_driving_stage(0)
	var both:=0
	var accurate:=true
	for k in range(1,road.RENDER_SAMPLES):
		var bend:float=road.ribbon[k*3].w
		if bend>.35:both|=1
		if bend<-.35:both|=2
		accurate=accurate and absf(road.curvature((road.anchor+k)*road.STEP)/road.MAX_CURVATURE-bend)<.0001
	check(accurate and both==3,"opposite S bends use local road curvature")
	_rolling_entry(g.Book.START)
	a.energy=100.
	var heard:int=Audio.heard.get(&"sonic_boom",0)
	_key(KEY_SPACE,true)
	_key(KEY_SPACE,false)
	_step(59)
	check(p.supersonic and p.sonic_wave>0. and Audio.heard.get(&"sonic_boom",0)==heard+1,"threshold boom")
	await _p0_frame("sonic")
	_step(6)
	_key(KEY_SPACE,true)
	_key(KEY_SPACE,false)
	_step(1)
	check(p.supersonic and Audio.heard.get(&"sonic_boom",0)==heard+1,"boom hysteresis")
	var e=d.rivals[0]
	d._place(e,&"racer",g.distance+4.,p.lateral,false,-1)
	e.live=true
	e.pace=g.speed-28.
	var kills:int=a.takedowns
	_step(1)
	check(a.takedowns==kills+1 and d.wrecks[0].style==&"ram" and a.hits==0,"manual ram")
	_step(10)
	check(d.wrecks[0].visible and d.wrecks[0].pieces.get_child_count()==12,"twelve rigid fragments")
	check(g.speed*3.6>=750.,"ram retains velocity")
	await _p0_frame("ram")
	_key(KEY_W,false)
	_step(40)
	check(not d.wrecks[0].visible,"fragment recycling")
	g.begin_story(0)
	p.update_sonic(true,216.)
	a.mode=&"manual"
	e=d.actors[0]
	d._place(e,&"hauler",g.distance+2.,p.lateral,false,2)
	d._resolve(e,g.distance,p.lateral,false)
	check(a.hits==1 and a.takedowns==0,"heavy remains solid")
	g.begin_story(0)
	p.air=.1
	p.rise=-23.
	p.dive=true
	p.maneuver(1./60.,0.,0.,g.speed,false,false,false,a,g.distance)
	e=d.rivals[1]
	d._place(e,&"racer",g.distance+5.,3.,false,-2)
	d._resolve(e,g.distance,p.lateral,false)
	check(a.takedowns==1 and d.wrecks[0].style==&"slam","slam scatters")
	for id in [&"slingshot",&"sonic_boom",&"scrape"]:
		var sound:AudioStreamWAV=Audio.sounds[id]
		check(sound.get_length()>.3 and Audio.files[id]=="res://assets/audio/%s.wav"%id and sound.data.count(0)<sound.data.size()/2,"sampled "+id)

func _p1() -> void:
	var a=g.arcade
	var d=g.traffic
	_driving_stage(0)
	for key in Audio.MUSIC:
		var master:AudioStream=Audio.sounds[key]
		check(master is AudioStreamOggVorbis and master.loop,"original loop "+key)
	for i in 30:a.reward(&"cell",g.distance,0.)
	check(a.focus==0. and a.flow_left==0.,"cells alone cannot trigger")
	var p=g.pilot
	p.air=.12
	p.rise=-10.
	p.maneuver(.02,0.,0.,118.,false,false,false,a,g.distance)
	check(a.focus==0.,"empty jump gives no flow")
	p.air=.85
	p.rise=-10.
	var first_bar:float=g.road.HURDLES[0]
	g.road.upper_contacts(first_bar-1.,first_bar+1.,p,a)
	p.maneuver(.1,0.,0.,118.,false,false,false,a,g.distance)
	check(a.focus==12. and not p.cleared_jump,"clean hurdle landing gives flow once")
	a.reset()
	for kind in [&"near",&"shift_near",&"kill",&"near",&"apex"]:a.reward(kind,g.distance,0.)
	check(a.flow_left==8. and a.flow_count==1 and a.focus==0.,"skill sequence activates once")
	for car in d.actors:
		d._retire(car)
		car.recovery=12.
	for item in d.items:item.active=false
	d.last=12000.
	a.energy=0.
	g.speed=g.BASE_SPEED
	_key(KEY_W,true)
	_step(62)
	_key(KEY_W,false)
	print("FLOW ",g.speed*3.6," km/h  remaining ",a.flow_left," energy ",a.energy)
	check(g.speed>=250. and a.energy==0. and Audio.decks[Audio.current].stream==Audio.sounds[&"drive"],"automatic 900+ rush, original music, zero boost")
	await _p0_frame("flow")
	var old:float=a.flow_left
	a.reward(&"near",g.distance,0.)
	check(a.flow_left>old and a.flow_left<=8.,"extension capped")
	g.pause_run()
	var remain:float=a.flow_left
	await get_tree().process_frame
	check(a.flow_left==remain and Audio.frozen,"pause suspends flow")
	g.resume_run()
	var car=d.rivals[0]
	d._place(car,&"racer",g.distance+1.,1.92,false,-1)
	d._resolve(car,g.distance,0.,false)
	check(a.takedowns==2 and a.hits==0,"flow side contact breaks light rival")
	a.damage(&"wall",g.distance,0.,0.)
	check(a.focus==0. and a.flow_left==0. and Audio.drop>0.,"damage ends rush and ducks score")
	a.reset()
	a.build_flow(100.,0.,0.)
	for i in 481:a.tick(1./60.,false,0.,0.)
	check(a.flow_left==0. and a.mode==&"","natural expiry")
	g.begin_story(4)
	a.build_flow(100.,0.,0.)
	a.tick(.01,false,0.,0.)
	check(a.mode!=&"manual","flow cannot fire boss lock")
	a.tick(.01,true,0.,0.)
	check(a.mode==&"manual","boss lock remains manual")
	for id in 5:
		_driving_stage(id)
		check(a.focus==0. and a.flow_left==0.,"chapter reset "+str(id))
		var station:float=[4370.,12250.,26080.,32080.,41000.][id]
		while not g.boss() and g.distance+5.<station:
			g.distance+=5.
			g.road.advance(g.distance,1.,0.,1.)
			a.immunity=1.
			d.advance(g.distance,0.,g.BASE_SPEED,1.,5./g.BASE_SPEED,false)
		g.pilot.reset()
		a.reset()
		g.hud.reset_feedback()
		g.distance=station
		g.road.advance(station,g.world_time,0.,1.)
		d.prev_s=station
		d.prev_x=0.
		g.elapsed=[7.42,23.,55.,7.5,7.52][id]
		if id==1:
			g.pilot.upper=true
			g.pilot.lateral=4.2
		if id==4:
			g.eclipse.age=11.
			g.eclipse._start()
		for i in 12:
			_step(1)
			g._update_display()
		check(g.spectacle.groups[id].visible,"stage cue "+str(id))
		await _p0_frame("chapter"+str(id+1))
		g.elapsed=14.
		g._update_display()
		check(not g.spectacle.groups[id].visible,"clear course after cue "+str(id))
		g.elapsed=23.
		g._update_display()
		check(g.spectacle.groups[id].visible,"next cue "+str(id))
	g.home()
	g._update_display()
	check(Audio.decks[Audio.current].stream==Audio.sounds[&"menu"] and not g.spectacle.groups[4].visible,"menu cleanup")

func _music() -> void:
	var idx:=AudioServer.get_bus_index("Music")
	var capture:=AudioEffectCapture.new()
	capture.buffer_length=28.
	AudioServer.add_bus_effect(idx,capture)
	g.begin_story(0)
	Audio.music(&"drive",.05,1.,24.)
	g.ui.open(&"")
	var deck:AudioStreamPlayer=Audio.decks[Audio.current]
	var playback:=deck.get_stream_playback()
	for lane in [2,0,1,3,4,2]:
		g.pilot.lateral=g.Track.lane_x(lane)
		for j in 10: g._drive(1./60.)
		await get_tree().create_timer(1.).timeout
		check(deck.stream==Audio.sounds[&"drive"] and deck.pitch_scale==1. and deck.get_stream_playback()==playback,"original continues at position "+str(lane))
	var frames:=capture.get_buffer(capture.get_frames_available())
	AudioServer.remove_bus_effect(idx,AudioServer.get_bus_effect_count(idx)-1)
	var wav:=AudioStreamWAV.new()
	wav.mix_rate=int(AudioServer.get_mix_rate())
	wav.format=AudioStreamWAV.FORMAT_16_BITS
	wav.stereo=true
	var pcm:=PackedByteArray()
	pcm.resize(frames.size()*4)
	var peak:=0.
	for i in frames.size():
		peak=maxf(peak,maxf(absf(frames[i].x),absf(frames[i].y)))
		for j in 2:pcm.encode_s16(i*4+j*2,roundi(clampf(frames[i][j]*.72,-1.,1.)*32767.))
	wav.data=pcm
	print("CAPTURE ",frames.size()," ",peak)
	check(capture.get_discarded_frames()==0 and peak>.015 and wav.save_to_wav(OS.get_environment("APPDATA")+"/music.wav")==OK,"runtime music bus")
