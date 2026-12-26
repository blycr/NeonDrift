extends Node

const DT:=1./60.
var mode: String
var g
var d
var failures:=0

func _ready() -> void:
	g=get_parent()
	d=g.traffic
	set_physics_process(false)
	g.set_physics_process(false)
	if mode=="race_field":
		call_deferred("_field")
		return
	if mode=="race_cutfilm":
		call_deferred("_start_film")
		return
	call_deferred("_cuts" if mode in ["race_cuts","race_cutview"] else "_run")

func _start_film() -> void:
	# Run the recorded first race in full so the finish board is genuine.
	var take=preload("res://tests/line_checks.gd").new()
	take.g=g
	take.mode="line_film"
	take._start()
	g._launch()
	for frame in 18000:
		if g.phase!=g.Phase.RUNNING or g.distance>=g.Book.FINISH-340.: break
		for code in take.keys.get(frame,[]): take._key(absi(code),code>0)
		_drive(1)
	take.free()
	Audio.clear_scene()
	g.ui.open(&"")
	check(g.phase==g.Phase.RUNNING and g.distance>=g.Book.FINISH-340.,"full race before finish shot")
	if failures:
		get_tree().quit(failures)
		return
	g._update_display()
	g.set_physics_process(true)
	set_physics_process(true)

func _physics_process(_dt:float) -> void:
	Input.action_press("gas")
	if g.phase==g.Phase.STANDINGS and g.ui.age>=5.:
		var saved=g.profile.get_script().new()
		saved.path=g.profile.path
		saved.load_data()
		var best:Dictionary=saved.records[0]
		var result:Dictionary=g.story.pending
		check(best.get("peak_kmh",0)>=result.peak_kmh and best.get("rank",7)<=result.rank and best.get("time",INF)<=result.time+.00001 and best.get("points",-1)>=result.points,"saved before continue")
		_click()
	if (g.story.link and g.elapsed>3.85) or Engine.get_physics_frames()>1500:
		set_physics_process(false)
		g.set_physics_process(false)
		Input.action_release("gas")
		check(g.story.link and g.distance>120. and g.phase==g.Phase.RUNNING,"film reached the next race")
		if failures: get_tree().quit(failures)
		else: Audio.finish_capture()

func check(ok:bool,detail:String) -> void:
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",detail)

func _drive(steps:int) -> void:
	for t in steps:
		g.world_time+=DT
		Audio._physics_process(DT)
		g._drive(DT)

func _tick(frames:int) -> void:
	for i in frames:
		var delta:float=DT*Engine.time_scale
		Audio._physics_process(delta)
		g._physics_process(delta)

func _click(inside:=true) -> void:
	var ev:=InputEventMouseButton.new()
	ev.button_index=MOUSE_BUTTON_LEFT
	ev.pressed=true
	ev.position=(g.ui._region(0).get_center() if inside else Vector2(16.,16.))*g.ui.size.max(Vector2.ONE)/g.ui.SCREEN
	ev.set_meta("replay",true)
	g._input(ev)

