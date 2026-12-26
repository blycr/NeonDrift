extends RefCounted

func _clear() -> void:
	Input.action_release("left_bank")
	Input.action_release("right_bank")

func _steer(g,lane:float) -> void:
	_clear()
	var strength:=clampf((lane-g.pilot.lateral)*.48-g.pilot.velocity*.023,-1.,1.)
	if absf(strength)>.01: Input.action_press("left_bank" if strength<0. else "right_bank",absf(strength))

func run(test) -> void:
	var g=test.g
	var t=g.tower
	for route in [431,432]:
		g.begin_story(0,false,5390. if route==431 else 3700.,route)
		for frame in 1850:
			_steer(g,5.)
			test.tick()
			if g.distance>7230. or g.arcade.destroyed: break
		_clear()
		Input.action_release("gas")
		print("FIRST ",route," pick=",t.supplies.first_load," heard=",t.heard.keys())
		test.check(t.heard.has(&"drop_l") or t.heard.has(&"drop_r"),"radio sees real ferry on approach "+str(route))
		test.check(t.plan!=t.NONE,"enough time for the fork after a real ferry "+str(route))
		if g.events.carrier.taken==0 and t.supplies.first_load<=0:
			var expected:=&"freight_empty" if t.choices.drop_room else &"freight_full"
			test.check(t.heard.has(expected),"missed delivery reply matches actual tank capacity")
	g.begin_express(0)
	for frame in 4300:
		_steer(g,0.)
		test.tick()
		if g.distance>5200. or g.arcade.destroyed: break
	_clear()
	Input.action_release("gas")
	print("EXPRESS CENTRE ",g.distance," ",g.arcade.hits," ",t.heard.keys())
	test.check(t.heard.has(&"freight_call_new") and t.heard.has(&"freight_bet"),"a real manual run receives the offer")
	test.check(t.heard.has(&"freight_m") and t.supplies.spare,"holding centre delivers actual cargo and earns the spare")
	test.check(not t.heard.has(&"drop_r"),"no incorrect starboard cue for custom delivery")
	_receipts(test)
	_flights(test)
	_contracts(test)
	_roads(test)
	_late(test)
	_wet(test)

func _receipts(test) -> void:
	var g=test.g
	var t=g.tower
	for row in [[0,-1,&"freight_empty"],[0,-1,&"freight_full"],[0,-1,&"freight_away"],[1,9,&"freight_last"],[1,3,&"freight_one"],[9,0,&"freight_nine"],[5,5,&"freight_back"],[10,0,&"freight_clean"],[4,0,&""]]:
		g.begin_story(0,false,5930.,431)
		g.speed=117.
		g.events._select(g.distance)
		var e=g.events.active
		var cargo=g.events.carrier
		cargo.broadcast=true
		cargo.lane=-4.
		cargo.taken=row[0]
		cargo.first_taken=row[1]
		g.arcade.energy=100. if row[2]==&"freight_full" else 45.
		g.pilot.lateral=4.2
		t.heard[&"drop_l"]=true
		t.choices.begin_drop(e,&"drop_l")
		t.introduced[e.kind]=&"drop_l"
		if row[2]==&"freight_away": Input.action_press("right_bank")
		g.distance=e.end()+.05
		t.choices.drop(t,e.start)
		Input.action_release("right_bank")
		test.check(t.choices.pending==row[2],"last pickup decides "+str(row))
		g.elapsed+=.52
		t.choices.deliver(t)
		test.check(not t.heard.has(row[2]),"no instantaneous reaction "+str(row))
		g.elapsed+=.5
		t.choices.deliver(t)
		test.check(row[2]==&"" or t.heard.has(row[2]),"delayed response "+str(row))
		test.wait_radio()
		t.choices.drop(t,e.start)
		test.check(t.choices.pending==&"","no repeated joke "+str(row))
		t.complete()
		test.check(t.memory.first_load==(-1 if row[2]==&"freight_full" else row[0]),"full tank is not a failed first delivery")

	# The first carrier saw opposite steering, but that input and distance
	# must not classify a later, full-tank pass as deliberate avoidance.
	var choices=t.choices
	choices.drop_away=100.
	choices.drop_room=true
	choices.drop_input=true
	var next=g.events.Event.new()
	next.kind=g.events.DROP
	next.start=22720.
	next.length=376.
	next.bias=-3.
	g.events.active=next
	g.events.carrier.begin(next)
	g.events.carrier.broadcast=true
	g.arcade.energy=100.
	g.pilot.lateral=4.
	g.distance=22860.
	choices.drop(t,22720.)
	g.pilot.lateral=0.
	g.distance=23097.
	choices.drop(t,23095.)
	test.check(choices.drop_call==&"" and not choices.drop_room and not choices.drop_input and choices.drop_away==140.,"each carrier owns its approach")
	test.check(not choices.skipped_drop and choices.pending==&"freight_full","second carrier uses current tank and input")

