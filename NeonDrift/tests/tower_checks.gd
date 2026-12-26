extends Node
## Run with --headless --fixed-fps 60 -- --check=tower, using an isolated APPDATA.
var mode: String
@onready var g = get_parent()
@onready var t = g.tower
var failed := 0
var checks := 0
var played: Array[StringName] = []
var frame := 0
var music_tap:AudioEffectCapture
var music_bus := -1
var quietest := 0.
var chapter := -1
var finish_rank := 0
var link_finishes := {}
var results: Array[StringName] = []
var route_age := -1.
var under_age := -1.
var distances: Array[float] = []
var original_light := false
var switched_light := false
var live_draft := false
var outer_legs:=0
var last_mission:=-1
var outer_lines:=0
var outer_silence:=0.
var longest_gap:=0.
const DT := 1./60.

func _ready() -> void:
	Audio.cue.connect(_heard)
	if mode=="tower_film":
		set_physics_process(false)
		if DisplayServer.get_name()!="headless":
			music_bus=AudioServer.get_bus_index(&"Music")
			music_tap=AudioEffectCapture.new()
			music_tap.buffer_length=1.5
			AudioServer.add_bus_effect(music_bus,music_tap)
		return
	set_process(false)
	if mode=="tower_take":
		supply_take=OS.get_cmdline_user_args().has("--freight-take")
		process_physics_priority=-20
		return
	set_physics_process(false)
	g.set_physics_process(false)
	call_deferred("_test")

func _outer_film(dt:float) -> void:
	var leg=t.outer
	if leg.race<0 or not leg.started or leg.race!=outer_legs: return
	if g.phase==g.Phase.RUNNING:
		outer_silence=outer_silence+dt if Audio.radio_left<=0. else 0.
		longest_gap=maxf(longest_gap,outer_silence)
	elif g.phase==g.Phase.CROSS:
		print("OUTER FILM race=",leg.race," calls=",outer_lines," max_silence=",snappedf(longest_gap,.01)," mission=",leg.mission)
		check(leg.mission in leg.POOLS[leg.race] and leg.mission!=last_mission,"compatible challenge without adjacent repeat "+str(leg.race))
		last_mission=leg.mission
		if leg.mission==leg.PHOTO:
			check(leg.settled and outer_lines==0,"photo challenge stays silent")
		else: check(leg.settled and outer_lines>=4 and longest_gap<30.,"challenge and radio through the finish "+str(leg.race))
		outer_legs+=1
		outer_lines=0
		outer_silence=0.
		longest_gap=0.

# Measure elapsed gameplay time to real drawn objects, not just the
# predicted ETA. The headless film uses the same draw flags as capture.
var lead_call:StringName
var lead_target:StringName
var lead_at:=-1.
var lead_count:=0
var layouts:={}
var lead_max:=0.

func _watch(id:StringName) -> void:
	var target:StringName
	match id:
		&"drop_l",&"drop_r": target=&"cargo"
		&"link_grid",&"link_rain": target=&"ramp"
		&"link_flux": target=&"deck"
		&"link_uv": target=&"gate"
		&"upper_call",&"retake",&"radio_03": target=&"viaduct"
		&"gap",&"gap_ok",&"gap_short",&"gap_400",&"gap_600",&"gap_ok_400",&"gap_ok_600",&"gap_200",&"gap_ok_200": target=&"diamonds"
		_:
			if t.outer.pending_take!=id: return
			match t.outer.pending_base:
				&"miles_chime",&"miles_ground",&"miles_short": target=&"diamonds"
				&"miles_high",&"miles_thrusters",&"miles_decide",&"miles_below": target=&"deck"
				&"miles_lastnote",&"miles_stamp",&"ling_miles_box",&"miles_waybill",&"miles_noink": target=&"ramp"
				&"miles_drums": target=&"truck"
				&"miles_beat_c",&"miles_beat_e",&"miles_glass_gaps": target=&"gate"
	if target==&"": return
	check(lead_call==&"","previous target appeared before "+str(id))
	lead_call=id
	lead_target=target
	lead_at=g.elapsed

func _watch_visible() -> void:
	if lead_call==&"": return
	var seen:=false
	match lead_target:
		&"cargo": seen=g.events.carrier.cargo[0].visible
		&"viaduct": seen=g.road.flyover.visible
		&"diamonds": seen=g.flight.shown>0 and g.flight.gems[0].visible
		_:
			for e in g.traffic.actors:
				if not e.active or not e.live or e.anchor<g.distance or not e.root.visible: continue
				if lead_target==&"gate" and e.portal: seen=true
				if lead_target==&"deck" and e.express_ramp and g.flight.deck.visible: seen=true
				if e.anchor-g.distance>g.Track.SIGHT_DISTANCE: continue
				if lead_target==&"truck" and e.kind==&"hauler": seen=true
				if lead_target==&"ramp" and e.ramp_truck and e.ramp.visible: seen=true
	var delay:float=g.elapsed-lead_at
	if not seen and delay<=2.: return
	print("REVEAL ",lead_call," dt=",snappedf(delay,.001)," frame=",Engine.get_process_frames()," seen=",seen)
	check(seen and delay>=0. and delay<=2.,"visual within two seconds of "+str(lead_call))
	lead_count+=1
	lead_max=maxf(lead_max,delay)
	lead_call=&""

func _process(_delta:float) -> void:
	_watch_visible()
	if g.story.active and not g.story.link and g.events.active:
		layouts[g.events.active.kind]=true
	frame+=1
	_outer_film(_delta)
	if g.story.link and g.phase==g.Phase.CROSS and not link_finishes.has(g.story.chapter):
		var i:int=g.story.chapter
		link_finishes[i]=g.elapsed
		check(g.traffic.next_id==g.Book.LINK_BOOK[i].size(),"all express encounters scheduled "+str(i))
		check(g.flight.fast_lanes>0,"express lane reachable "+str(i))
	if g.story.chapter==3 and g.story.cross_time>0. and finish_rank==0: finish_rank=g.traffic.rank
	if g.story.chapter==3 and t.bluff!=t.NONE:
		var lamp:int=g.vistas.river.guide_side
		if g.distance>37500. and g.distance<38550. and lamp==-t.bluff and g.traffic.guide_side==lamp: original_light=true
		if t.chosen==t.bluff and lamp==t.chosen and g.traffic.guide_side==lamp:
			switched_light=true
			if g.traffic.following_guide: live_draft=true
	if g.story.chapter!=chapter:
		chapter=g.story.chapter
		print("FILM chapter=",chapter+1," frame=",frame)
	if music_tap and music_tap.get_frames_available()>=AudioServer.get_mix_rate()/4:
		var samples:=music_tap.get_buffer(music_tap.get_frames_available())
		var peak:=0.
		for sample in samples: peak=maxf(peak,sample.length_squared())
		var db:=linear_to_db(sqrt(peak))
		if frame>12: quietest=minf(quietest,db)
		if frame%120<10: print("MUSIC frame=",frame," dB=",snappedf(db,.1)," track=",Audio.decks[Audio.current].get_meta("sound"))
	if g.arcade.destroyed or g.ui.page==&"summary" and g.ui.age>=5.:
		var score:int=g.story.link_points
		var duration:float=g.story.link_seconds
		for row in g.story.rows:
			score+=row.points
			duration+=row.time
		print("PREVIEW CHECKS count=",lead_count," max=",snappedf(lead_max,.001))
		check(lead_count>=8 and lead_call==&"","watched key navigation targets")
		check(link_finishes.size()==4 and g.story.link_seconds>0. and g.story.link_points>0,"all four city links finished")
		check(outer_legs==8,"all eight extended routes measured")
		check(score==g.story.total and absf(duration-g.story.seconds)<.001,"combined time and score")
		for id in g.Book.LINK_CUES: check(played.count(id)==1,"one link introduction "+str(id))
		check(g.ui.page==&"summary" and g.story.rows.size()==5 and g.eclipse.hp==0,"all five chapters to summary")
		check(Audio.misses==0 and Audio.heard.has(&"ending") and Audio.heard.has(&"radio_12"),"dawn theme and final line")
		check(route_age>=1.35 and route_age<=2.45 and under_age>=1.6 and under_age<2.5,"observed both decisions before reacting")
		check(distances.size()==2 and distances.max()<=5.,"both broken spans announced within one physics step")
		check(played.has(&"take_start") and played.has(&"take_one") and played.has(&"take_middle"),"player finishes the recording on the middle road")
		check(played.has(&"retake") and played.has(&"take_two") and played.has(&"take_under"),"failed retake at the viaduct")
		if layouts.has(g.events.GRID):
			check(played.has(&"count_in") and (played.has(&"count_go")!=played.has(&"count_jump")),"one countdown result after the blackout")
		elif layouts.has(g.events.OMEN):
			check(played.has(&"omen_back") and not played.has(&"black_grid"),"the phantom replaces the blackout")
		check(played.has(&"book_r") and played.has(&"bluff_l") and played.has(&"cover_l") and t.memory.get("route",2)==0,"the pilot obeyed the bluff")
		check(original_light and switched_light and live_draft,"courier changes sides and new slipstream is usable")
		check(played.count(&"admit")==1 and t.memory.get("cover",false),"Lan admits the bluff in private")
		check(played.has(&"check_in") and played.has(&"last_race"),"the opening still sets up the final race")
		check(played.count(&"pack_draft")<=1,"convoy lesson at most once, only if a rival was in reach")
		var introductions:=[[&"ride_glow"],[&"drop_l",&"drop_r"],[&"pulse_l",&"pulse_r"],[&"cargo_ship"]]
		introductions.append([&"lift_l",&"lift_r"] if layouts.has(g.events.BRIDGE) else [&"fall_dive"])
		introductions.append([&"black_grid"] if layouts.has(g.events.GRID) else [&"omen_center"])
		for choices in introductions:
			var count:=0
			for id in choices: count+=played.count(id)
			check(count==1,"one first encounter "+str(choices))
		check(played.count(&"ling_leads")+played.count(&"ling_chases")+played.count(&"ling_leads_alt")+played.count(&"ling_chases_alt")==1,"one call from the freight pilot")
		check(played.count(&"yan_leads")+played.count(&"yan_chases")+played.count(&"yan_leads_alt")+played.count(&"yan_chases_alt")==1,"one call from the rookie")
		check(finish_rank==g.story.rows[3].rank and results.size()==8 and results.size()==g.story.places.size() and played.count(&"outtake")==1,"one result per city and express race plus the actual spoiled take")
		check(played.count(&"passenger")==1 and played.has(&"tape_save") and played.slice(-3)==[&"passenger",&"radio_12",&"outtake"],"pilot kept the tape for the credits")
		if music_tap:
			check(quietest> -60. and music_tap.get_discarded_frames()==0,"continuous score")
			AudioServer.remove_bus_effect(music_bus,AudioServer.get_bus_effect_count(music_bus)-1)
		print("FILM COMPLETE frames=",frame," calls=",played.size()," minimum_music_peak_db=",quietest," failures=",failed)
		set_process(false)
		get_tree().quit(failed)

var supply_take:=false
var cargo_heard:=-1

func _delivery_drive() -> void:
	Input.action_press("gas")
	var lane:float=5.
	if g.story.link:
		lane=0.
		if g.distance>4820.: lane=-4.2
		if t.heard.has(&"freight_comeback") or t.heard.has(&"freight_paid") or t.heard.has(&"freight_switch"):
			if cargo_heard<0: cargo_heard=frame
			if frame>cargo_heard+(226 if t.heard.has(&"freight_switch") else 560) and Audio.radio_left<=0.:
				check(t.memory.get("first_load",-1)==0 and t.jokes.has(&"freight_call"),"returning ferry after missing the first load")
				check(t.supplies.spare or t.heard.has(&"spare_used") or t.heard.has(&"freight_switch"),"delivery is resolved")
				print("TAKE END ",frame," ",played)
				set_physics_process(false)
				Audio.finish_capture()
				return
		if OS.get_cmdline_user_args().has("--swerve"):
			if g.distance>2460. and g.distance<3670.: lane=-4.2
			elif g.distance>=3670. and g.distance<5030.: lane=4.2
	elif g.distance>6960.:
		lane=0.
	var turn:=clampf((lane-g.pilot.lateral)*.48-g.pilot.velocity*.023,-1.,1.)
	Input.action_release("left_bank")
	Input.action_release("right_bank")
	if absf(turn)>.01: Input.action_press("left_bank" if turn<0. else "right_bank",absf(turn))
	if g.phase in [g.Phase.CRASH,g.Phase.RESULTS] or (g.story.link and g.distance>8000.):
		print("TAKE FAIL ",g.distance," ",played)
		set_physics_process(false)
		get_tree().quit(1)
	frame+=1

func _physics_process(_dt:float) -> void:
	if supply_take:
		_delivery_drive()
		return
	if frame==0: Input.action_press("gas")
	if frame==166: Input.action_press("right_bank")
	if frame==264: Input.action_release("right_bank")
	if frame==818:
		check(t.chosen==1 and &"gold" in played and &"left" in played and &"blue_full" in played,"right bridge take")
		print("TAKE ",played)
		if failed: get_tree().quit(1)
		else: Audio.finish_capture()
	frame+=1