func _cuts() -> void:
	# Exercise the real phase dispatch at both types of finish. A direct
	# express run has no city result. It must still enter the next chapter.
	for leg in 8:
		var city:=leg>>1
		if leg%2==0:
			g.begin_story(city,false,city*g.Book.LENGTH+g.Book.FINISH-1.,431)
			g.speed=g.BASE_SPEED
			Input.action_press("gas")
			_tick(1)
		else:
			g.begin_express(city)
			check(g.phase==g.Phase.COUNTDOWN and g.story.rows.is_empty(),"standalone link countdown")
			_tick(180)
			# Seed the road window at the far gate without playing four full races.
			g.distance=g.Book.FINISH
			g.road.reset(g.Book.SEEDS[city]+31891,g.distance)
			g.elapsed=128.
			d.player_finish=g.elapsed
			d.rank=3
			d.rivals[1].finish_time=126.5
			d.rivals[3].finish_time=123.2
			for car in d.rivals: car.s=g.distance-43.*(car.grid+1)
			g._finish_chapter()
		check(g.phase==g.Phase.CROSS,"finish "+str(leg))
		var points:int=g.story.total
		var duration:float=g.story.seconds
		var counts:int=Audio.heard.get(&"countdown",0)
		var signals:int=Audio.heard.get(&"go",0)
		var origin:Transform3D=g.camera.transform
		_tick(115)
		check(g.camera.position.distance_to(origin.origin)>2. and g.phase==g.Phase.CROSS,"tracking shot")
		_tick(66)
		check(g.phase==g.Phase.STANDINGS and g.ui.page==&"standings","stops before changing course")
		var snapshot:Dictionary=g.story.pending.duplicate(true)
		var board:Array=snapshot.standings
		check(board.size()==6 and board[snapshot.rank-1].driver==-1 and board[snapshot.rank-1].time==snapshot.time,"player placed by finish time")
		if leg%2==1:
			check(board[0].driver==3 and board[1].driver==1 and board[3].remaining==43. and board[5].remaining==215.,"time then distance order")
		await _capture("board-%d"%leg)
		var frozen:float=g.distance
		_click(false)
		_tick(610 if leg==0 else 40)
		check(g.phase==g.Phase.STANDINGS and g.distance==frozen and g.story.pending==snapshot and g.elapsed==snapshot.time and g.story.total==points and g.story.seconds==duration,"no timeout or click-through")
		if leg==2:
			var key:=InputEventKey.new()
			key.keycode=KEY_ENTER
			key.pressed=true
			g._input(key)
		elif leg==4:
			var button:=InputEventJoypadButton.new()
			button.button_index=JOY_BUTTON_A
			button.pressed=true
			g._input(button)
		else: _click()
		check(g.phase==g.Phase.CROSS and g.ui.page==&"depart","confirm resumes transition")
		_click()
		_tick(46)
		check(g.phase==g.Phase.GRID and g.ui.page==&"grid" and Engine.time_scale==1.,"reveal "+str(leg))
		check(g.story.link==(leg%2==0) and g.story.chapter==((leg+1)>>1),"correct destination")
		var start:float=g.distance
		var positions:=[]
		for rival in d.rivals: positions.append(rival.s)
		var deck:AudioStreamPlayer=Audio.decks[Audio.current]
		var playback:=deck.get_stream_playback()
		_tick(43)
		await _capture("grid-%d"%leg)
		_tick(28)
		if g.phase==g.Phase.GRID: _tick(1)
		for digit in [3,2,1]:
			check(g.phase==g.Phase.COUNTDOWN and g.ui.page==&"count" and g.count_ticks==digit*60,"digit "+str(digit))
			_tick(42)
			if digit!=2: await _capture("leg-%d-%d"%[leg,digit])
			_tick(17)
			var still:bool=g.elapsed==0. and d.race_clock==0. and g.speed==0. and g.distance==start and g.eclipse.age==0.
			for rival in d.rivals: still=still and rival.s==positions[rival.grid] and rival.pace==0.
			check(still and g.story.total==points and g.story.seconds==duration,"no early movement or scoring")
			_tick(1)
		check(g.phase==g.Phase.RUNNING and g.ui.page==&"go" and g.elapsed==0. and g.speed==0.,"GO at 180 ticks")
		check(Audio.heard.get(&"countdown",0)==counts+3 and Audio.heard.get(&"go",0)==signals+1,"three beeps and one GO")
		check(deck==Audio.decks[Audio.current] and deck.get_stream_playback()==playback and deck.get_meta("sound")==g.story.music(),"continuous stage music")
		check(g.eclipse.visible==g.boss(),"boss arrival after count only")
		_tick(8)
		await _capture("go-%d"%leg)
		check((g.distance>start)==(leg%2==0) and (g.boss() or d.race_clock>0.),"held and released throttle after GO")
		Input.action_release("gas")
		g.start_run()
		check(g.phase==g.Phase.COUNTDOWN and g.count_ticks==180 and g.story.total==points and g.story.seconds==duration,"restart keeps checkpoint")
	g.home()
	print("CUTS CHECK failures=",failures)
	if mode=="race_cutview" and not failures: Audio.finish_capture()
	else: get_tree().quit(failures)

func _capture(name_tag:String) -> void:
	if mode not in ["race_view","race_cutview"]: return
	g._update_display()
	g.ui.queue_redraw()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var output:=OS.get_environment("NEON_PROOF").path_join(name_tag+".jpg")
	check(get_viewport().get_texture().get_image().save_jpg(output,.96)==OK,"render "+name_tag)