func _flights(test) -> void:
	var g=test.g
	var t=g.tower
	for side in [-1,0,1]:
		for count in [0,2,4,5,10]:
			test._start_link(0)
			var radio=t.supplies
			radio.first_load=0
			g.distance=1700.
			radio.step(t,1698.,.02)
			test.wait_radio()
			g.elapsed+=5.5
			g.distance=2390.
			radio.step(t,2388.,.02)
			test.wait_radio()
			g.elapsed+=4.
			g.pilot.lateral=4.2*side
			g.distance=3170.
			radio.step(t,3168.,.02)
			g.distance=3230.
			radio.step(t,3228.,.46)
			var e=radio.delivery
			test.check(e!=null and e.side==side and g.events.schedule.size()==1 and t.heard.has(&"freight_call"),"one player-directed drop "+str(side))
			if not e: continue
			var lane_id:StringName=[&"freight_l",&"freight_m",&"freight_r"][side+1]
			test.check(not t.heard.has(lane_id),"do not confirm a distant delivery")
			test.wait_radio()
			g.elapsed+=7.
			var old:float=e.start-350.
			g.road.course.advance(old)
			for i in 330:
				g.distance=old+2.
				g.pilot.lateral=e.bias if g.events.carrier.taken<count else (-e.bias if side!=0 else -4.2)
				g.traffic.prev_x=g.pilot.lateral
				g.events.step(old,g.distance,.016)
				var first:bool=not t.heard.has(lane_id)
				radio.step(t,old,.016)
				if first and t.heard.has(lane_id):
					var lead:float=(e.start-g.distance)/g.speed
					test.check(lead>=1. and lead<=2.,"lane called just before delivery")
					test.wait_radio()
				old=g.distance
				if old>=e.end(): break
			test.check(t.heard.has(lane_id),"correct lane confirmed")
			test.check(g.events.carrier.taken==count and radio.spare==(count>=5),"only real loads pay "+str([side,count]))
			var expected:StringName={0:&"freight_miss" if side==0 else &"freight_switch",2:&"freight_few",4:&"freight_four",5:&"freight_save",10:&"freight_comeback"}[count]
			test.check(t.choices.pending==expected,"contract response "+str(expected))
			_hear(test,expected)
	t.complete()
	g.story.enter(1,false)
	g.start_run()
	if g.phase!=g.Phase.RUNNING: g._launch()
	test.check(t.supplies.spare,"a banked spare transfers across a real transition")
	t.introduced[g.events.PACK]=&"pack_draft"
	g.arcade.shields=1
	g.arcade.damage(&"wall",g.distance,4.,0.)
	test.check(not t.supplies.spare and g.arcade.shields==1 and not t.heard.has(&"last") and not t.heard.has(&"comeback"),"spare replaces last shield without false calls")
	g.elapsed+=.89
	t.supplies.report(t)
	test.check(t.heard.has(&"spare_used"),"delayed rescue call")
	g.arcade.immunity=0.
	g.arcade.damage(&"wall",g.distance,4.,0.)
	test.check(g.arcade.shields==0 and not g.arcade.destroyed,"cannot spend one spare twice")
	g.start_run()
	test.check(t.supplies.spare,"retry restores exactly the checkpoint spare")
	g.arcade.shields=0
	g.arcade.damage(&"wall",g.distance,4.,0.)
	test.check(g.arcade.destroyed and g.arcade.shields==0,"no resurrection")
	g.begin_express(0)
	test.check(not t.supplies.spare,"new trip clears bank")