func _heard(id:StringName) -> void:
	if not Audio.TOWER.has(id): return
	played.append(id)
	if mode!="tower_film": return
	_watch(id)
	if id==&"pack_draft":
		var gaps:=[]
		for rival in g.traffic.rivals: gaps.append(roundi(rival.s-g.distance))
		print("PACK CALL rank=",g.traffic.rank," gaps=",gaps," energy=",roundi(g.arcade.energy))
		check(g.traffic.rank>1 and g.arcade.energy<90. and g.traffic.can_suggest_draft(g.distance,g.speed),"convoy call matches a reachable rival")
	if t.outer.started and ("miles_" in str(id) or id in [&"live_snap",&"live_miss",&"live_flash",&"live_shot"]): outer_lines+=1
	if g.phase==g.Phase.CROSS:
		var row:Dictionary=g.story.pending
		var base:=StringName(["grid_","haul_","uv_","rain_"][row.chapter]+str(row.rank))
		if row.chapter==3 and row.rank==1: base=&"line_snatch"
		if g.story.link: base=StringName(["wind_","port_","prism_","dawn_"][row.chapter]+str(row.rank))
		if g.story.link and row.chapter==3: base=&"radio_06" if row.rank==1 else &"exit_behind"
		var first:bool=id in [&"line_sweep",&"line_snatch",&"line_twice",&"line_triple",&"line_back",&"line_again",&"line_four",&"line_perfect"]
		var second:bool=id in [&"line_lost",&"line_close",&"line_broke"]
		print("BOARD ",g.story.places," call=",id)
		check(g.story.places.size()==results.size()+1 and g.story.places.back()==row.rank,"one call in finishing order")
		check(id==base or (row.rank==1 and first) or (row.rank==2 and second),"radio agrees with locked rank "+str(row.rank))
		check(g.story.cross_time>.5 and Audio.radio_left<=0.,"wait for flash and previous speech")
		results.append(id)
	var road=g.events
	if id in [&"drop_l",&"drop_r"]:
		check(road.active!=null and road.active.kind==road.DROP and road.carrier.broadcast and (road.carrier.lane<0.)==(id==&"drop_l"),"announce the delivery lane while the ferry is in view")
	if id in [&"lift_l",&"lift_r"]:
		check(road.active!=null and road.active.kind==road.BRIDGE and (road.active.side<0.)==(id==&"lift_l"),"announce the fast deck")
	if id in [&"pulse_l",&"pulse_r"]:
		check(road.works.wave.visible and (road.works.lane<0.)==(id==&"pulse_l"),"announce the open side of the pulse wall")
	if id==&"black_grid": check(road.works.fade>.6,"react after lights go out")
	if id in [&"real_l",&"real_r"]:
		check((g.eclipse.gate_x<0.)==(id==&"real_l") and g.eclipse.ring_time-g.eclipse.beat>=2.6,"truthful ring with sufficient lead")
	if id==&"cargo_ship": check(road.works.titan.visible,"freighter is in the scene")
	if id in [&"middle",&"take_middle"]: route_age=g.elapsed-t.committed_at
	if id in [&"bridge",&"lower",&"take_under"]: under_age=g.elapsed-t.committed_at
	if id in [&"take_middle",&"take_under",&"middle",&"lower",&"bridge",&"middle_lost",&"radio_06",&"exit_behind"]:
		print("DECISION ",id," after=",snappedf(g.elapsed-t.committed_at,.01)," rank=",g.traffic.rank)
	if String(id).begins_with("gap") and id!=&"gap_short":
		var metres:=800 if id in [&"gap",&"gap_ok"] else String(id).split("_")[-1].to_int()
		var at:float=g.road.GAPS[1 if String(id).begins_with("gap_ok") else 0]
		distances.append(absf(at-17.-g.distance-metres))

func check(ok:bool,label:String) -> void:
	checks+=1
	if not ok: failed+=1
	print("PASS " if ok else "FAIL ",label)

func tick() -> void:
	if g.phase==g.Phase.RUNNING: Input.action_press("gas")
	Audio._physics_process(DT)
	g._physics_process(DT)

func wait_radio() -> void:
	for i in 720:
		if Audio.radio_left<=0. and t.quiet<=0.: return
		Audio._physics_process(DT)
		t.quiet=maxf(0.,t.quiet-DT)

func plaza(route:int,shields:int,spend:=false) -> void:
	played.clear()
	g.begin_story(0,false,g.Book.COURT_PREVIEW)
	g.arcade.shields=shields
	var action:StringName=&"left_bank" if route<0 else &"right_bank"
	for i in 1500:
		if route!=0 and i==166: Input.action_press(action)
		if i==264: Input.action_release(action)
		if spend and i in [700,705]: _space(i==700)
		tick()
		if g.distance>9400. or g.arcade.destroyed: break
	Input.action_release(action)
	var label:="route %d shields %d "%[route,shields]
	check(g.distance>9400. and t.chosen==route,label+"entered and completed")
	check(not played.is_empty() and played[0]==(&"gold" if shields>=2 else &"blue"),label+"advice")
	if route==1 and shields==3: check(&"blue_full" in played and (&"left" in played or &"left_short" in played),label+"no repair advice at full shield")
	if spend: check(&"fuel_rethink" in played,label+"take the blue pad for fuel after a tap")
	if route==1 and shields==1: check(&"repair_ok" in played and g.arcade.repairs==t.repairs+1,label+"real repair")
	if route==-1: check((&"gold_ok" if shields==3 else &"gold_wrong") in played,label+"gold response")
	if route==0: check(&"middle" in played,label+"centre route recognised")
	t.complete()
	check(t.memory.get("route",2)==route,label+"remembered")

func _driver_calls() -> void:
	for city in [1,3]:
		var station:=18200. if city==1 else 31600.
		var keys: Array=[&"ling_leads",&"ling_chases"] if city==1 else [&"yan_leads",&"yan_chases"]
		var grid:int=g.Book.CHALLENGERS[city]
		for i in 2:
			g.begin_story(city)
			g._launch()
			g.distance=station
			g.traffic.rivals[grid].s=station+(80. if i==0 else -80.)
			g.traffic.rivals[grid].pace=150.
			if city==3: t.heard[&"radio_05"]=true
			t.step(DT,station)
			var alt:=StringName(String(keys[i])+"_alt")
			check(not t.heard.has(keys[i]) and not t.heard.has(alt),"no banter while stopped")
			g.speed=150.
			t.say(&"radio_02")
			t.step(DT,station-2.)
			check(Audio.radio_key==&"radio_02","preserves an active navigation call")
			wait_radio()
			t.step(DT,station-2.)
			check(Audio.radio_key in [keys[i],alt] and g.ui.radio_driver()==grid and Audio.radio_text==Audio.TOWER[Audio.radio_key] and Audio.radio_left>2.,"driver badge and actual gap "+String(keys[i]))
			t.event(&"damage",&"wall")
			check(Audio.radio_left==0. and g.ui.radio_driver()==-1,"damage clears optional speech and driver")
			g.start_run()
			g._launch()
			g.distance=station
			g.speed=150.
			g.traffic.rivals[grid].s=station+(-80. if i==0 else 80.)
			g.traffic.rivals[grid].pace=150.
			if city==3: t.heard[&"radio_05"]=true
			t.step(DT,station-2.)
			for key in keys:
				check(not t.heard.has(key) and not t.heard.has(StringName(String(key)+"_alt")),"no repeat after retry")

func _last_shift() -> void:
	for route in [-1,0,1]:
		g.begin_story(0)
		g._launch()
		g.speed=g.BASE_SPEED
		g.distance=7570.
		t.plan=-1
		t.heard[&"take_start"]=true
		t.step(DT,7568.)
		check(Audio.radio_key==&"take_one" and g.ui.radio_driver()==-1,"narration starts before steering "+str(route))
		wait_radio()
		g.distance=8101.
		g.pilot.lateral=route*g.Track.WING
		t.step(DT,8099.)
		check(t.recorded==&"" and Audio.radio_left==0.,"unfinished sentence at commitment "+str(route))
		g.elapsed+=1.4
		g.distance=8270.
		t.step(DT,8268.)
		var answer:StringName=[&"take_left",&"take_middle",&"take_right"][route+1]
		check(Audio.radio_key==answer and t.recorded==answer,"steering supplies the verb "+str(route))
		t.complete()
		g.story.enter(1)
		g.start_run()
		t.story_cue(3)
		check(Audio.radio_key==(&"upper_call" if route<0 else &"retake"),"only spoiled takes get a second try "+str(route))
		if route<0:
			wait_radio()
			t.sign_off()
			check(Audio.radio_key==&"keep_clean","no fictional outtake on obedient route")
			continue
		wait_radio()
		g.speed=130.
		g.distance=11620.
		g.pilot.lateral=0.
		t.step(DT,11618.)
		check(not t.heard.has(&"take_two"),"no early take before the ramp")
		g.distance=11690.
		t.step(DT,11688.)
		check(Audio.radio_key==&"take_two","second recording before ramp")
		wait_radio()
		g.pilot.upper=route==1
		g.distance=11901.
		t.step(DT,11899.)
		g.elapsed+=1.64
		g.distance=12130.
		t.step(DT,12128.)
		check(t.heard.has(&"take_under")==(route==0),"no false lower call on upper approach")
		t.complete()
		wait_radio()
		t.sign_off()
		check((Audio.radio_key==&"outtake")== (route==0),"only replay a real lower road take")
	for route in [-1,0,1]:
		g.begin_story(3,false,g.Book.SKYWAY_PREVIEW)
		t.defiance=5
		t.memory.route=0
		for i in 720:
			if g.distance>=g.Track.Skyway.INVERT: break
			g.pilot.lateral=route*g.Track.WING*smoothstep(g.Track.Skyway.OPEN,g.Track.Skyway.FORK,g.distance)
			# Leave room for the hauler on the middle road before slotting in.
			if route==0 and g.distance<38560.: g.pilot.lateral=6.5
			tick()
		check(t.heard.has(&"your_call") and t.chosen==route and g.vistas.river.guide_side==route and g.traffic.guide_side==route and g.traffic.following_guide,"active courier and slipstream move with driver "+str(route))
		var call:StringName=[&"roll_left",&"bet_middle",&"roll_right"][route+1]
		check(t.heard.has(call),"river line for actual choice "+str(route))
	# If a collision pushes the driver through the fork, keep the physical
	# escort but do not claim that this was their deliberate choice.
	g.begin_story(3)
	t.defiance=5
	t.memory.route=0
	g.speed=170.
	g.distance=37400.
	t.step(DT,37398.)
	wait_radio()
	t.event(&"damage",&"hauler")
	g.distance=38551.
	t.step(DT,38549.)
	g.elapsed+=2.
	t.damage_age=2.
	g.distance=38850.
	t.step(DT,38848.)
	check(t.plan==0 and t.chosen==t.NONE and not t.heard.has(&"bet_middle"),"no teasing after being knocked into the fork")
	g.begin_story(3)
	t.defiance=5
	g.arcade.shields=1
	g.speed=180.
	g.distance=37400.
	t.step(DT,37398.)
	check(t.heard.has(&"guide_safe") and t.plan==0,"low shield keeps safe plan")
	g.begin_story(0)
	t.heard[&"take_one"]=true
	t.plan=-1
	g.distance=7700.
	g.braking=true
	g.speed=0.
	for i in 50: t.step(DT,g.distance)
	check(Audio.radio_key==&"take_stop","stopping mid-sentence")
	g.braking=false
	t.jokes[&"take_one"]=true
	g.start_run()
	t.check_in()
	check(Audio.radio_key==&"take_again" and t.memory.is_empty(),"manual restart acknowledged without saving a route")
	g.begin_story(0)
	t.check_in()
	check(Audio.radio_key==&"check_in" and t.memory.is_empty(),"new flight clears takes")

func _short_answers() -> void:
	Input.action_release("gas")
	for leave in [false, true]:
		g.begin_story(0)
		played.clear()
		for i in 60 * 7:
			Audio._physics_process(DT)
			g._physics_process(DT)
		check(played.count(&"bean_list") == 1 and Audio.radio_left > 9., "idle at the starting line after GO")
		for i in 60 * 13:
			if leave and i == 180: Input.action_press("gas")
			Audio._physics_process(DT)
			g._physics_process(DT)
		Input.action_release("gas")
		check(played.count(&"bean_moved") == int(leave) and played.count(&"bean_still") == int(not leave), "punch line follows real launch " + str(leave))
		if leave:
			check(t.introduced.is_empty() and g.events.active == null, "no special pickup call during the first ten seconds of driving")
			for i in 60 * 17:
				tick()
				if not t.introduced.is_empty(): break
			Input.action_release("gas")
			check(t.heard.has(&"drop_l") or t.heard.has(&"drop_r"), "first delivery introduced on approach")
		g.start_run()
		for i in 60 * 8:
			Audio._physics_process(DT)
			g._physics_process(DT)
		check(played.count(&"bean_list") == 1, "no repeat on restart")
	g.begin_story(0)
	for i in 60 * 8: tick()
	Input.action_release("gas")
	check(not t.heard.has(&"bean_list"), "normal departure stays clear")
	for reason in ["clear", "hit", "late", "replay"]:
		g.begin_story(2)
		g._launch()
		g.speed = 150.
		g.distance = 26800. if reason == "late" else 24300.
		t.heard[&"count_two"] = true
		t.say(&"count_jump")
		wait_radio()
		if reason == "replay": t.jokes[&"bean_list"] = true
		t.step(DT, g.distance)
		check(t.heard.has(&"bean_list") == (reason in ["clear", "hit"]), "room and one per trip " + reason)
		if reason == "hit": t.event(&"damage", &"laser")
		wait_radio()
		t.step(DT, g.distance)
		check(t.heard.has(&"bean_three") == (reason == "clear"), "delayed three only for an uninterrupted list " + reason)