func _run() -> void:
	g.begin_story(0)
	var origin:float=g.distance
	var start:float=d.racer.s
	for tick in 179: g._physics_process(DT)
	check(g.phase==g.Phase.COUNTDOWN and d.racer.s==start and d.race_clock==0.,"hold grid until GO")
	await _capture("01-count")
	g._physics_process(DT)
	check(g.phase==g.Phase.RUNNING,"green signal")
	for tick in 60: g._physics_process(DT)
	await _capture("02-launch")
	for tick in 240: g._physics_process(DT)
	var last:float=INF
	for car in d.rivals: last=minf(last,car.s-origin)
	print("SPRINT idle 5s player=",g.distance-origin," fifth=",last," rank=",d.rank)
	check(g.speed==0. and g.distance==origin and d.rank==6 and last>350. and g.arcade.hits==0,"all five run away without W")
	await _capture("03-idle")
	g.pause_run()
	var pos:float=d.racer.s
	var stamp:float=d.race_clock
	for tick in 100: g._physics_process(DT)
	check(d.racer.s==pos and d.race_clock==stamp,"pause stops every racer")
	g.resume_run()
	_drive(60)
	check(d.racer.s>pos+80.,"resume without throttle")
	g.start_run()
	check(d.rank==4 and d.racer.s==start and d.race_clock==0. and d.player_finish==INF,"retry resets the grid")
	g._launch()
	Input.action_press("gas")
	_drive(108)
	Input.action_press("brake")
	_drive(100)
	var stopped:float=g.distance
	pos=d.racer.s
	_drive(240)
	print("SPRINT brake 4s player=",g.distance-stopped," leader delta=",d.racer.s-pos)
	check(g.speed==0. and g.distance==stopped and d.racer.s-pos>350. and d.rank==6,"S stops only the player")
	Input.action_release("brake")
	Input.action_release("gas")
	for city in 4:
		g.begin_story(city)
		g._launch()
		# Run the actual traffic clock for 270 s without advancing the camera.
		if city==0: _drive(16200)
		else:
			for tick in 16200: d.advance(g.distance,0.,0.,tick*DT,DT,false)
		var times:=[]
		for car in d.rivals:
			times.append(snappedf(car.finish_time,.001))
		print("SPRINT city=",city+1," times=",times," rank=",d.rank)
		check(d.rank==6 and times.max()<270. and times.min()>90. and times.max()-times.min()>2.,"offscreen finishes, city "+str(city+1))
		for car in d.rivals: check(not car.active and not car.live,"finisher stays retired "+str(car.grid))
		if city==0:
			Input.action_press("gas")
			while g.phase==g.Phase.RUNNING and g.elapsed<520.: _drive(1)
			Input.action_release("gas")
			check(g.phase==g.Phase.CROSS and g.story.pending.rank==6 and not g.story.pending.won,"late player cannot steal a finish")
			if g.phase==g.Phase.CROSS:
				g._cross(.42)
				await _capture("04-loss")
				g._cross(3.)
				check(g.phase==g.Phase.STANDINGS and g.story.pending.standings[5].driver==-1,"last place on the board")
				_click()
				g._cross(1.)
				check(g.phase==g.Phase.GRID and d.rank==4 and d.racer.finish_time==INF and d.race_clock==0.,"city handoff clears finish order")
				_tick(48)
				await _capture("05-handoff")
				_tick(204)
				check(g.phase==g.Phase.RUNNING and g.distance==0. and d.race_clock==0.,"fresh start at GO")
				_tick(120)
				check(g.speed==0. and d.rank==6,"rivals launch without throttle")
	g.home()
	g.start_run()
	g._launch()
	_drive(600)
	check(g.distance==0. and d.rank==6 and d.racer.s>900.,"endless idle separation")
	# Two nearly simultaneous crossings. The faster vehicle travels further
	# during the tick, but crosses the stripe later.
	for win in [false,true]:
		g.begin_story(0,false,g.Book.FINISH-2.)
		for car in d.rivals:
			car.s=g.distance-300.
		var rival=d.rivals[g.Book.CHALLENGERS[0]]
		rival.s=g.Book.FINISH-(1.4 if win else .6)
		rival.pace=120.
		rival.x=-5.
		g.distance+=4.
		g.elapsed=DT
		d.advance(g.distance,0.,240.,DT,DT,false)
		check(d.rank==(1 if win else 2) and d.beaten(rival)==win,"same tick crossing "+str(win))
		g._finish_chapter()
		check(g.story.pending.won==win and g.story.pending.points==(5000 if win else 0),"winner and points locked")
		check(g.story.pending.standings[d.rank-1].driver==-1,"photo finish order matches result")
	g.begin_story(0)
	g._launch()
	var wreck=d.rivals[3]
	var at:float=wreck.s
	d._retire(wreck)
	wreck.recovery=1.65
	Input.action_press("gas")
	_drive(100)
	check(wreck.active and absf(wreck.s-at)<.5 and g.distance-wreck.s>90.,"restart from wreck site")
	g.arcade.energy=100.
	for frames in [65,65,49]:
		for down in [true,false]:
			var key:=InputEventKey.new()
			key.physical_keycode=KEY_SPACE
			key.pressed=down
			Input.parse_input_event(key)
			Input.flush_buffered_events()
		_drive(frames)
	Input.action_release("gas")
	last=INF
	for car in d.rivals: last=minf(last,g.distance-car.s)
	print("SPRINT nitro lead=",last," rank=",d.rank)
	check(d.rank==1 and last>55.,"nitro can leave the entire field behind")
	# A distant player sets the field's pace: a pilot far ahead eases off
	# for a slow player, a pilot far behind hunts a fast one down.
	var sample:=[]
	for speed in [95.,264.]:
		g.begin_story(1)
		g._launch()
		for car in d.rivals: car.s+=3300.
		var from:=[]
		for car in d.rivals: from.append(car.s)
		for i in 300:
			g.distance+=speed*DT
			g.road.advance(g.distance,i*DT,0.,0.)
			d.advance(g.distance,0.,speed,i*DT,DT,false)
		var run:=0.
		for car in d.rivals: run=maxf(run,car.s-from[car.grid])
		sample.append(run)
	check(sample[0]>0. and sample[0]<sample[1],"leaders ease off for a slow player "+str(sample))
	g.begin_story(1)
	g._launch()
	for car in d.rivals: car.s-=2000.
	var behind:=[]
	for car in d.rivals: behind.append(car.s)
	for i in 600:
		g.distance+=264.*DT
		g.road.advance(g.distance,i*DT,0.,0.)
		d.advance(g.distance,0.,264.,i*DT,DT,false)
	for car in d.rivals:
		check((car.s-behind[car.grid])/10.>d.CRUISE[car.grid]+40.,"trailing pilot hunts the player "+str(car.grid))
	g.begin_story(4)
	_tick(180)
	_drive(120)
	check(g.elapsed==0. and d.race_clock==0. and not d.racer.active,"solo boss waits for input")
	print("RACE CHECK failures=",failures)
	get_tree().quit(failures)