func _contracts(test) -> void:
	var g=test.g
	var t=g.tower
	for leg in [1,2,3]:
		test._start_link(leg)
		g.distance=1750.
		t.supplies.step(t,1749.,.02)
		test.check(t.supplies.contract,"alternative contract offered "+str(leg))
		g.elapsed+=5.
		test.wait_radio()
		if leg==1:
			g.flight.express=true
			g.flight.entry=4130.
			g.distance=4340.
			t.supplies.step(t,4338.,.02)
			test.check(not t.supplies.spare,"just touching fast deck is insufficient")
			g.distance+=55.
			t.supplies.step(t,g.distance-2.,.02)
		elif leg==2:
			for ok in [true,false,true]:
				t.choices.portal(t,{"x":0.,"touched":not ok})
			test.check(not t.supplies.spare,"gate collision breaks streak")
			t.choices.portal(t,{"x":0.,"touched":false})
		else:
			for count in [2,3]:
				g.flight.arc=3520. if count==2 else 4110.
				g.distance=g.flight.arc+1.
				t.supplies.step(t,g.distance-2.,.02)
				g.flight.collected+=count
				g.distance+=105.
				t.supplies.step(t,g.distance-2.,.02)
				if count==2: _hear(test,&"spare_jump_two")
		test.check(t.supplies.spare,"alternative contract pays "+str(leg))
		_hear(test,[&"spare_deck_win",&"spare_gate_win",&"spare_jump_win"][leg-1])
	test._start_link(3)
	g.arcade.shields=0
	t.last_shield=0
	g.distance=1126.
	g.traffic._score(g.distance,g.speed)
	t.supplies.step(t,1124.,.02)
	test.check(not t.heard.has(&"patch_mid"),"repair more than two seconds out")
	g.distance=1190.
	t.supplies.step(t,1188.,.02)
	test.check(t.heard.has(&"patch_mid"),"warn of real repair when shields gone")
	test.wait_radio()
	g.distance=1391.
	g.pilot.air=2.5
	t.supplies.step(t,1389.,.02)
	g.elapsed+=1.1
	t.choices.deliver(t)
	test.check(t.heard.has(&"patch_air"),"recognize flying over a needed repair")
	g.arcade.reward(&"repair",1650.,0.)
	test.wait_radio()
	_hear(test,&"patch_late")

func _hear(test,id:StringName,after:=1.2) -> void:
	test.g.elapsed+=after
	test.t.choices.deliver(test.t)
	test.check(test.t.heard.has(id),"radio confirms "+str(id))
	test.wait_radio()