func _tricks() -> void:
	for early in [true, false]:
		g.begin_story(2)
		g._launch()
		t.heard[&"black_grid"] = true
		g.arcade.energy = 60.
		g.speed = g.BASE_SPEED
		g.distance = 23000.
		t.step(DT, 22998.)
		check(Audio.radio_key == &"count_in", "start only with enough charge after blackout")
		wait_radio()
		g.arcade.mode = &"gate"
		t.step(DT, 22998.)
		check(Audio.radio_key == &"count_two" and t.boost_at < 0., "automatic burst is not defiance")
		if not early:
			wait_radio()
			t.step(DT, 22998.)
			check(Audio.radio_key == &"count_go", "let the countdown finish")
		g.arcade.mode = &"manual"
		Input.action_press("thrust")
		t.step(DT, 22998.)
		Input.action_release("thrust")
		wait_radio()
		g.elapsed += 1.5
		t.step(DT, 22998.)
		check(Audio.radio_key == (&"count_jump" if early else &"count_good"), "distinct response to actual throttle " + str(early))
		wait_radio()
		t.step(DT, 22998.)
		check(t.heard.has(&"bean_list") == early, "only early boost after two earns the extended count")
		t.complete()
		check(t.memory.get("ignored", 0) == int(early), "only jumping the start counts")
	for denied in [&"single", &"low", &"crash", &"wager"]:
		g.begin_story(3)
		t.heard[&"cargo_ship"] = true
		t.memory.ignored = 1 if denied == &"single" else 2
		g.speed = 135.
		g.distance = 34800.
		if denied == &"low": g.arcade.shields = 1
		if denied == &"crash": t.damage_age = .2
		if denied == &"wager": t.memory.bet = 1
		t.step(DT, 34798.)
		wait_radio()
		g.distance = 37500.
		t.step(DT, 37498.)
		check(t.bluff == t.NONE and not t.heard.has(&"book_r"), "honest guidance " + str(denied))
	for side in [-1, 1]:
		for path in [-1, 0, 1]:
			g.begin_story(3)
			t.memory.ignored = 2
			t.memory.route = 0 if side < 0 else 1
			t.heard[&"cargo_ship"] = true
			g.speed = 160.
			g.distance = 34800.
			t.step(DT, 34798.)
			check(Audio.radio_key == (&"book_r" if side < 0 else &"book_l"), "reserve real escort before calling the other side")
			wait_radio()
			g.distance = 37500.
			t.step(DT, 37498.)
			check(t.bluff == side and t.plan == -side and g.traffic.guide_side == -side and g.vistas.river.guide_side == -side, "actual light contradicts the spoken lane")
			wait_radio()
			g.distance = 38551.
			g.pilot.lateral = path * g.Track.WING
			t.step(DT, 38549.)
			g.elapsed += .79
			t.step(DT, 38551.)
			check(Audio.radio_left == 0. and t.plan == -side, "no instant retarget at the trigger")
			g.elapsed += .4
			g.distance = 38700.
			t.step(DT, 38698.)
			var expected: StringName = &"third_way" if side < 0 else &"third_open"
			if path == side: expected = &"cover_l" if path < 0 else &"cover_r"
			elif path != 0: expected = &"got_l" if path < 0 else &"got_r"
			check(Audio.radio_key == expected and g.traffic.guide_side == path and g.vistas.river.guide_side == path, "retarget physical escort and reply " + String(expected))
			t.complete()
			check(t.memory.bluffed and t.memory.cover == (side == path), "remember only an actual cover story")
	g.begin_story(3)
	t.memory.ignored = 2
	t.heard[&"cargo_ship"] = true
	g.speed = 165.
	g.distance = 34900.
	t.step(DT, 34898.)
	wait_radio()
	g.arcade.shields = 1
	g.distance = 37500.
	t.step(DT, 37498.)
	check(t.bluff == t.NONE and t.plan == 0, "abort the bluff if shields fail after booking")
	for hit in [true, false]:
		g.begin_story(4)
		t.memory.bluffed = true
		t.memory.cover = true
		g.eclipse.phase = 1
		g.eclipse.wave = 4
		g.eclipse.gate_x = 8.4
		g.eclipse.beat = 2.8
		g.eclipse.ring_time = 6.
		t.step(DT, g.distance)
		check(Audio.radio_key == &"real_r", "blue ring call reads actual wave")
		wait_radio()
		if hit: t.event(&"lance", &"eclipse")
		else: t.missed(&"miss_ring")
		t.step(DT, g.distance)
		check(Audio.radio_left == 0., "give hit or miss time to register")
		for i in 60: t.step(DT, g.distance)
		check(Audio.radio_key == (&"admit" if hit else &"bad_call"), "different payoff on a real hit or miss")
	for side in [-1, 0, 1]:
		g.begin_story(4)
		t.memory.bluffed = true
		t.memory.under = true
		t.memory.take = &"take_middle"
		g.eclipse.can_skip = true
		g.eclipse.death = 17.8
		g._enter(g.Phase.ENDING)
		t.decide_tape(15.2, DT)
		check(Audio.radio_key == &"tape_ask", "the choice is spoken")
		wait_radio()
		t.decide_tape(16.9, DT)
		var action: StringName = &"left_bank" if side < 0 else &"right_bank"
		if side != 0:
			var key:= InputEventKey.new()
			key.physical_keycode = KEY_A if side < 0 else KEY_D
			key.pressed = true
			g._input(key)
			check(g.phase == g.Phase.ENDING, "steering on a replay will not skip the choice")
			Input.action_press(action)
		for i in 20: t.decide_tape(18. + DT * i, DT)
		Input.action_release(action)
		t.decide_tape(21., DT)
		var expected: StringName = [&"tape_save", &"tape_wait", &"tape_erase"][side + 1]
		check(Audio.radio_key == expected and t.tape_side == side, "tape decision " + str(side))
		wait_radio()
		t.play_tape()
		check(t.heard.has(&"outtake") == (side < 0), "only share on explicit keep")
	g.begin_story(4)
	check(not t.tape_choice() and t.bluff == t.NONE and t.memory.is_empty(), "no invented history on a fresh chapter")

func _late_calls() -> void:
	for outcome in ["jump", "skim", "interrupt", "countdown"]:
		g.begin_story(2, true, 27980.)
		g.distance = 28622.
		g.events._select(g.distance)
		t.heard[&"pulse_l"] = true
		if outcome == "countdown": t.heard[&"bean_list"] = true
		g.events.works.jump = outcome != "skim"
		g.events.works.jumped = g.events.works.jump
		g.pilot.air = 3.9 if g.events.works.jump else 0.
		t.step(DT, g.distance - 2.)
		check(t.heard.has(&"bean_catch") == (outcome in ["jump", "interrupt"]), "only a real flight after a quiet countdown " + outcome)
		if outcome == "interrupt": t.event(&"damage", &"wall")
		wait_radio()
		g.distance = 28840.
		t.step(DT, g.distance - 2.)
		check(not t.heard.has(&"bean_deck"), "wait for touchdown " + outcome)
		g.pilot.air = 0.
		t.step(DT, g.distance - 2.)
		check(t.heard.has(&"bean_deck") == (outcome == "jump"), "ground reply " + outcome)
	for bet in [-1, 1]:
		g.begin_story(3)
		g.speed = 140.
		t.memory.bet = bet
		g.arcade.hits = 1
		g.distance = 34150.
		t.step(DT, g.distance - 2.)
		check(Audio.radio_left <= 0., "no river chatter for either winner")
		wait_radio()
		g.elapsed += 7.
		g.distance = 35200.
		t.step(DT, g.distance - 2.)
		check(Audio.radio_left <= 0., "leave the river to the music")
		g.distance = 37500.
		t.step(DT, g.distance - 2.)
		check(Audio.radio_key == &"guide_safe", "next bridge guidance still plays")
	g.begin_story(3)
	g.distance = 34200.
	t.step(DT, g.distance - 2.)
	check(Audio.radio_key == &"river_quiet", "keep the missed navigation briefing")
	for cue in [&"bean_left", &"bean_right", &"bean_hold", &"interrupted"]:
		g.begin_story(4)
		var fight = g.eclipse
		fight.wave = 1
		t.missed(&"miss_ring")
		t.missed(&"miss_ring")
		wait_radio()
		fight.wave = 2
		fight.beat = .45
		fight.ring_time = 5.9
		g.pilot.lateral = 0.
		fight.gate_x = 0.
		t.step(DT, g.distance)
		check(Audio.radio_key == &"bean_brief", "offer after actual double miss")
		if cue == &"interrupted": t.event(&"damage", &"eclipse")
		wait_radio()
		g.pilot.lateral = 6. if cue == &"bean_left" else (-6. if cue == &"bean_right" else .1)
		fight.beat = 3.
		t.step(DT, g.distance)
		check(Audio.radio_key == (&"" if cue == &"interrupted" else cue), "read current position after impact " + str(cue))
		wait_radio()
		g.start_run()
		check(not t._banter(&"bean_brief"), "retry does not re-open a joke")
	for removed in [&"bean_shop", &"bean_lights", &"yan_boat", &"bean_alibi", &"river", &"river_owe"]:
		check(not Audio.TOWER.has(removed) and not Audio.sounds.has(removed), "retired take absent " + str(removed))

func _live_positions() -> void:
	g.begin_story(2,false,0.,431)
	g._launch()
	var ranks:={
		1:[&"live_lead",&"live_spray",&"live_retake",&"live_gap",&"live_mirror",&"lead",&"wet_race",&"riff_lead",&"report_first"],
		2:[&"live_second",&"live_lost",&"answer_still_second",&"riff_yield_d"],
		3:[&"live_third"],4:[&"live_fourth",&"live_out"],6:[&"idle_pass"]
	}
	var o=t.outer
	var rng:=RandomNumberGenerator.new()
	o.race=5
	o._plan(o.PHOTO,rng)
	o.settled=true
	for place in range(1,7):
		g.traffic.rank=place
		for position in ranks:
			for id in ranks[position]:
				check(t._position_matches(id)==(place==position),"rank filter %d / %s"%[place,id])
		for snap in range(1,7):
			o.value=snap
			o.won=snap<=3
			var base=o._branch(&"miles_lens_first",g)
			var id=o._context_take(t,base,base)
			if snap!=place:
				check(id==(&"live_snap" if o.won else &"live_miss"),"camera %d / live %d, no stale rank"%[snap,place])
			else: check(t._position_matches(id),"unchanged photo rank "+str(place))
	g.traffic.rank=1
	for id in [&"riff_yield_a",&"middle_lost",&"guide_calm",&"pack_draft",&"tail",&"riff_empty_b",&"live_invite",&"answer_keep_tail",&"answer_leave_tail"]:
		check(not t._position_matches(id),"never coach the leader to chase "+str(id))
	g.elapsed=60.
	g.distance=33600.
	g.speed=130.
	var r=t.live
	r.rank=1
	r._offer(t,&"live_lead",1)
	check(r.pending==&"live_lead","real-time lead pending")
	g.elapsed+=.7
	g.traffic.rank=2
	r.step(t,g.distance-2.,DT)
	check(not t.heard.has(&"live_lead") and r.pending==&"play_down2" and r.expected==2,"lead lost before transmission")
	r._offer(t,&"live_second",2)
	g.elapsed+=1.02
	r.step(t,g.distance-2.,DT)
	check(not t.heard.has(&"live_second") and r.pending==&"","no late position update")
	g.traffic.rank=1
	g.traffic.rivals[1].s=g.distance+80.
	g.traffic.rivals[1].pace=130.
	t._rival_call(&"zi_leads",&"zi_chases",g.distance+1600.)
	check(not t.heard.has(&"zi_leads") and not t.heard.has(&"zi_leads_alt"),"rival cannot claim to be ahead of first")
	g.home()