# Measure how closely the five rivals race the autopilot: gaps over time,
# frames spent within 40 m, swaps in running order and the finish board.
func _field() -> void:
	for ch in [0,1,2,3]:
		g.begin_story(ch,true)
		var near:=[0,0,0,0,0]
		var swaps:=0
		var order:=[]
		var frame:=0
		var spread_sum:=0.
		var samples:=0
		var racer_hits:=0
		var hits_seen:=0
		while frame<60*600 and g.phase!=g.Phase.CROSS and g.phase!=g.Phase.STANDINGS and g.phase!=g.Phase.RESULTS:
			_tick(1)
			frame+=1
			if g.arcade.hits>hits_seen:
				if g.arcade.damage_source==&"racer": racer_hits+=1
			hits_seen=g.arcade.hits
			if g.phase!=g.Phase.RUNNING: continue
			var now:=[]
			for car in d.rivals:
				if absf(car.s-g.distance)<40.: near[car.grid]+=1
				now.append([car.s,car.grid])
			now.append([g.distance,-1])
			now.sort()
			var ids:=now.map(func(p): return p[1])
			if not order.is_empty() and ids!=order: swaps+=1
			order=ids
			if frame%60==0:
				var lo:=INF
				var hi:=-INF
				for car in d.rivals:
					lo=minf(lo,car.s)
					hi=maxf(hi,car.s)
				spread_sum+=hi-lo
				samples+=1
			if frame%1800==0:
				var gaps:=[]
				for car in d.rivals: gaps.append(roundi(car.s-g.distance))
				print("FIELD ch=",ch," t=",frame/60," v=",roundi(g.speed*3.6)," gaps=",gaps)
		var board:=[]
		for row in d.standings(d.race_clock): board.append(row.driver)
		print("FIELD RESULT ch=",ch," rank=",d.rank," board=",board," near40=",near.map(func(n): return snappedf(n/60.,.1))," swaps=",swaps," spread=",roundi(spread_sum/maxf(1,samples))," clock=",snappedf(d.race_clock,.1)," hits=",g.arcade.hits," racer_hits=",racer_hits," blocks=",d.blocks)
	get_tree().quit(0)