func _late(test) -> void:
	var g=test.g
	var t=g.tower
	for row in [[0,3,-1,&"freight_left",&""],[0,10,1,&"freight_right",&"freight_fixed"],[0,0,1,&"freight_right",&"freight_dry"],[10,10,-1,&"",&"freight_again"],[0,0,1,&"freight_trick",&"freight_ground"],[0,4,-1,&"freight_trick",&"freight_gotcha"]]:
		g.begin_story(1,false,18400.,431)
		var e=g.events.active
		g.speed=117.
		t.supplies.first_load=row[0]
		t.memory.changed_order=row[3]==&"freight_trick"
		t.introduced[e.kind]=&"drop_l"
		g.events.carrier.lane=4.2*row[2]
		g.events.carrier.broadcast=true
		t.choices.drop(t,g.distance-2.)
		test.check(row[3]==&"" or t.heard.has(row[3]),"prior freight controls next call "+str(row))
		test.wait_radio()
		g.elapsed+=5.
		g.distance=e.end()+1.
		g.events.carrier.taken=row[1]
		t.choices.drop(t,e.start)
		if row[4]!=&"": _hear(test,row[4])
	for hp in [1,3]:
		g.begin_story(0,false,5400.,431)
		g.distance=7350.
		g.speed=264.
		g.arcade.shields=hp
		t._plaza(g.distance,g.distance-4.,.016)
		test.check(t.heard.has(&"quick_blue" if hp==1 else &"quick_gold"),"preserve fast split warning")
	test._start_link(0)
	t.supplies.first_load=10
	g.distance=1770.
	t.supplies.step(t,1768.,.02)
	test.check(t.heard.has(&"freight_call_clean"),"perfect earlier delivery is remembered")
	test._start_link(1)
	t.supplies.spare=true
	g.distance=2080.
	t.supplies.step(t,2078.,.02)
	test.check(t.heard.has(&"spare_saved") and not t.supplies.contract,"never offer a second reserve")
	test.wait_radio()
	t.jokes[&"spare_used"]=true
	g.arcade.shields=1
	g.arcade.damage(&"wall",g.distance,0.,0.)
	g.elapsed+=1.
	t.supplies.report(t)
	test.check(t.heard.has(&"spare_used_again"),"second save has own take")
	test._start_link(3)
	g.arcade.shields=0
	t.last_shield=0
	g.distance=1126.
	g.traffic._score(g.distance,g.speed)
	t.supplies.step(t,1124.,.02)
	test.check(not t.heard.has(&"patch_mid"),"repair more than two seconds out")
	g.distance=1190.
	t.supplies.step(t,1188.,.02)
	test.wait_radio()
	g.distance=1391.
	t.supplies.step(t,1389.,.02)
	_hear(test,&"patch_miss")
	t.supplies._bank(t,&"spare_gate_win")
	test.check(g.arcade.shields==1 and not t.supplies.spare,"earn at zero is immediately usable")
	test._start_link(2)
	g.distance=5440.
	g.arcade.reward(&"repair",g.distance,0.)
	_hear(test,&"patch_spare")
	g.begin_story(1,false,14220.,431)
	g.speed=117.
	for s:float in [14345.,14442.,15850.,17455.,17945.,18042.]:
		g.distance=s
		if s in [14442.,18042.]: g.flight.collected+=5
		t.supplies.step(t,s-5.,.02)
		test.wait_radio()
	_hear(test,&"gap_pair")
	g.begin_story(2,false,28570.,431)
	g.speed=117.
	var pulse=g.events.active
	g.distance=pulse.start+1.
	g.events.works.reaction=-1
	var tide=g.events.schedule[g.events.schedule.find(pulse)+1]
	tide.bias=4.9
	t.introduced[g.events.TIDE]=&"ride_glow"
	t.introduced[g.events.PULSE]=&"pulse_l"
	t.supplies.step(t,g.distance-2.,.02)
	test.check(t.choices.pending==&"" and not t.heard.has(&"drain_r"),"do not announce recovery while still at pulse")
	g.distance=tide.start-165.
	g.events._select(g.distance)
	t.supplies.step(t,g.distance-2.,.02)
	_hear(test,&"drain_r",.75)
	g.distance=tide.end()+1.
	g.events._select(g.distance)
	t.supplies.step(t,g.distance-2.,.02)
	test.check(t.supplies.missed_current and t.choices.pending==&"","save missed current for after the finish")
	t.complete()
	g.story.enter(2,true)
	g.start_run()
	t.say(g.Book.LINK_CUES[2])
	test.wait_radio()
	g.distance=1800.
	g.speed=117.
	t.supplies.step(t,1798.,.02)
	test.check(t.heard.has(&"drain_miss") and t.supplies.contract,"missed current changes gate offer")
	for route in [-1,0]:
		g.begin_story(3,false,33460.,431)
		var e=g.events.active
		t.heard[&"cargo_ship"]=true
		t.introduced[e.kind]=&"cargo_ship"
		t.memory.ignored=2
		g.speed=117.
		g.distance=e.start+237.
		g.events.works.picked=route*int(e.side)
		t.supplies.step(t,g.distance-2.,.02)
		_hear(test,&"ship_detour" if route else &"ship_under")
	g.begin_story(4)
	g._launch()
	t.supplies.spare=true
	g.arcade.shields=1
	g.arcade.damage(&"wing",g.distance,0.,0.)
	g.elapsed+=.82
	t.supplies.report(t)
	test.check(t.heard.has(&"spare_final"),"final rescue")
	test.wait_radio()
	t.damage_age=2.
	t.supplies.wing_count=1
	g.eclipse.raid=.25
	g.eclipse.pass_side=1.
	t.supplies.wing(t)
	test.wait_radio()
	g.eclipse.raid=3.85
	t.supplies.wing(t)
	test.check(t.heard.has(&"wing_r") and t.heard.has(&"wing_skip"),"flew clear but missed wing cargo")