func _context_checks() -> void:
	_live_positions()
	g.begin_story(0,false,15420.,431)
	var d=g.traffic
	g.speed=117.
	g.arcade.energy=10.
	g.events._select(g.distance)
	check(g.events.active and g.events.active.kind==g.events.PACK,"actual convoy event")
	var r=d.rivals[2]
	for i in d.rivals.size():
		d.rivals[i].s=g.distance-50.-30.*i
		d.rivals[i].pace=g.speed
	for gap in [-20.,210.,34.,55.,-25.,61.]:
		r.s=g.distance+gap
		r.old_s=r.s
		r.pace=48. if gap==34. else g.speed
		r.x=4.
		g.arcade.energy=100. if gap==55. else 10.
		d.advance(g.distance,g.pilot.lateral,g.speed,g.elapsed,DT,false)
		t._road_call(g.distance)
		print("DRAFT TEST rank=",d.rank," gap=",gap," charge=",g.arcade.energy," spoke=",t.heard.has(&"pack_draft"))
		check(d.rank==(1 if gap<0. else 2),"running rank from actual traffic "+str(gap))
		check(t.introduced.has(g.events.PACK)==(gap==61.),"only a useful draft earns a call "+str(gap))
	wait_radio()
	t._road_call(g.distance)
	check(Audio.radio_left==0.,"no second lesson after a pass")
	g.begin_story(0,false,15420.,431)
	g.speed=117.
	g.arcade.energy=0.
	d.rank=2
	for rival in d.rivals: rival.s=g.distance-20.
	r.s=g.distance+55.
	r.pace=g.speed
	r.root.show()
	r.deck=4.
	check(not d.can_suggest_draft(g.distance,g.speed),"other deck cannot provide a tow")
	r.deck=0.
	r.recovery=.4
	check(not d.can_suggest_draft(g.distance,g.speed),"recovering opponent is not a tow")
	r.recovery=0.
	check(d.can_suggest_draft(g.distance,g.speed),"live rival available")
	g.events.schedule.clear()
	g.events.active=null
	g.story.active=false
	t.chapter=-1
	t.outer=t.OuterRadio.new()
	g.elapsed=60.
	var b=t.banter
	b.begin(g)
	b.silence=8.
	b._queue(&"riff_empty_b",&"empty",0,false)
	d.rank=1
	g.elapsed+=.94
	b.step(t,.94)
	check(Audio.radio_key==&"riff_empty_a" and b._unused(&"riff_empty_b"),"take lead while empty-tank advice waits")
	wait_radio()
	for info in [[&"freight_full",0.],[&"patch_air",2.],[&"patch_miss",1.],[&"wet_race",2.]]:
		g.arcade.energy=info[1]
		g.arcade.shields=2
		d.rank=2
		t.choices.later(t,info[0])
		g.elapsed+=1.
		t.choices.deliver(t)
		check(t.choices.pending==&"" and not t.heard.has(info[0]),"cancel obsolete response "+str(info[0]))
	g.story.active=true
	g.begin_story(0,true)
	d.rank=1
	check(t.outer._context_take(t,&"miles_solo",&"miles_solo")==&"miles_solo_v2","no praise for jumping when grounded")
	t.jokes[&"miles_finish"]=true
	check(t.outer._context_take(t,&"miles_finish",&"miles_finish")==&"miles_finish_v2","no repeated finish banter")
	t.outer.progress_at=g.elapsed-3.
	t.outer.value=2
	check(t.outer._context_take(t,&"miles_note",&"miles_note_v2")==&"miles_note_count","late diamond count does not pretend a pickup just happened")
	check(t.outer._context_take(t,&"miles_beat_a",&"miles_beat_a_v2")==&"miles_gate_count","late gate reaction becomes a tally")
	t.outer.progress_at=g.elapsed-.7
	check(t.outer._context_take(t,&"miles_note",&"miles_note_v2")==&"miles_note_v2","recent pickup keeps live reaction")
	var white=d.rivals[4]
	var yan=d.rivals[3]
	white.s=yan.s-30.
	check(t.outer._reply_valid(g,&"bai_slow") and not t.outer._reply_valid(g,&"yan_back"),"crew order before passing")
	white.s=yan.s+25.
	check(not t.outer._reply_valid(g,&"bai_slow") and t.outer._reply_valid(g,&"yan_back"),"crew order after passing")
	white.recovery=.6
	check(not t.outer._reply_valid(g,&"bai_back"),"no chasing a disabled craft")

# Lan cannot see the standings page from the tower. She stays quiet there.

func _two_wins() -> void:
	g.begin_story(0,true,0.,431)
	for expected in [&"grid_1",&"line_twice"]:
		g.distance=g.story.offset+g.Book.FINISH
		g.traffic.rank=1
		g.traffic.player_finish=54.
		g._finish_chapter()
		# Let a warning finish instead of losing the result at 0.56 s.
		t.say(&"last",true)
		g._cross(.2)
		g._cross(.05)
		check(Audio.radio_key==&"last","brief call still finishing")
		wait_radio()
		g._cross(.12)
		check(Audio.radio_key==expected and Audio.radio_active() and Audio.radio_text==Audio.TOWER[expected],"live result after warning "+str(expected))
		wait_radio()
		g._cross(1.9)
		check(g.phase==g.Phase.STANDINGS and not Audio.radio_active(),"standings do not replay the result")
		g.continue_stage()
		g._cross(1.)
	check(g.story.places==[1,1] and g.story.rows.size()==1,"city and express share wins without duplicating summary rows")
	g.start_run()
	check(g.story.places==[1,1],"restart does not create another result")
	g.begin_story(0,true)
	check(g.story.places.is_empty(),"new trip clears the win streak")

func _classifications() -> void:
	for city in 4:
		g.begin_story(city, true)
		for rank in range(1, 7):
			g.story.rows.clear()
			g.story.places.clear()
			t.begin(g)
			g.distance = g.story.offset + g.Book.FINISH
			g.traffic.rank = rank
			g.traffic.player_finish = 55.
			g._finish_chapter()
			g.traffic.rank = 7 - rank
			g._cross(.2)
			check(Audio.radio_left <= 0., "let the board settle")
			g._cross(.05)
			var id:= StringName(["grid_", "haul_", "uv_", "rain_"][city] + str(rank))
			if city == 3 and rank == 1: id = &"radio_06"
			check(Audio.radio_key == id and g.story.pending.rank == rank, "frozen rank " + str(id))
			check(Audio.radio_left < ([2.94, 2.94, 4.7, 5.4][city]), "room before next warning " + str(id))
			wait_radio()
			t.finish_line()
			check(Audio.radio_left <= 0., "one call per finish")
	for city in 4:
		g.begin_express(city, true)
		for rank in range(1, 7):
			g.story.places.clear()
			t.begin(g)
			g.distance = g.Book.FINISH
			g.traffic.rank = rank
			g.traffic.player_finish = 55.
			g._finish_chapter()
			g.traffic.rank = 7 - rank
			g._cross(.2)
			g._cross(.05)
			var id:= StringName(["wind_", "port_", "prism_", "dawn_"][city] + str(rank))
			check(Audio.radio_key == id and g.story.places == [rank] and g.story.rows.is_empty(), "frozen intercity rank " + str(id))
			wait_radio()
			t.finish_line()
			check(Audio.radio_left == 0., "one call per express finish")
	for item in [
		[[2, 1], 2, &"line_snatch"], [[3, 2], 1, &"line_lost"], [[1, 1], 1, &"line_twice"],
		[[1, 1, 1], 1, &"line_triple"], [[1, 1, 1, 1], 1, &"line_sweep"], [[1, 1, 1, 1, 1, 1, 1, 2], 2, &"line_broke"],
		[[1, 3, 1], 1, &"line_again"], [[5, 1, 1, 1, 1], 1, &"line_four"], [[1, 1, 1, 1, 1, 1, 1, 1], 1, &"line_perfect"],
		[[6, 1], 1, &"line_back"], [[2], 2, &"line_close"]]:
		var leg: int = item[0].size() - 1
		g.begin_story(leg >> 1, true)
		if leg % 2 == 1: g.begin_express(leg >> 1, true)
		g.story.places.assign(item[0])
		g.story.pending = {"rank": item[0].back(), "chapter": g.story.chapter}
		g.traffic.player_finish = 55.
		if item[2] == &"line_close": g.traffic.rivals[0].finish_time = 54.934
		t.sprint_rank = item[1]
		t.finish_line()
		check(Audio.radio_key == item[2], "contextual finish " + str(item[2]))
		wait_radio()
		t.heard.clear()
		t.finish_line()
		check(Audio.radio_key != item[2], "no repeat on another leg")
	for outcome in [&"best_clock", &"best_score", &"clean_rings", &"none"]:
		g.begin_story(4)
		g.story.first = 0
		for i in 5: g.story.rows.append({"chapter": i})
		g.eclipse.hp = 0
		g.eclipse.death = g.eclipse.END
		g.eclipse.missed = 1 if outcome == &"none" else 0
		g.story.seconds = 350.
		g.story.total = 1000
		g.ui.open(&"summary")
		t.prepare_summary(351. if outcome == &"best_clock" else 0., 999 if outcome == &"best_score" else 0)
		t.summary_line()
		check(Audio.radio_left == 0., "let the results menu fade in")
		g.ui.age = .8
		t.summary_line()
		check(Audio.radio_key == (&"" if outcome == &"none" else outcome), "no invented record " + str(outcome))

func _manual_replies() -> void:
	# Drive from before the blackout. Use real input, energy drain and the
	# normal physics clock; no cue injection or teleporting across a trigger.
	g.begin_story(2,false,21305.,431)
	var at:=-1
	for i in 2200:
		if at<0 and t.heard.has(&"count_go"): at=i+32
		if at>=0 and i-at in [0,8,20,28,40,48]:
			var key:=InputEventKey.new()
			key.physical_keycode=KEY_SPACE
			key.pressed=i-at in [0,20,40]
			Input.parse_input_event(key)
			Input.flush_buffered_events()
		tick()
		if t.heard.has(&"count_echo") or g.arcade.destroyed: break
	Input.action_release("thrust")
	check(t.heard.has(&"count_echo") and not t.heard.has(&"count_jump"),"three manual bursts answered in flight")
	# Let the normal pilot handle the traffic until the bluff, then take
	# the controls to brake, wait and commit to the centre on the restart.
	g.begin_story(3,true,0.,431)
	t.memory.ignored=2
	t.memory.route=0
	for i in 6500:
		if t.bluff!=t.NONE:
			g.demo=false
			if t.heard.has(&"bluff_sorry"): Input.action_release("brake")
			elif Audio.radio_left<=0. or g.braking: Input.action_press("brake")
		tick()
		if g.arcade.destroyed or g.phase==g.Phase.CROSS or t.heard.has(&"bluff_straight"): break
	Input.action_release("brake")
	Input.action_release("gas")
	check(t.heard.has(&"bluff_wait_r") and t.heard.has(&"bluff_sorry") and t.heard.has(&"bluff_straight"),"brake until she admits it and then go straight")

func _secrets() -> void:
	for count in [2,3,4]:
		g.begin_story(2)
		g.speed=140.
		g.distance=24700.
		t.say(&"count_go")
		wait_radio()
		for i in count:
			g.elapsed+=.19
			Input.action_press("thrust")
			g.arcade.mode=&"manual"
			t._echo_count(g.distance)
			g.elapsed+=.12
			Input.action_release("thrust")
			g.arcade.mode=&""
			t._echo_count(g.distance)
		g.elapsed+=.8
		t._echo_count(g.distance)
		check(t.heard.has(&"count_echo")== (count==3),"answer her count "+str(count))
	for side in [-1,1]:
		g.begin_story(3)
		g.distance=38000.
		t._light_courier(side)
		t.bluff=-side
		g.braking=false
		t._wait_for_truth(4.)
		check(Audio.radio_left==0.,"coasting is not a challenge")
		g.braking=true
		t._wait_for_truth(1.)
		check(Audio.radio_left==0.,"wait for sustained brake")
		t._wait_for_truth(.8)
		check(Audio.radio_key==(&"bluff_wait_l" if side<0 else &"bluff_wait_r"),"retract towards the lit escort")
		wait_radio()
		t._wait_for_truth(3.5)
		check(Audio.radio_key==&"bluff_sorry","hold the brake beyond the correction")
		wait_radio()
		g.speed=112.
		g.distance=38551.
		t._river(g.distance,38549.)
		g.elapsed+=1.2
		g.distance=38700.
		t._river(g.distance,38698.)
		check(Audio.radio_key==&"bluff_straight" and t.plan==0,"choosing neither after the apology")
		t.complete()
		check(t.memory.corrected and not t.memory.cover,"no contradictory comeback")
	for loud in [false,true]:
		g.begin_story(4)
		t.memory.loud=loud
		g._enter(g.Phase.ENDING)
		g.eclipse.can_skip=true
		var key:=InputEventKey.new()
		key.physical_keycode=KEY_SPACE
		key.pressed=true
		g.eclipse.death=22.
		check(not t.answer_radio(key),"no question, no fabricated answer")
		t.say(&"passenger",true)
		wait_radio()
		g._input(key)
		if loud: Input.action_press("thrust")
		t.private_channel(22.2)
		check(g.phase==g.Phase.ENDING and Audio.radio_left==0.,"don't skip or answer too early")
		t.private_channel(22.9)
		Input.action_release("thrust")
		check(Audio.radio_key==(&"ln_x_yes_loud" if loud else &"ln_x_yes"),"a held boost is a louder yes "+str(loud))
		check(not (Audio.radio.stream as AudioStreamWAV).stereo and 22.9+Audio.radio_left<g.eclipse.SIX,"her reply ends before six o'clock")
		wait_radio()
		g._input(key)
		t.private_channel(29.4)
		check(Audio.radio_left==0.,"one answer to her question")
		g.eclipse.death=g.eclipse.ROLL+6.
		check(not t.answer_radio(key),"no seat follow-up in the credits")

func _outlooks() -> void:
	for item in [[1,6,14620.,&"fall_dive"],[3,5,33300.,&"relay_mid"],[3,10,33650.,&"mirror_twin"],[2,8,23301.,&"omen_center"]]:
		g.begin_story(item[0],true,0.,item[1])
		g.distance=item[2]
		g.speed=155.
		g.road.course.advance(g.distance)
		g.events.step(g.distance-2.,g.distance,DT)
		t.step(DT,g.distance-2.)
		check(Audio.radio_key==item[3],"landmark in view "+str(item[3]))
		wait_radio()
		t._road_call(g.distance)
		check(Audio.radio_left==0.,"no duplicate instruction")
	g.story.enter(4)
	g.start_run()
	t.story_cue(7)
	check(Audio.radio_key==&"omen_back","recognise the earlier silhouette")
	g.begin_story(4)
	t.story_cue(7)
	check(Audio.radio_key==&"radio_07","solo chapter never claims to remember it")
	for weak in [true,false]:
		g.begin_story(0,true,0.,5)
		g.arcade.shields=1 if weak else 3
		g.distance=7120.
		t.step(DT,7118.)
		check(Audio.radio_key==(&"atrium_r" if weak else &"atrium_l"),"layered fork uses actual shields")

func _space(down:bool) -> void:
	var key:=InputEventKey.new()
	key.physical_keycode=KEY_SPACE
	key.pressed=down
	Input.parse_input_event(key)
	Input.flush_buffered_events()

func _driver_replies() -> void:
	# Stop twice during the recording. Let her finish shutting off the mic.
	g.begin_story(0,false,0.,431)
	for i in 4000:
		if t.heard.has(&"take_one"): Input.action_press("brake")
		tick()
		if t.recorded!=&"" or g.distance>8350. or g.arcade.destroyed: break
	Input.action_release("brake")
	t.complete()
	var trip:Dictionary=t.memory.duplicate()
	check(not t.heard.has(&"take_start") and trip.get("take",&"")==&"","the navigator's recording bit stays retired")
	g.begin_story(1,false,0.,431)
	t.memory.merge(trip,true)
	for i in 2200:
		if g.distance>10400. and g.pilot.lateral> -2.: Input.action_press("left_bank")
		else: Input.action_release("left_bank")
		if t.heard.has(&"take_mute") and Audio.radio_left<=0.: Input.action_release("brake")
		elif t.heard.has(&"take_two") and not t.heard.has(&"take_caught"): Input.action_press("brake")
		tick()
		if t.heard.has(&"take_caught") or g.distance>12400. or g.arcade.destroyed: break
	Input.action_release("left_bank")
	Input.action_release("brake")
	check(not t.heard.has(&"take_two") and not t.heard.has(&"take_brake"),"no second recording without the first")
	for wait_for_four in [true,false]:
		g.begin_story(2,false,21305.,431)
		t.memory.unanswered=true
		var at:=-1
		for i in 2100:
			if at<0 and t.heard.has(&"count_four" if wait_for_four else &"count_go"): at=i+37
			if at>0 and i-at in [0,5]: _space(i==at)
			tick()
			if g.distance>25200. or g.arcade.destroyed: break
		_space(false)
		check(t.heard.has(&"count_four")==wait_for_four and t.heard.has(&"count_beat")==wait_for_four and t.heard.has(&"count_heard")!=wait_for_four,"delayed tap vs answering radio check "+str(wait_for_four))
	g.begin_story(3,true,0.,431)
	t.introduced[g.events.TIDE]=&"ride_glow"
	# This outcome specifically quotes the original "don't let me win".
	g.profile.outer_takes["yan_chases"]="yan_chases_alt"
	for i in 3500:
		if t.heard.has(&"yan_chases") and Audio.radio_left<.75:
			g.demo=false
			Input.action_press("brake")
		tick()
		if g.distance>33300. or t.let_yan_by or g.arcade.destroyed: break
	Input.action_release("brake")
	Input.action_release("gas")
	check(t.let_yan_by,"deliberately let Yan through after her call")
	for place in [2,1]:
		t.heard.erase(&"classified")
		g.story.pending={"chapter":3,"rank":place,"won":place==1}
		g.story.rows.append(g.story.pending)
		t.finish_line()
		check(Audio.radio_key==(&"rain_return" if place==1 else &"rain_yield"),"Yan result after lifting "+str(place))

func _driver_outcomes() -> void:
	plaza(1,3,true)
	# Use the real repair reward: at 100 energy no charge was gained.
	for fuel in [100.,88.]:
		g.begin_story(0,false,7080.,431)
		g._launch()
		t.chosen=1
		t.plan=-1
		t.clean=true
		t.committed_at=0.
		t.starting_rank=1
		g.distance=8610.
		g.elapsed=5.
		t.say(&"blue_full")
		wait_radio()
		g.arcade.energy=fuel
		g.arcade.reward(&"repair",g.distance,g.Track.WING)
		g.distance+=140.
		g.elapsed+=1.2
		t.step(DT,g.distance-2.)
		check(t.heard.has(&"fuel_rethink")== (fuel<100.),"only correct herself for real surplus "+str(fuel))
	g.begin_story(1,true,14500.,431)
	t.passed_ramp=true
	t.heard[&"bridge"]=true
	g.distance=14880.
	g.events._select(g.distance)
	var e=g.events.active
	t.say(&"lift_l" if e.side<0. else &"lift_r")
	wait_radio()
	g.pilot.lateral=e.side*g.Track.WING
	for d in [1.,260.]:
		var old:float=g.distance
		g.distance=e.start+d
		g.road.course.advance(g.distance)
		g.events.step(old,g.distance,DT)
		t.step(DT,old)
		check(t.heard.has(&"lift_second")== (d>245.),"recognise the second deck only once on it "+str(d))
	for road in [-1,0,1]:
		g.begin_story(3)
		t.memory.route=-1
		t.memory.followed=true
		g.speed=140.
		g.distance=37500.
		t.step(DT,37498.)
		wait_radio()
		g.distance=38551.
		g.pilot.lateral=road*g.Track.WING
		t.step(DT,38549.)
		check(not t.heard.has(&"trust_middle") and not t.heard.has(&"trust_swap"),"no instant verdict "+str(road))
		g.elapsed+=2.
		g.distance=38802.
		g.traffic.following_guide=road==-1
		t.step(DT,38800.)
		check(t.heard.has([&"trust_roll",&"trust_middle",&"trust_swap"][road+1]),"three instructions remembered "+str(road))
	for reason in [&"laser",&"wall"]:
		g.begin_story(2)
		t.failure=26700.
		t.attempts=1
		t.failure_kind=reason
		g.speed=130.
		g.distance=26280.
		t.step(DT,26278.)
		check(t.heard.has(&"wreck_laser" if reason==&"laser" else &"wreck_ahead"),"warn before crash site "+reason)
		wait_radio()
		g.distance=26702.
		t.step(DT,26699.)
		if reason==&"wall": t.event(&"damage",&"wall")
		g.elapsed+=1.2
		g.distance+=144.
		t.step(DT,26844.)
		check(t.heard.has(&"wreck_clear")== (reason==&"laser") and not t.heard.has(&"retry_ok"),"confirm only clean passage "+reason)
	for prompt in [&"shot_hold",&"shot_center",&"shot_ready"]:
		g.begin_story(4)
		var f=g.eclipse
		var miss:=&"miss_center" if prompt==&"shot_center" else &"miss_hold"
		f.wave=0
		t.missed(miss)
		f.wave=1
		if prompt==&"shot_hold": Input.action_press("thrust")
		t.event(&"reward",&"armed")
		t.missed(miss)
		Input.action_release("thrust")
		f.wave=2
		f.beat=.6
		t.step(DT,g.distance)
		check(Audio.radio_key==prompt,"coach the missed action "+prompt)
		wait_radio()
		f.ring_time=5.9
		f.period=8.15
		f.armed=true
		f.beat=6.12
		g.throttle=true
		g.pilot.lateral=5.
		t.step(DT,g.distance)
		check(not t.heard.has(&"shot_now"),"off centre hold fire "+prompt)
		g.pilot.lateral=0.
		if prompt==&"shot_ready":
			f.armed=false
			f.fired=true
			f.hp=8
			t.event(&"lance",&"eclipse")
			g.elapsed+=.75
		t.step(DT,g.distance)
		check(Audio.radio_key==(&"shot_early" if f.fired else &"shot_now"),"signal or acknowledge an early hit "+prompt)
	g.begin_story(4)
	g.throttle=false
	g.eclipse.beat=g.eclipse.ring_time-.005
	g.eclipse._finale(DT)
	check(t.heard.has(&"core_gas") and not t.heard.has(&"core_retry"),"final gates centred with no gas")

func _fire_on_call() -> void:
	# Begin each pass just before a centre ring. Let the actual expiry,
	# fly-by and weapon clocks run. No direct calls into the radio.
	g.begin_story(4)
	g._launch()
	g.speed=g.BASE_SPEED
	var f=g.eclipse
	f.age=15.
	f._start()
	for wave in 2:
		f.beat=f.ring_time-.01
		f.gate_x=0.
		tick()
		check(f.armed,"ring armed before waiting "+str(wave))
		for i in 165:
			tick()
			if f.wave!=wave or f.raid>=0.: break
	check(f.raid>=0. and t.heard.has(&"wing") and not t.heard.has(&"shot_ready"),"wing warning has priority over coaching")
	f.raid=3.05
	for i in 184:
		tick()
		if f.raid<0.: break
	check(t.heard.has(&"shot_ready") and f.wave==2,"coach after the fly-by")
	f.beat=f.ring_time-.01
	f.gate_x=0.
	var tap:=-1
	for i in 150:
		if tap<0 and t.heard.has(&"shot_now"): tap=i+34
		if tap>0 and i-tap in [0,5]: _space(i==tap)
		tick()
		if f.shots>0: break
	_space(false)
	Input.action_release("gas")
	check(tap>=0 and f.shots==1 and f.wave==2 and not t.heard.has(&"shot_early"),"Space after hearing the signal fires in time")

func _passenger_audio() -> void:
	# Run the actual ending clock, including the invitation and sunrise.
	for answer in [false,true]:
		g.begin_story(4)
		g._enter(g.Phase.ENDING)
		var f=g.eclipse
		t.memory.briefed=true
		t.memory.bet=-1 if answer else 1
		f.death=15.
		var press:=InputEventKey.new()
		press.physical_keycode=KEY_SPACE
		press.pressed=true
		var sent:=false
		for i in 1210:
			Audio._physics_process(DT)
			if answer and not sent and t.heard.has(&"passenger") and Audio.radio_left<=0.:
				g._input(press)
				sent=true
			f.credits(DT)
			if f.dawn_called: break
		check(t.heard.has(&"drink_owed" if answer else &"drink") and t.heard.has(&"passenger"),"wager ends before asking for the seat "+str(answer))
		check(t.heard.has(&"ln_x_yes")==answer and Audio.radio_key==&"radio_12","she answers his boost before the sunrise "+str(answer))
		check(not (Audio.radio.stream as AudioStreamWAV).stereo and Audio.radio_text==Audio.TOWER[&"radio_12"],"the sunrise stays on her own channel")
		check(t.heard.has(&"ln_x_six"),"six o'clock still airs after her answer "+str(answer))
		wait_radio()
		f.death=f.ROLL+16.8
		check(not t.answer_radio(press),"no seat follow-up for the mic question "+str(answer))