func _surface(test,zone:Vector4) -> void:
	var g=test.g
	g.elapsed+=2.
	g.distance=zone.x+6.
	g.pilot.lateral=zone.z
	g.events.surface(g.distance,g.pilot,g.arcade)
	test.t.supplies.step(test.t,g.distance-2.,.02)

func _wet(test) -> void:
	var g=test.g
	var t=g.tower
	for case in [0,1,2]:
		g.begin_story(3,false,30300.,431)
		t.heard[&"radio_05"]=true
		g.speed=117.
		if case==0:
			_surface(test,g.events.water[0])
			_surface(test,g.events.pads[0])
			_hear(test,&"wet_fix")
		elif case==1:
			g.traffic.rank=2
			_surface(test,g.events.pads[0])
			g.traffic.rank=1
			t.supplies.step(t,g.distance-1.,.02)
			_hear(test,&"wet_race")
		else:
			for i in 3:
				_surface(test,g.events.water[i])
				if i>0: _hear(test,&"wet_twice" if i==1 else &"wet_repeat")
			_surface(test,g.events.pads.back())
			_hear(test,&"wet_turn")

func _roads(test) -> void:
	var g=test.g
	var t=g.tower
	g.begin_story(1,false,14220.,431)
	g.speed=117.
	for s:float in [14345.,14442.,15850.,17455.,17945.,18042.]:
		g.distance=s
		if s==18042.: g.flight.collected+=5
		t.supplies.step(t,s-5.,.02)
		test.wait_radio()
	test.check(t.heard.has(&"gap_flip"),"advice adapts to the previous gap")
	_hear(test,&"gap_rescue")
	g.begin_story(2,false,28570.,431)
	g.speed=117.
	var pulse=g.events.active
	g.distance=pulse.start+1.
	g.events.works.reaction=-1
	t.introduced[g.events.TIDE]=&"ride_glow"
	t.introduced[g.events.PULSE]=&"pulse_l"
	t.supplies.step(t,g.distance-2.,.02)
	var tide=g.events.schedule[g.events.schedule.find(pulse)+1]
	g.distance=tide.start-260.
	g.events._select(g.distance)
	t.supplies.step(t,g.distance-2.,.02)
	test.check(not t.heard.has(&"drain_l") and not t.heard.has(&"drain_r"),"recovery still more than two seconds away")
	g.distance=tide.start-170.
	g.events._select(g.distance)
	t.supplies.step(t,g.distance-2.,.02)
	test.check(t.heard.has(&"drain_l" if tide.bias<0. else &"drain_r"),"pulse recovery uses real current side")
	test.wait_radio()
	g.distance=tide.start+140.
	g.events._select(g.distance)
	g.events.ride=.64
	t.supplies.step(t,g.distance-2.,.02)
	_hear(test,&"drain_back")
	g.begin_story(3,false,33460.,431)
	var e=g.events.active
	t.heard[&"cargo_ship"]=true
	g.distance=e.start+237.
	g.speed=117.
	g.events.works.picked=e.side
	g.events.matching=true
	t.supplies.step(t,g.distance-2.,.02)
	t.introduced[e.kind]=&"cargo_ship"
	_hear(test,&"ship_side")
	g.begin_story(4)
	t.supplies.first_load=0
	g.eclipse.raid=.25
	t.supplies.wing(t)
	g.flight.collected=3
	g.eclipse.raid=3.9
	t.supplies.wing(t)
	test.check(t.heard.has(&"wing_zero"),"caught the supplies on the wing")
	test.wait_radio()
	g.eclipse.raid=-1.
	t.supplies.wing(t)
	g.eclipse.raid=.2
	g.eclipse.pass_side=-1.
	t.supplies.wing(t)
	test.check(t.heard.has(&"wing_l"),"second flyby tells the player where to jump")
	test.wait_radio()
	g.eclipse.raid=3.82
	g.flight.collected+=3
	t.supplies.wing(t)
	test.check(t.heard.has(&"wing_twice"),"both raids collected")