# She answers his hands. A miss on her line is silent; going against her
# counts for the whole night and changes her tone on the 1st, 3rd and 5th time.
func _night_voice() -> void:
	g.begin_story(0)
	var n=g.night
	var v=n.voice
	v.reset(0)
	t.defiance=0
	v.beat(n,false,false)
	check(t.defiance==0 and v.pending==&"","a miss with his hands on her line stays quiet")
	var heard:Array[StringName]=[]
	for i in 6:
		v.beat(n,false,true)
		if v.pending!=&"" and v.pending not in heard: heard.append(v.pending)
	check(t.defiance==6 and heard==[&"ln_0_d1",&"ln_0_d3",&"ln_0_d5"],"tone changes on the 1st, 3rd and 5th time, once each")
	v.pending=&""
	v.beat(n,true,false)
	check(v.pending in v.BACK and t.jokes.has(&"ln_x_back"),"first follow after a defiant night surprises her")
	v.reset(4)
	t.defiance=0
	v.beat(n,false,true,"e")
	check(v.pending==&"ln_4_d1e","early press on the white flash")
	v.beat(n,false,true,"l")
	check(v.pending==&"ln_4_d1l","late press on the white flash")
	for bluff in [false,true]:
		g.begin_story(0)
		t.defiance=2 if bluff else 0
		g.speed=150.
		g.distance=6800.
		t.step(DT,6798.)
		check(Audio.radio_key==(&"ln_x_bluff" if bluff else &"gold") and t.plan==-1,"the fork call after %d defiances"%t.defiance)
	for id in [&"ln_x_six",&"ln_x_yes",&"ln_x_yes_loud",&"ln_9_cue1",&"ln_4_cue3",&"ln_7_view",&"ln_x_bluff",&"ln_x_fork_r3",&"check_in"]:
		check(Audio.TOWER.has(id) and Audio.sounds.has(id),"recorded take "+str(id))
	for old in [&"ln_0_y",&"ln_1_sight",&"ln_9_clean"]:
		check(not Audio.TOWER.has(old) and not Audio.sounds.has(old),"retired night take "+str(old))

func _wait_park(frames:int) -> void:
	for i in frames:
		Audio._physics_process(DT)
		g._physics_process(DT)

func _park_signals() -> void:

	g.begin_story(3, false, 35200., 431)
	for i in 86: tick()
	Input.action_release("gas")
	for i in 500:
		_wait_park(1)
		if g.speed == 0.: break
	var where: float = g.distance
	_wait_park(160)
	g.pause_run()
	_wait_park(660)
	g.resume_run()
	_wait_park(100)
	check(not t.heard.has(&"idle_stop") and t.parked.still < 5., "pause and coasting time are not idle time")
	Input.action_press("left_bank")
	_wait_park(770)
	check(t.heard.has(&"idle_check") and not t.heard.has(&"idle_left"), "held steering predating the question is not a reply")
	Input.action_release("left_bank")
	_wait_park(6)
	Input.action_press("right_bank")
	_wait_park(6)
	Input.action_release("right_bank")
	check(not t.heard.has(&"idle_right"), "leave a beat to change the answer")
	_wait_park(60)
	check(t.heard.has(&"idle_right") and absf(g.distance - where) < .02, "right instead of left at a standstill")
	for i in 140: tick()
	Input.action_release("gas")
	Input.action_press("brake")
	_wait_park(710)
	check(t.heard.has(&"idle_reverse"), "reverse the challenge at the second stop")
	Input.action_press("left_bank")
	_wait_park(70)
	Input.action_release("left_bank")
	Input.action_release("brake")
	check(t.heard.has(&"idle_opposite"), "a second deliberate opposite answer")

	g.begin_story(0, false, 0., 431)
	_wait_park(60 * 51)
	check(t.heard.has(&"bean_still") and t.heard.has(&"idle_start") and t.heard.has(&"idle_quiet"), "one cold opening, then give the song room")
	_wait_park(300)
	for i in 85: tick()
	Input.action_release("gas")
	check(t.heard.has(&"idle_back"), "real departure after a long silence")

	g.begin_story(4)
	_wait_park(1100)
	check(t.heard.has(&"idle_check") and g.eclipse.wave < 0 and g.elapsed == 0., "preflight can answer without starting a boss wave")
	for i in 3:
		_space(true)
		_space(false)
		_wait_park(12)
	_wait_park(60)
	check(t.heard.has(&"idle_taps") and g.arcade.energy == 0., "three between-frame taps, no spent fuel")
	g.begin_express(1)
	g._launch()
	Input.action_press("gas")
	Input.action_press("brake")
	_wait_park(540)
	check(t.heard.has(&"idle_pedals") and g.speed == 0., "both pedals in an express stage")
	Input.action_release("gas")
	_wait_park(90)
	check(t.heard.has(&"idle_wrong_pedal"), "release the wrong pedal on purpose")
	Input.action_release("brake")
	g.home()
	g.start_run()
	_wait_park(240)
	for i in 2:
		for j in 12: tick()
		Input.action_release("gas")
		Input.action_press("brake")
		_wait_park(90)
		Input.action_release("brake")
	_wait_park(210)
	check(t.heard.has(&"idle_inch") and g.distance < 20., "two actual nudges in free drive")

func _hold_still(frames:int) -> void:
	# Isolate the timing and input edges from opponent pathfinding.
	for i in frames:
		Audio._physics_process(DT)
		g.elapsed+=DT
		g.start_grace=maxi(0,g.start_grace-1)
		t.step(DT,g.distance)

func _park_variations() -> void:
	var answers:= {
		"L": &"idle_left", "LRL": &"idle_wiggle", "RL": &"idle_fix",
		"B": &"idle_both", "X": &"idle_tap", "S": &"idle_brake", "late": &"idle_late", "same": &"idle_same"
	}
	for action in answers:
		g.begin_story(3, false, 35200., 431)
		g.departed = true
		if action == "same": t.jokes[&"idle_right"] = true
		_hold_still(1950 if action == "late" else 1020)
		var command: String = "R" if action in ["same", "late"] else action
		for button in command:
			if button in ["L", "B"]: Input.action_press("left_bank")
			if button in ["R", "B"]: Input.action_press("right_bank")
			if button == "X": Input.action_press("thrust")
			if button == "S": Input.action_press("brake")
			_hold_still(5)
			Input.action_release("left_bank")
			Input.action_release("right_bank")
			Input.action_release("thrust")
			Input.action_release("brake")
			_hold_still(7)
		_hold_still(60)
		check(Audio.radio_key == answers[action], "steering reply " + action)
		var calls: int = Audio.plays
		_hold_still(60 * 70)
		check(calls + 1 == Audio.plays and t.heard.has(&"knock_offer"), "one offer, no repeating reminders " + action)
	g.begin_story(3, false, 35200., 431)
	g.departed = true
	_hold_still(420)
	g.speed = 85.
	g.throttle = true
	_hold_still(1)
	g.distance += 180.
	_hold_still(150)
	g.speed = 0.
	g.throttle = false
	_hold_still(440)
	check(t.heard.has(&"idle_stop") and t.heard.has(&"idle_again"), "leaves on cue and deliberately stops again")
	g.begin_story(2, false, 26300., 431)
	g.departed = true
	_hold_still(1020)
	for i in 85: tick()
	Input.action_release("gas")
	check(t.heard.has(&"idle_go") and not t.heard.has(&"idle_quiet"), "launch instead of turning")
	g.begin_story(0, false, 0., 431)
	g._launch()
	Input.action_press("gas")
	Input.action_press("brake")
	_wait_park(450)
	check(t.heard.has(&"idle_pedals") and not t.heard.has(&"bean_list"), "real pedal conflict preempts the long opening")
	Input.action_release("brake")
	_wait_park(95)
	Input.action_release("gas")
	check(not t.heard.has(&"idle_wrong_pedal") and g.speed > 0., "release the brake and go without another reminder")
	g.begin_story(3, false, 35200., 431)
	g.departed = true
	g.traffic.rank = 3
	_hold_still(75)
	g.traffic.rank = 6
	_hold_still(360)
	check(t.heard.has(&"idle_pass") and not t.heard.has(&"idle_stop"), "waited until the last rival passed")
	g.story.pending = {"chapter": 3, "rank": 1, "won": true}
	t.finish_line()
	check(Audio.radio_key == &"idle_comeback", "from a parked last place to victory")
	for braking in [true, false]:
		g.begin_story(2, false, 2. * g.Book.LENGTH + g.Book.FINISH - 60., 431)
		g.departed = true
		g.speed = 7.
		g.braking = braking
		g.traffic.rank = 1
		_hold_still(1)
		g.speed = 0.
		_hold_still(420)
		check(t.heard.has(&"idle_finish"), "stopped within sight of the finish")
		g.traffic.rank = 2
		_hold_still(60)
		g.speed = 12.
		g.throttle = true
		g.braking = false
		_hold_still(1)
		check(Audio.radio_left == 0., "clear the finish as soon as the driver moves")
		g.story.pending = {"chapter": 2, "rank": 2, "won": false}
		t.finish_line()
		check(t.heard.has(&"idle_gift") == braking, "only a deliberate brake cost the win " + str(braking))
	g.begin_story(2, false, 26500., 431)
	g.departed = true
	_hold_still(290)
	t.event(&"damage", &"laser")
	_hold_still(215)
	check(not t.heard.has(&"idle_stop"), "no chatter on a forced stop")
	g.begin_story(2, true, 26500., 431)
	g.speed = 0.
	_hold_still(2200)
	check(not t.heard.has(&"idle_stop") and not t.heard.has(&"idle_check"), "demo cannot answer on the player's behalf")

func _delayed(id:StringName) -> void:
	check(not t.heard.has(id),"no instant reply "+str(id))
	g.elapsed+=.96
	t.choices.deliver(t)
	check(t.heard.has(id),"reaction "+str(id))
	wait_radio()

func _player_choices() -> void:
	for route in [-1,0,1]:
		g.begin_story(0,false,7080.,431)
		g.speed=117.
		t.plan=1 if route<0 else -1
		g.pilot.lateral=t.plan*12.
		t.choices.plaza(t,7520.,.08)
		check(not t.choices.faked,"a dodge is not a commitment")
		t.choices.plaza(t,7600.,.51)
		if route==0:
			g.pilot.lateral=12.
			t.choices.plaza(t,7900.,.42)
			t.heard[&"take_one"]=true
		g.pilot.lateral=g.Track.WING*route
		g.distance=8101.
		t._plaza(g.distance,8099.,DT)
		g.elapsed+=1.45
		g.distance=8280.
		t._plaza(g.distance,g.distance-2.,DT)
		var id:StringName=[&"fake_left",&"fake_middle",&"fake_right"][route+1]
		check(t.heard.has(id) and (route!=0 or t.recorded==id),"plaza feint "+str(id))
		wait_radio()
		t._plaza(g.distance,g.distance-2.,DT)
		check(Audio.radio_left==0.,"do not describe the same turn twice")
	for full in [true,false]:
		g.begin_story(0,false,5400.,431)
		g.distance=6000.
		g.events._select(g.distance)
		var e=g.events.active
		g.events.carrier.broadcast=true
		g.events.carrier.lane=-3.
		t.heard[&"drop_l"]=true
		t.choices.begin_drop(e,&"drop_l")
		g.arcade.energy=100. if full else 32.
		g.pilot.lateral=4.2
		Input.action_press("right_bank")
		g.distance=e.end()+1.
		t.choices.drop(t,e.start)
		Input.action_release("right_bank")
		t.complete()
		check(t.memory.get("missed_drop",false)!=full,"passing a drop with a full tank is sensible "+str(full))
	for side in [-1,1]:
		g.begin_story(1,false,18020.,431)
		t.memory.missed_drop=true
		t.introduced[g.events.DROP]=&"drop_l"
		g.distance=18400.
		g.speed=117.
		g.events._select(g.distance)
		var e=g.events.active
		g.events.carrier.broadcast=true
		g.events.carrier.lane=side*3.
		t.gaps_called[g.road.GAPS[-1]]=true
		t.step(DT,g.distance-1.)
		check(t.heard.has(&"drop_again_l" if side<0 else &"drop_again_r"),"second ferry uses actual cargo lane "+str(side))
		wait_radio()
		g.arcade.energy=55.
		g.distance=e.end()+1.
		g.pilot.lateral=-4.2
		g.events.carrier.taken=4 if side<0 else 0
		Input.action_press("left_bank")
		t.choices.drop(t,e.start)
		Input.action_release("left_bank")
		_delayed(&"drop_took" if side<0 else &"drop_skipped")
	for mode in 3:
		g.begin_story(1,false,11600.,431)
		g.speed=117.
		t.upper=true
		g.pilot.upper=true
		t.once(&"upper_bet")
		wait_radio()
		for bar:float in g.road.HURDLES:
			g.distance=g.road.HIGH+bar+1.
			g.pilot.lateral=4.2 if mode==1 else 4.2-1.2*g.road.opening(bar)
			g.road.upper_contacts(bar-1.,bar+1.,g.pilot,g.arcade)
			t._viaduct(g.distance,g.distance-2.)
			if mode==2: break
		g.pilot.upper=mode!=2
		g.distance=12400. if mode==2 else 13021.
		t._viaduct(g.distance,g.distance-2.)
		g.elapsed+=1.1
		g.distance+=132.
		t._viaduct(g.distance,g.distance-2.)
		var id:StringName=[&"bars_mirror",&"bars_all",&"bars_bail"][mode]
		check(t.heard.has(id) and t.wager==(0 if mode==2 else -1),"three panels "+str(id))
	g.begin_story(1,false,14500.,431)
	t.passed_ramp=true
	t.heard[&"bridge"]=true
	g.distance=14880.
	g.events._select(g.distance)
	var lift=g.events.active
	t.say(&"lift_l" if lift.side<0. else &"lift_r")
	wait_radio()
	g.pilot.lateral=-lift.side*g.Track.WING
	for d in [1.,320.]:
		var old:float=g.distance
		g.distance=lift.start+d
		g.road.course.advance(g.distance)
		g.events.step(old,g.distance,DT)
		t.step(DT,old)
	check(t.heard.has(&"bars_switch"),"chose the other high lane")
	for mode in 3:
		var early:=mode==0
		g.begin_story(2,false,21305.,431)
		var tap:=-1
		var brake:=-1
		for i in 1900:
			if early and tap<0 and Audio.radio_key==&"count_in" and Audio.radio_left<1.54 and t.counting: tap=i
			if not early and brake<0 and t.heard.has(&"count_go"): brake=i+16
			if brake>0 and i==brake: Input.action_press("brake")
			if brake>0 and i==brake+29: Input.action_release("brake")
			# Clear the sweep while she talks, or stay in the beam and cut the reply.
			if mode==1 and brake>0 and i==brake+36: Input.action_press("right_bank")
			if mode==1 and brake>0 and i==brake+53: Input.action_release("right_bank")
			# The sweep moved with the longer route. Take a real laser hit while she is still talking.
			if mode==2 and Audio.radio_key==&"count_brake" and Audio.radio_left<1.5 and g.arcade.hits==0:
				g.arcade.immunity=0.
				g.arcade.damage(&"laser",g.distance,g.pilot.lateral,g.pilot.lateral)
			if not early and tap<0 and t.heard.has(&"count_brake") and Audio.radio_left<.12: tap=i
			if tap>=0 and i-tap in [0,5]: _space(i==tap)
			tick()
			if g.distance>25300. or g.arcade.destroyed or (tap>=0 and i>tap+200): break
		_space(false)
		Input.action_release("brake")
		Input.action_release("gas")
		Input.action_release("right_bank")
		if early: check(t.heard.has(&"count_before"),"nitro before the first number")
		elif mode==1: check(t.heard.has(&"count_brake") and t.heard.has(&"count_after"),"brake, avoid the laser, tap as she stops")
		else: check(g.arcade.hits>0 and t.heard.has(&"count_brake") and not t.heard.has(&"count_after"),"a laser hit cancels the punchline")
		check(not t.heard.has(&"count_four") and not t.heard.has(&"count_good"),"do not contradict the brake or early tap")
	g.begin_story(2,false,25000.,431)
	t.heard[&"radio_04"]=true
	g.speed=120.
	for n in 2:
		g.distance=[25700.,26940.][n]
		g.pilot.lateral=5.
		t.choices.portal(t,{"anchor":g.distance,"hot":false,"touched":false,"x":-4.2})
		_delayed(&"dark_cut" if n==0 else &"dark_twice")
	_test_link_choices()
	_late_choices()

func _start_link(which:int) -> void:
	g.begin_express(which)
	g._launch()
	t.say(g.Book.LINK_CUES[which])
	wait_radio()
	g.elapsed=7.
	g.speed=120.

func _test_link_choices() -> void:
	g.begin_express(3)
	g._launch()
	for i in 1300:
		tick()
		if t.heard.has(&"ramps_neither") or g.distance>1800.: break
	Input.action_release("gas")
	check(t.heard.has(&"ramps_neither"),"stay in the middle between the two dawn trucks")
	g.begin_express(0)
	g._launch()
	var old:float=g.distance
	var pick_at:=-1.
	var blocked:=false
	for i in 1250:
		if g.distance>704. and old<=704.: Input.action_press("right_bank")
		if g.distance>763. and old<=763.: Input.action_release("right_bank")
		old=g.distance
		tick()
		if pick_at<0. and t.choices.pending==&"ramp_pick":
			pick_at=g.elapsed
			blocked=Audio.radio_key==&"freight_bet" and Audio.radio_left>1.
			print("RAMP PICK t=",pick_at," radio=",Audio.radio_key," remaining=",Audio.radio_left)
		if t.heard.has(&"ramp_pick") or g.distance>2400.: break
	Input.action_release("gas")
	Input.action_release("right_bank")
	check(t.heard.has(&"ramp_dodge") and pick_at>0.,"steer away at the ramp, then launch from the next truck")
	if blocked:
		check(not t.heard.has(&"ramp_pick") and not t.jokes.has(&"ramp_pick") and t.choices.pending==&"","keep the shield offer intact and drop the late quip")
		wait_radio()
		# A fresh launch on a clear channel can still earn the unused line.
		t.choices.ramp(t,{"x":0.,"anchor":g.distance-1.,"touched":false,"launched":true,"serial":2})
		_delayed(&"ramp_pick")
	else:
		check(t.heard.has(&"ramp_pick") and g.elapsed-pick_at<=1.,"timely reply to switching ramps")
	var e:={"x":0.,"anchor":580.,"touched":false,"launched":false,"serial":0,"express_ramp":false}
	for jumped in [false,true]:
		_start_link(3)
		t.jokes[&"ramp_pick"]=true
		g.pilot.lateral=0.
		g.distance=481.
		e.merge({"serial":0,"anchor":480.,"x":-4.2,"launched":false},true)
		t.choices.ramp(t,e)
		g.distance=1141.
		e.merge({"serial":1,"anchor":1140.,"x":4.2,"launched":jumped},true)
		t.choices.ramp(t,e)
		_delayed(&"ramps_one" if jumped else &"ramps_none_again")
	for brake in [true,false]:
		_start_link(1)
		if brake:
			g.braking=true
			g.distance=433.
			t.choices.traffic(t,432.)
			g.braking=false
			g.distance=461.
			e.merge({"serial":0,"anchor":460.,"x":4.2,"express_ramp":true,"launched":true},true)
			t.choices.ramp(t,e)
			g.distance=640.
			t.choices.traffic(t,639.)
			_delayed(&"deck_brake")
		g.flight.fast_lanes=1
		g.flight.express=true
		g.flight.entry=4130.
		g.distance=4263.
		g.arcade.energy=75.
		t.choices.traffic(t,4262.)
		_delayed(&"deck_recover" if brake else &"deck_free")
		g.flight.express=false
		g.distance=4440.
		t.choices.traffic(t,4439.)
		_delayed(&"deck_leave")
	_start_link(2)
	g.distance=530.
	g.pilot.lateral=-4.2
	t.choices.portal(t,{"x":-4.2,"touched":false})
	g.distance=1110.
	t.choices.portal(t,{"x":4.2,"touched":true})
	_delayed(&"gate_follow")
	for side in [-1,1]:
		g.pilot.lateral=side*4.2
		g.distance+=1850.
		t.choices.portal(t,{"x":g.pilot.lateral,"touched":false})
	_delayed(&"gate_fix")

func _late_choices() -> void:
	for side in [-1,0,1]:
		g.begin_story(3)
		g.speed=117.
		t.bluff=1
		t._light_courier(-1)
		t.heard[&"corrected"]=true
		t.chosen=side
		t.committed_at=0.
		g.elapsed=1.3
		g.distance=38700.
		t._switch_bridge(g.distance)
		var id:StringName=[&"truth_right",&"truth_middle",&"truth_wrong"][side+1]
		check(t.heard.has(id) and t.plan==side,"corrected courier goes to actual road "+str(id))
	for side in [0,1]:
		g.begin_story(3)
		g.speed=140.
		g.distance=37500.
		t.defiance=5
		t.memory.route=0
		t._river(g.distance,g.distance-1.)
		wait_radio()
		for at:float in [38320.,38450.,38551.]:
			var old:float=g.distance
			g.distance=at
			g.pilot.lateral=g.Track.WING*(-1 if at<38400. else (1 if at<38550. else side))
			t._river(g.distance,old)
		g.elapsed+=1.35
		g.distance=38725.
		t._river(g.distance,g.distance-2.)
		check(t.plan==side and t.heard.has(&"escort_twist" if side==0 else &"escort_side"),"escort switched before commitment "+str(side))
	g.begin_story(4)
	t.memory.bluffed=true
	var f=g.eclipse
	f.phase=1
	f.wave=4
	f.gate_x=8.4
	f.beat=2.8
	f.ring_time=6.
	t.step(DT,g.distance)
	wait_radio()
	f.beat=5.
	g.pilot.lateral=-6.
	Input.action_press("left_bank")
	t.step(.3,g.distance)
	Input.action_release("left_bank")
	t.missed(&"miss_ring")
	t.step(1.,g.distance)
	check(t.heard.has(&"ring_doubt"),"opposite control after true ring call")
	wait_radio()
	f.wave=5
	f.hp=5
	t.event(&"lance",&"eclipse")
	_delayed(&"ring_solo")
	g.begin_story(4)
	f.phase=1
	f.wave=3
	t.shot_wave=3
	t.say(&"shot_now")
	wait_radio()
	f.armed=true
	g.braking=true
	t.step(.38,g.distance)
	t.missed(&"miss_hold")
	f.wave=4
	_delayed(&"shot_brake")
	for moves in [[1,-1],[-1,1],[-1,1,-1],[1,-1,1]]:
		g.begin_story(4)
		t.memory.bluffed=true
		t.memory.take=&"fake_middle"
		t.decide_tape(15.2,DT)
		wait_radio()
		t.decide_tape(16.2,DT)
		var clock:=17.2
		for side:int in moves:
			var action:StringName=&"left_bank" if side<0 else &"right_bank"
			Input.action_press(action)
			for i in 24:
				t.decide_tape(clock,DT)
				clock+=DT
			Input.action_release(action)
			t.decide_tape(clock,DT)
		var keep:bool=moves.back()<0
		var twitch:StringName=&"right_bank" if keep else &"left_bank"
		Input.action_press(twitch)
		for i in 8: t.decide_tape(clock+DT*i,DT)
		Input.action_release(twitch)
		t.decide_tape(21.,DT)
		var id:=&"tape_rescue" if keep else &"tape_change"
		if moves.size()>2: id=&"tape_many_keep" if keep else &"tape_many_erase"
		check(t.heard.has(id) and 20.9+Audio.radio_left<f.FILM,"tape countersteer ignores a twitch "+str(id))
		wait_radio()
		t.play_tape()
		check(t.heard.has(&"fake_middle")==keep,"only replay if last committed choice is left")

func _test() -> void:
	if OS.get_cmdline_user_args().has("--stunts-only"):
		preload("res://tests/parked_stunts_checks.gd").new().run(self)
		print("STUNT CHECKS ",checks," failed=",failed)
		get_tree().quit(failed)
		return
	if OS.get_cmdline_user_args().has("--supply-only"):
		preload("res://tests/radio_run_checks.gd").new().run(self)
		print("SUPPLY CHECKS ",checks," failed=",failed)
		get_tree().quit(failed)
		return
	if OS.get_cmdline_user_args().has("--park-only"):
		preload("res://tests/parked_checks.gd").new().run(self)
		print("PARK CHECKS ",checks," failed=",failed)
		get_tree().quit(failed)
		return
	var valid:bool=Audio.TOWER.size()>=110 and Audio.TOWER.has(&"passenger") and Audio.misses==0
	for id in Audio.TOWER:
		var clip:AudioStream = Audio.sounds.get(id)
		valid=valid and clip!=null and clip.get_length()>.45 and not "[" in Audio.TOWER[id]
		valid=valid and Audio.files[id].begins_with("res://assets/audio/tower/")
	check(valid,"all takes and subtitles")
	preload("res://tests/outer_checks.gd").new().run(self)
	for pad in [false,true]:
		g.pad=pad
		var suffix:="_pad" if pad else "_key"
		g.begin_story(0)
		Input.action_press("gas")
		t.start_prompt()
		check(Audio.radio_left==0.,"already on throttle "+suffix)
		Input.action_release("gas")
		t.start_prompt()
		check(Audio.radio_key==StringName("start"+suffix),"stationary start "+suffix)
		wait_radio()
		t.start_prompt()
		check(Audio.radio_left==0.,"no repeated throttle lesson "+suffix)
		t.story_cue(1)
		wait_radio()
		g.arcade.energy=25.
		g.distance=g.Book.FIRST_CELLS
		t.step(DT,g.distance)
		check(Audio.radio_key==StringName("mic"+suffix),"radio asks for the right control "+suffix)
		g.begin_story(4)
		t.story_cue(8)
		check(Audio.radio_key==StringName("fight"+suffix),"combat control "+suffix)
		g.begin_story(0)
		g.pilot.bank_time=.2
		t.step(DT,g.distance)
		g.pilot.cancel_bank()
		check(t.lessons.has(StringName("drift"+suffix)),"skip known drift "+suffix)
	g.pad=false
	g.begin_story(4,true)
	t.story_cue(8)
	check(Audio.radio_key==&"radio_08","no device prompts in auto mode")
	_driver_calls()
	_last_shift()
	_short_answers()
	_tricks()
	_late_calls()
	for route in [-1,1,0]:
		plaza(route,3)
		g.story.enter(3)
		g.start_run()
		g.distance=37500.
		g.speed=130.
		t.step(DT,37498.)
		check(t.plan==route and g.vistas.river.guide_side==route and g.traffic.guide_side==route,"route affects next guide "+str(route))
		wait_radio()
		g.distance=38551.
		g.pilot.lateral=g.Track.WING if route==0 else route*g.Track.WING
		t.step(DT,38549.)
		check(not t.heard.has(&"guide_rebel") and not t.heard.has(&"guide_follow"),"wait for actual river route")
		g.elapsed+=1.3
		g.distance=38880.
		t.step(DT,38878.)
		check(Audio.radio_key==(&"guide_rebel" if route==0 else &"guide_follow"),"river response "+str(route))
	plaza(1,1)
	plaza(-1,1)
	g.begin_story(0,false,g.Book.COURT_PREVIEW)
	check(t.memory.is_empty(),"fresh campaign")
	tick()
	g.pause_run()
	var remaining:=Audio.radio_left
	for i in 90: tick()
	check(remaining>0. and Audio.radio_left==remaining and Audio.radio.stream_paused,"pause freezes speech")
	g.resume_run()
	tick()
	check(Audio.radio_left<remaining and not Audio.radio.stream_paused,"resume")
	g.begin_story(0,false,g.Book.COURT_PREVIEW)
	g.distance=8101.
	g.pilot.lateral=-g.Track.WING
	t.step(DT,8099.)
	check(t.plan==2 and not t.heard.has(&"gold_wrong"),"no rebuke without advice")
	g.begin_story(0,false,g.Book.COURT_PREVIEW)
	g.arcade.shields=1
	t.step(DT,7078.)
	wait_radio()
	g.distance=8101.
	g.pilot.lateral=-g.Track.WING
	g.traffic.rank=3
	t.step(DT,8099.)
	wait_radio()
	g.distance=9110.
	g.elapsed+=5.
	t.step(DT,9090.)
	g.elapsed+=1.
	g.distance=9200.
	g.road.course.advance(g.distance)
	g.traffic.rank=1
	t.leading=.7
	t.step(DT,9198.)
	check(Audio.radio_key==&"report_first","disobedience and a real lead")
	g.arcade.damage(&"wall",g.distance,0.,0.)
	check(Audio.radio_key==&"last","zero shield interrupts report")
	g.arcade.immunity=0.
	g.arcade.damage(&"wall",g.distance,0.,0.)
	g.radio(13)
	g.start_run()
	check(not t.memory.has("route") and t.failure==9200. and t.attempts==1,"retry rolls back route but remembers loss")
	g.distance=9250.
	t.step(DT,9248.)
	check(Audio.radio_key==&"retry_ok","past last wreck")
	for action in [0,1,2]:
		g.begin_story(0)
		t.story_cue(1)
		wait_radio()
		g.elapsed=8.
		g.arcade.energy=100.
		g.distance=g.Book.FIRST_CELLS
		t.step(DT,g.distance)
		var end:float=t.response
		# Allow the full response window after either device's recorded prompt.
		for i in ceili((end-g.elapsed+3.1)/DT):
			g.elapsed+=DT
			Audio._physics_process(DT)
			g.arcade.mode=&"manual" if action>0 and g.elapsed>end and g.elapsed<end+1.08 else &""
			if action>0 and g.elapsed>end and g.elapsed<end+action*action*.32: Input.action_press("thrust")
			else: Input.action_release("thrust")
			t.step(DT,g.distance)
		if action==0:
			check(not t.acknowledged and not t.heard.has(&"mic_no") and t.response<0.,"no chatter when pilot stays silent")
		else: check(t.heard.has(&"mic_yes" if action==1 else &"mic_loud"),"mic response "+str(action))
	for hit in [false,true]:
		g.begin_story(1)
		t.story_cue(3)
		wait_radio()
		g.distance=10400.
		g.speed=135.
		t.step(DT,10398.)
		check(not t.heard.has(&"upper_bet"),"no wager on the lower approach")
		g.pilot.lateral=4.2
		t.step(DT,10398.)
		check(t.heard.has(&"upper_bet"),"wager offered while approaching the upper lane")
		wait_radio()
		g.distance=11000.
		t.step(DT,10998.)
		wait_radio()
		g.distance=11400.
		g.pilot.lateral=4.2
		t.step(DT,11398.)
		wait_radio()
		g.distance=11901.
		g.pilot.upper=true
		t.step(DT,11899.)
		if hit: t.event(&"damage",&"hurdle")
		g.distance=13021.
		g.pilot.upper=false
		t.step(DT,13019.)
		check(not t.heard.has(&"upper_lose") and not t.heard.has(&"upper_win"),"wait to see the landing")
		g.elapsed+=1.
		g.distance+=135.
		t.step(DT,13154.)
		check(Audio.radio_key==(&"upper_lose" if hit else &"upper_win"),"bet settled after upper road "+str(hit))
		t.complete()
		g.story.enter(3)
		g.start_run()
		g.distance=35000.
		t.step(DT,34998.)
		check(Audio.radio_left<=0. and t.memory.bet==(-1 if hit else 1),"remember the wager silently "+str(hit))
		t.sign_off()
		check(Audio.radio_key==(&"drink_owed" if hit else &"drink"),"remember who owes the drink "+str(hit))
	for marker:int in [200,400,600,800]:
		g.begin_story(1)
		g.speed={200:60.,400:117.,600:180.,800:264.}[marker]
		for i in 2:
			wait_radio()
			var front:float=g.road.GAPS[i]-17.
			var key:="gap" if i==0 else "gap_ok"
			if marker!=800: key+="_"+str(marker)
			for d:int in [800,600,400,200]:
				if d<marker: break
				g.distance=front-d+1.
				t.step(DT,g.distance-2.)
			check(Audio.radio_key==StringName(key) and t.gap_front==front,"span %d called at %d m"%[i+1,marker])
	_context_checks()
	_icey_board()
	_board_wait()
	_two_wins()
	_classifications()
	_secrets()
	_manual_replies()
	_driver_replies()
	_driver_outcomes()
	_fire_on_call()
	_park_signals()
	_park_variations()
	preload("res://tests/parked_stunts_checks.gd").new().run(self)
	preload("res://tests/parked_checks.gd").new().run(self)
	_player_choices()
	preload("res://tests/radio_run_checks.gd").new().run(self)
	_passenger_audio()
	_night_voice()
	_outlooks()
	g.begin_story(2)
	played.clear()
	t.story_cue(4)
	wait_radio()
	for at in [22000.,24200.,25201.,25600.,28000.,29200.]:
		g.distance=at
		t.event(&"reward",&"near")
		t.event(&"scrape",&"wall")
		t.step(DT,at-2.)
		wait_radio()
	check(played==[&"radio_04"],"clean laser run keeps the music clear")
	t.complete()
	g.story.enter(3)
	g.start_run()
	t.story_cue(5)
	check(Audio.radio_key==&"laser_clean","wait for rain before acknowledging a clean tunnel")
	wait_radio()
	t.step(DT,30000.)
	check(Audio.radio_key==&"radio_05","continue directly into rendezvous instructions")
	g.begin_story(4)
	t.memory.bet=1
	t.story_cue(11)
	t.sign_off()
	check(Audio.radio_key==&"radio_11","do not cut off the reconnect")
	for i in 480: Audio._physics_process(DT)
	t.sign_off()
	check(Audio.radio_key==&"drink","settle the bet while flight ticks are suspended")
	for route in [-1,0,1]:
		# Enter the fork from the real approach. Starting on the inverted deck
		# would also generate a second set of starting pickups on that deck.
		g.begin_story(3,false,g.Book.SKYWAY_PREVIEW)
		# A slower approach leaves time for the navigator to choose the
		# rendezvous from chapter one's route during the preview itself.
		t.memory.route=route
		# The standing approach now reaches the radio decision window.
		t.memory.route=route
		for i in 720:
			if g.distance>=g.Track.Skyway.INVERT: break
			g.pilot.lateral=route*g.Track.WING*smoothstep(g.Track.Skyway.OPEN,g.Track.Skyway.FORK,g.distance)
			tick()
		check(g.distance>=g.Track.Skyway.INVERT and g.traffic.following_guide and g.arcade.energy>0.,"draft on guided road "+str(route))
		g.traffic.guide_side=0 if route!=0 else -1
		tick()
		check(not g.traffic.following_guide,"no draft across forks "+str(route))
	g.begin_story(4)
	for key in [&"miss_ring",&"miss_hold",&"miss_center"]:
		wait_radio()
		t.missed(key)
		check(Audio.radio_left==0.,"hold hint on first miss "+key)
		t.missed(key)
		check(Audio.radio_key==key,"help with missing step "+key)
	g.home()
	g.start_run()
	g._launch()
	for i in 162: tick()
	check(Audio.radio_key==&"free" and g.ui.visible,"endless radio with subtitles")
	g.home()
	check(Audio.radio_left==0. and not Audio.radio.playing,"return to menu")
	print("TOWER CHECKS ",checks," failed=",failed)
	get_tree().quit(failed)


func _icey_board() -> void:
	var saved: Dictionary = g.profile.drive_lines.duplicate()
	g.profile.drive_lines.erase(&"riff_board_icey")
	g.begin_story(0, false, 0., 431)
	t.plan = -1
	t.chosen = 1
	t.clean = true
	t.trip.cue(&"gold")
	t.complete()
	g.story.enter(1)
	t.begin(g)
	t.trip.cue(&"upper_call")
	t.passed_ramp = true
	t.upper = false
	g.distance = g.story.offset + g.Book.FINISH
	g.traffic.player_finish = 102.62
	g._finish_chapter()
	g._cross(.55)
	g._cross(1.9)
	wait_radio()
	var row: Dictionary = g.story.pending
	var route: Dictionary = t.trip.current
	check(route.get("high", true) == false and t._board_result(row).front() == "icey", "two ignored calls unlock ICEY")
	route.fork = -1
	check(not t._board_result(row).has("icey"), "obeyed the fork")
	route.fork = 1
	route.high = true
	check(not t._board_result(row).has("icey"), "used the upper road")
	route.erase("high")
	check(not t._board_result(row).has("icey"), "no audible upper call")
	route.high = false
	t.standings_idle(14.)
	check(Audio.radio_key == &"riff_board_icey" and Audio.radio_active(), "ICEY on standings")
	wait_radio()
	t.open_board()
	t.standings_idle(14.)
	check(Audio.radio_key != &"riff_board_icey" and Audio.radio_active(), "ICEY once then normal result")
	wait_radio()
	g.profile.drive_lines = saved
	g.profile.save()

func _board_wait() -> void:
	var saved: Dictionary = g.profile.drive_lines.duplicate()
	g.profile.drive_lines.clear()
	g.begin_story(0, false, 0., 431)
	g.distance = g.Book.FINISH
	g.traffic.rank = 1
	g.traffic.player_finish = 102.62
	g._finish_chapter()
	g._cross(.55)
	g._cross(1.9)
	wait_radio()
	var row: Dictionary = g.story.pending
	row.previous = {}
	for place in 6:
		row.rank = place + 1
		check(t._board_result(row).back() == ["win", "second", "third", "fourth", "back", "back"][place], "results rank " + str(place + 1))
	row.rank = 1
	row.previous.time = 105.
	var best: Dictionary = g.profile.records[0]
	var original = best.time
	best.time = row.time
	Audio.voice_enabled = false
	t.standings_idle(30.)
	check(t.board_beat == 0 and g.ui.idle == 0., "muted standings stay quiet")
	Audio.voice_enabled = true
	t.quiet = 3.
	t.standings_idle(12.)
	check(t.board_beat == 0, "let the player read")
	t.standings_idle(1.1)
	check(Audio.radio_key == &"riff_board_win_pb", "first place with a time record")
	wait_radio()
	t.standings_idle(24.)
	check(Audio.radio_key == &"riff_board_wind", "actual next destination")
	check(t.departure() == "cut", "click during the invitation")
	wait_radio()
	for delay in [0., 2., 2.1, 14.9, 15.]:
		g.ui.age = t.nudge_end + delay
		var expected: String = "fast" if delay <= 2. else ("slow" if delay >= 15. else "")
		check(t.departure() == expected, "departure timing " + str(delay))
	Audio.voice_enabled = false
	check(t.departure().is_empty(), "mute cancels departure")
	Audio.voice_enabled = true
	g.ui.age = 101.
	t.standings_idle(55.)
	check(t.board_beat == 2, "not longer than the race yet")
	g.ui.age = 108.
	t.standings_idle(1.)
	check(Audio.radio_key == &"riff_board_long", "longer than the race")
	wait_radio()
	check(t.departure() == "long", "remember the last joke")
	g.continue_stage()
	check(not Audio.radio_active(), "leave the result joke on the board")
	g._cross(1.)
	check(Audio.radio_key == &"riff_depart_long" and Audio.radio_active(), "reply in the next starting grid")
	wait_radio()
	t.grid_reply("long")
	check(not Audio.radio_active(), "no duplicate grid reply")
	t.open_board()
	check(t.departure().is_empty(), "no reply before the invitation")
	best.time = original
	g.profile.drive_lines = saved
	g.profile.save()
