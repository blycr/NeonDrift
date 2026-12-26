extends RefCounted
## Exercise both outcomes without asking the demonstration driver to miss
## a specific gate or maintain a particular rank.
const Leg=preload("res://scripts/outer_radio.gd")
const RESULTS:=[
	[&"miles_none",&"miles_both"],[&"miles_solo",&"miles_track"],
	[&"miles_less",&"miles_full"],[&"miles_lowdeck",&"miles_decks"],
	[&"miles_beat_off",&"miles_beat_end"],[&"miles_glass_drop",&"miles_glass_end"],
	[&"yan_miles_slow",&"yan_miles_proof"],[&"miles_lens_far",&"miles_lens_three"]
]
var test
var g
var t

func advance(s:float) -> void:
	var old:float=g.distance
	g.distance=g.story.offset+s
	t.outer.step(t,old,1./60.)

func _voices() -> void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=5103
	var sets:=0
	var badges:=true
	for id in Audio.TOWER:
		var key:=String(id)
		if not "miles_" in key: continue
		var driver:=0 if key.begins_with("ling_") else (3 if key.begins_with("yan_") else -1)
		badges=badges and Audio.public_calls.get(id,-1)==driver
		if not Audio.TOWER.has(StringName(key+"_v2")): continue
		sets+=1
		var lines:={}
		for suffix in ["","_v2","_v3"]:
			var take:=StringName(key+suffix)
			if Audio.sounds.has(take): lines[Audio.TOWER[take]]=true
		test.check(lines.size()==3,"three distinct recordings and subtitles "+key)
	test.check(sets==75 and badges,"all outer voices assigned to the correct channel")
	# One local take for each compatible pair. A second attempt should vary
	# the line without taking one from a different road.
	for road in Leg.POOLS.size():
		for mission in Leg.POOLS[road]:
			var leg:=Leg.new()
			leg.race=road
			leg._plan(mission,rng)
			var found:=0
			for cue in leg.cues:
				var name:=String(cue[1])
				var local:=name+"_r"+str(road)
				if not Audio.TOWER.has(StringName(local)): continue
				found+=1
				var pick:=leg._take(cue[1],{})
				test.check(String(pick)==local and leg._take(cue[1],{})==pick,"stable local take "+local)
				var history:={name:local}
				history[str(road)+"/"+name]=local
				leg._plan(mission,rng)
				test.check(leg._take(cue[1],history)!=pick,"fresh take on return "+local)
			if mission==Leg.PHOTO:
				test.check(leg.cues.size()==2 and leg.briefing==&"miles_photo" and leg.cues.back()[0]==leg.finish_at and is_inf(leg.crew_at),"only a photo brief and result "+str(road))
			else: test.check(found==1,"map dialogue %d/%d"%[road,mission])
	var routes:={}
	for i in 96:
		var leg:=Leg.new()
		leg.race=2
		leg._plan(Leg.LANDINGS,rng)
		leg.won=true
		var first:=leg._take(&"ling_miles_box",{"ling_miles_box":"ling_miles_box"})
		if first!=&"ling_miles_box_v2": continue
		var result:=leg._take(leg._branch(&"miles_full",g),{})
		var response:=leg._take(leg._branch(&"ling_miles_paid",g),{})
		routes[[result,response]]=true
	test.check(routes.size()>=5,"same opener and same outcome can produce different exchanges")
	var previous:=""
	for i in 3:
		g.begin_express(1)
		var o=t.outer
		o._plan(Leg.BRIDGES,rng)
		g.speed=175.
		var before:Dictionary=g.profile.outer_takes.duplicate()
		t.quiet=1.
		o._broadcast(t,5700.,5.)
		test.check(before==g.profile.outer_takes and o.cursor==0,"no history for a blocked cue")
		t.quiet=0.
		o._broadcast(t,5700.,5.)
		var key:=String(Audio.radio_key)
		var saved=g.Profile.new()
		saved.path=g.profile.path
		saved.load_data()
		test.check(key.begins_with("ling_miles_dock") and key!=previous and g.ui.radio_driver()==g.Book.CHALLENGERS[1],"fresh harbour pilot take")
		test.check(saved.outer_takes.get("3/ling_miles_dock","")==key and saved.outer_takes==g.profile.outer_takes,"remember only aired lines after reload")
		previous=key
		g.profile.outer_takes=saved.outer_takes
	g.home()

func _context() -> void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=2026
	for interrupted in [true,false]:
		g.begin_express(1)
		var o=t.outer
		o._plan(Leg.BRIDGES,rng)
		g.speed=175.
		o._broadcast(t,10000.,5.)
		test.check(String(Audio.radio_key).begins_with("ling_miles_bet"),"challenge announced after skipped prelude")
		if interrupted: Audio.silence()
		else: Audio.radio_left=0.
		t.quiet=0.
		o._broadcast(t,14100.,5.)
		test.check(Audio.radio_active()!=interrupted,"bridge reply requires a complete challenge")
		if interrupted:
			g.distance=16600.
			o._broadcast(t,g.distance,5.)
			test.check(not Audio.radio_active(),"hold the right-lane call until a real ramp exists")
			var truck=g.traffic._free()
			g.traffic._place(truck,&"hauler",g.distance+425.,4.2,false,0,true)
			truck.express_ramp=true
			truck.lead=335.
			o._broadcast(t,g.distance,5.)
			test.check(String(Audio.radio_key).begins_with("miles_thrusters"),"independent navigation survives a missed challenge")
	for success in [true,false]:
		for interrupted in [true,false]:
			g.begin_express(1)
			var o=t.outer
			o._plan(Leg.LANDINGS,rng)
			g.speed=175.
			# Exercise the free-choice takes on a return visit.
			g.profile.outer_takes["ling_miles_box"]="ling_miles_box"
			g.profile.outer_takes.erase("3/ling_miles_box")
			g.distance=10000.
			var truck=g.traffic._free()
			g.traffic._place(truck,&"hauler",10600.,0.,false,0,true)
			truck.lead=335.
			o._broadcast(t,g.distance,5.)
			test.check(not Audio.radio_active(),"no call for a truck still hidden by the crest")
			g.distance=10260.
			o._broadcast(t,g.distance,5.)
			test.check(String(Audio.radio_key).begins_with("ling_miles_box"),"ramp challenge announced")
			Audio.radio_left=0.
			t.quiet=0.
			_next_line(o,10280.)
			test.check(Audio.radio_key==&"miles_stake","return visit stakes")
			_next_line(o,10300.)
			test.check(Audio.radio_key==&"ling_miles_dad","return visit wager")
			o.won=success
			o.value=3 if success else 1
			_next_line(o,o.finish_at)
			test.check(String(Audio.radio_key).begins_with("miles_full" if success else "miles_less"),"actual landing result")
			if interrupted: Audio.silence()
			else: Audio.radio_left=0.
			t.quiet=0.
			o._broadcast(t,24100.,5.)
			if interrupted: test.check(not Audio.radio_active(),"no reply to interrupted result")
			else: test.check(String(Audio.radio_key).begins_with("ling_miles_paid" if success else "ling_miles_tip"),"matching reply to completed result")
	g.home()

func _next_line(leg,at:float) -> void:
	Audio.radio_left=0.
	t.quiet=0.
	g.distance=g.story.offset+at
	leg._broadcast(t,at,5.)

func _exchanges() -> void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=435
	var intro:=[&"ling_miles_box",&"miles_stake",&"ling_miles_dad"]
	var payoff:=[&"miles_full_count",&"ling_miles_paid_wow",&"miles_collect",&"ling_miles_pay",&"miles_dad_yes",&"ling_miles_not_you"]
	for cut in range(-1,intro.size()+payoff.size()):
		g.begin_express(1)
		g.profile.outer_takes.clear()
		g.speed=175.
		var leg=t.outer
		leg._plan(Leg.LANDINGS,rng)
		var truck=g.traffic._free()
		g.traffic._place(truck,&"hauler",10320.,0.,false,0,true)
		truck.lead=335.
		for i in 3:
			_next_line(leg,10000.+i*10.)
			test.check(Audio.radio_key==intro[i],"wager opener in order "+str(i))
			if cut==i:
				Audio.silence()
				break
		leg.won=true
		leg.value=3
		test.check(leg._fits(t,23000.,payoff[0],payoff.slice(1)),"entire wager fits Windring at 1200 km/h")
		for i in payoff.size():
			_next_line(leg,leg.finish_at+i*100.)
			if cut>=0 and cut<3:
				test.check(not Audio.radio_key in payoff and not leg.finished_takes.has(&"ling_miles_dad"),"no payoff after an interrupted offer "+str(cut))
				break
			test.check(Audio.radio_key==payoff[i],"earned wager in order "+str(i))
			if Audio.radio_key==&"ling_miles_pay":
				test.check(is_equal_approx(t.quiet,Audio.radio_left),"Lan answers immediately")
			if cut==i+3:
				Audio.silence()
				_next_line(leg,leg.finish_at+500.)
				test.check(not Audio.radio_active() and leg.replies.is_empty(),"warning cancels remaining replies "+str(cut))
				break
	for count in [0,1,2,3]:
		var leg:=Leg.new()
		leg.race=3
		leg._plan(Leg.LANDINGS,rng)
		leg.value=count
		leg.won=count==3
		var result:=leg._branch(&"miles_full",g)
		test.check(leg._exchange(result,result).is_empty(),"plain jump result has no wager "+str(count))
		leg.finished_takes[&"ling_miles_dad"]=true
		var take:=leg._performance(result,result)
		var tail:=leg._exchange(result,take)
		var expected:=&"ling_miles_tip_mic" if count<2 else (&"ling_miles_tip_two" if count==2 else &"ling_miles_paid_wow")
		test.check(tail.front()==expected,"landings decide who lost "+str(count))
		leg._plan(Leg.BRIDGES,rng)
		leg.won=count>=2
		leg.value=count
		result=leg._branch(&"miles_port",g)
		test.check(leg.finished_takes.is_empty() and result==&"miles_port","no wager carries over to the harbour")
		for pair in [[&"miles_port",&"ling_miles_light"],[&"miles_port_v2",&"ling_miles_sleep"],[&"miles_port_v3",&"ling_miles_breakfast"]]:
			test.check(leg._exchange(result,pair[0])==[pair[1]],"harbour answer follows its question "+str(pair[0]))
		test.check(leg._exchange(&"miles_rain_got",&"miles_rain_got")==[&"yan_miles_breath"] and leg._exchange(&"miles_rain_got",&"miles_rain_got_v2").is_empty(),"Yan only names her speed when asked")
	g.home()

# Exercise a particular member of the real random pool, including its
# live position checks. The next broadcast makes the same draw.
func _queue_crew(leg,id:StringName) -> void:
	# Crew fixtures need a speaking challenge. PHOTO reserves no radio slots.
	if leg.mission==Leg.PHOTO:
		leg._plan(Leg.STREAK,RandomNumberGenerator.new())
	leg.crew_at=960.
	for n in 128:
		leg.crew_rng.seed=n
		if leg._crew_pick(g)==id:
			leg.crew_rng.seed=n
			return
	test.check(false,"missing crew exchange "+String(id))

func _crew_radio() -> void:
	var saved:Dictionary=g.profile.outer_takes.duplicate()
	for pair in [[0,&"chi_leads",&"chi_chases",2],[2,&"zi_leads",&"zi_chases",1]]:
		for direction in [1,-1]:
			g.begin_story(pair[0],false,0.,431)
			g._launch()
			g.speed=155.
			g.distance=9000. if pair[0]==0 else 25000.
			g.traffic.rivals[pair[3]].s=g.distance+80.*direction
			if direction==1:
				g.traffic.rivals[pair[3]].pace=50.
				t._rival_call(pair[1],pair[2],g.distance+1800.)
				test.check(not Audio.radio_active(),"no boast while about to lose position")
			g.traffic.rivals[pair[3]].pace=g.speed
			t._rival_call(pair[1],pair[2],g.distance+1800.)
			var id:StringName=pair[1 if direction==1 else 2]
			test.check(Audio.radio_key in [id,StringName(String(id)+"_alt")] and g.ui.radio_driver()==pair[3],"featured driver position and channel")
	g.begin_express(0)
	g.profile.outer_takes.clear()
	var leg=t.outer
	g.story.rows.append({"chapter":0,"standings":[{"driver":-1},{"driver":2}]})
	test.check(&"chi_crew_watch_close" in leg._crew_choices(g),"Red congratulates the winner after finishing second")
	var close:=&"chi_crew_watch_close"
	test.check(leg._crew_replies(g,close).is_empty(),"no invented time while Red is still racing")
	g.story.rows.back().standings[0].time=170.
	g.story.rows.back().standings[1].time=170.052
	test.check(leg._crew_replies(g,close)==[&"chi_gap",&"crew_tenth"],"confirmed finish gap answers the question")
	g.story.rows.back().standings[1].time=171.
	test.check(leg._crew_replies(g,close).is_empty(),"ordinary finish gets a single compliment")
	g.story.rows.back().standings[1].driver=1
	test.check(not &"chi_crew_watch_close" in leg._crew_choices(g),"no invented second place")
	g.story.rows.clear()
	for scenario in ["cut","lift","flat","invalid","expired"]:
		g.begin_express(2)
		g.profile.outer_takes.clear()
		g.speed=158.
		leg=t.outer
		leg._corner(1280.,.33,true,true)
		leg._corner(1340.,.35,scenario!="lift",scenario!="invalid")
		leg._corner(1450.,.04,true,true)
		g.distance=2100. if scenario=="expired" else 1540.
		if scenario not in ["invalid","expired"]: _queue_crew(leg,&"zi_crew_corner")
		else: test.check(not &"zi_crew_corner" in leg._crew_choices(g),"stale bend not in draw")
		_next_line(leg,g.distance)
		if scenario in ["invalid","expired"]:
			test.check(Audio.radio_key!=&"zi_crew_corner","no claim about a missing or stale corner")
			continue
		test.check(Audio.radio_key==&"zi_crew_corner","ask about a completed bend")
		if scenario=="cut":
			Audio.silence()
			_next_line(leg,1800.)
			test.check(not Audio.radio_active() and not g.profile.outer_takes.has("zi_crew_corner"),"no reply or saved exchange after cut")
		else:
			# Pedal input after the question cannot change the response.
			g.throttle=scenario=="lift"
			_next_line(leg,1820.)
			var id:=&"crew_lift" if scenario=="lift" else &"crew_flat"
			test.check(Audio.radio_key==id and Audio.radio.bus==&"Comms","pedal history decides "+String(id))
			_next_line(leg,2300.)
			test.check(not &"zi_crew_corner" in leg._crew_choices(g),"another take on a later visit")
	for repeat in [false,true]:
		g.begin_express(3)
		leg=t.outer
		g.speed=158.
		g.traffic.rivals[4].s=1700.
		g.traffic.rivals[3].s=1600.
		test.check(not &"bai_crew_night" in leg._crew_choices(g) and not &"bai_crew_night_again" in leg._crew_choices(g),"never ask Yan to let White pass while White leads")
		g.traffic.rivals[4].s=1580.
		var seq:=[&"bai_crew_night_again",&"yan_keep",&"bai_draft"] if repeat else [&"bai_crew_night",&"yan_pardon"]
		g.distance=1550.
		_queue_crew(leg,seq[0])
		for i in seq.size():
			_next_line(leg,1550.+i*180.)
			test.check(Audio.radio_key==seq[i] and g.ui.radio_driver()==(3 if i==1 else 4),"White and Yan hand off the radio "+str(i))
		_next_line(leg,2200.)
		var profile=g.Profile.new()
		profile.path=g.profile.path
		profile.load_data()
		test.check(profile.outer_takes.get("bai_crew_night")==String(seq[0]),"save only a complete White exchange")
		g.profile.outer_takes=profile.outer_takes
	g.begin_express(3)
	leg=t.outer
	g.traffic.rivals[4].s=1520.
	g.traffic.rivals[4].x=g.pilot.lateral
	g.traffic.rivals[3].s=1410.
	g.profile.outer_takes["bai_crew_night"]="bai_crew_night_v3"
	g.speed=164.
	g.distance=1550.
	_queue_crew(leg,&"bai_crew_night_v2")
	_next_line(leg,1550.)
	test.check(Audio.radio_key==&"bai_crew_night_v2" and leg.replies.is_empty(),"White can borrow the player's wake only when lined up behind")
	_next_line(leg,1940.)
	test.check(g.profile.outer_takes.get("bai_crew_night")=="bai_crew_night_v2","single-line radio saved on finish")
	# A single roll for the whole entrance, and two complete visits out
	# of the pool, even when the conversations have different speakers.
	g.begin_express(1)
	leg=t.outer
	g.speed=160.
	g.profile.outer_takes["ling_crew_port"]="crew_port_tired"
	g.profile.outer_takes["3/ling_crew_port"]="yan_crew_port"
	var rng:=RandomNumberGenerator.new()
	rng.seed=1201
	var seen:={}
	var quiet_legs:=0
	var answers:={}
	for i in 80:
		rng.randi()
		leg._plan(Leg.BRIDGES,rng)
		if is_inf(leg.crew_at): quiet_legs+=1
		seen[leg._crew_pick(g)]=true
		var answer:Array=leg._crew_replies(g,&"chi_crew_watch_early")
		answers[answer[0]]=answer[1]
	test.check(quiet_legs>0 and quiet_legs<80 and seen.size()==2 and seen.has(&"ling_crew_port") and seen.has(&"ling_crew_port_lane"),"occasional harbour talk, no repeat of last two")
	test.check(answers.get(&"crew_watch_early")==&"chi_early_again" and answers.get(&"crew_watch_guess")==&"chi_guess","same opening, different matched answers")
	g.profile.outer_takes=saved
	g.profile.save()
	g.home()

func _continuity() -> void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=431
	var leg:=Leg.new()
	leg.race=5
	leg._plan(Leg.STREAK,rng)
	leg.started=true
	var progress:=&"miles_glass_two"
	test.check(leg._branch(progress,g)==&"miles_beat_b","no broken streak before the first gate")
	leg.gate(11860.)
	test.check(leg._branch(progress,g)==&"miles_glass_one","one of three is not a reset")
	leg.gate(12860.)
	test.check(leg._branch(progress,g)==progress,"two of three")
	leg.streak=0
	test.check(leg._branch(progress,g)==&"miles_glass_reset","miss after a streak restarts counting")
	for row in [[Leg.STREAK,&"miles_glass_got",&"miles_glass_end"],[Leg.BEAT,&"miles_beat_four",&"miles_beat_end"],[Leg.SPEED,&"yan_miles_fast",&"yan_miles_proof"],[Leg.SPEED,&"miles_rain_got",&"yan_miles_proof"]]:
		leg=Leg.new()
		leg.race=6 if row[0]==Leg.SPEED else 5
		leg._plan(row[0],rng)
		leg.won=true
		leg.completed[row[1]]=leg._branch(row[1],g)
		test.check(leg._branch(row[2],g)==row[2],"early shortfall permits a later win "+str(row))
		leg.completed[row[1]]=row[1]
		test.check(leg._branch(row[2],g)==&"miles_finish","do not repeat an aired win "+str(row))
	leg=Leg.new()
	leg.race=2
	leg._plan(Leg.SOUND,rng)
	test.check(leg._branch(&"miles_home",g)==&"miles_finish","no recording to save")
	leg.value=1
	test.check(leg._branch(&"miles_home",g)==&"miles_home","one recording is enough to keep")
	g.begin_express(1)
	g.speed=175.
	leg=t.outer
	leg._plan(Leg.LANDINGS,rng)
	leg.completed[leg.briefing]=leg.briefing
	leg.value=1
	leg.landed_at=g.elapsed-7.5
	leg._broadcast(t,16000.,5.)
	test.check(Audio.radio_key==&"miles_signed","late landing update does not say the HUD just changed")
	g.begin_story(3,false,0.,431)
	g.speed=150.
	leg=t.outer
	leg._plan(Leg.CHIMES,rng)
	leg.completed[leg.briefing]=leg.briefing
	g.flight.arc=g.story.offset+6860.
	g.distance=g.story.offset+15600.
	leg._broadcast(t,15600.,5.)
	test.check(not Audio.radio_active(),"no stale takeoff reaction")
	g.begin_express(1)
	g.speed=175.
	leg=t.outer
	leg._plan(Leg.CHIMES,rng)
	leg.completed[leg.briefing]=leg.briefing
	leg.won=true
	leg._broadcast(t,23100.,5.)
	t.event(&"damage",&"racer")
	test.check(Audio.radio_active() and String(Audio.radio_key).begins_with("miles_track"),"routine contact preserves the result")
	g.arcade.shields=0
	t.event(&"damage",&"racer")
	test.check(Audio.radio_key==&"last","last shield can still interrupt")
	g.begin_story(1,false,0.,431)
	t.heard[&"radio_03"]=true
	g.speed=135.
	g.distance=10400.
	g.pilot.lateral=4.2
	t._viaduct(g.distance,10398.)
	test.check(Audio.radio_key==&"upper_bet","viaduct offer started")
	Audio.radio_left-=.35
	g.arcade.shields=0
	t.event(&"damage",&"racer")
	test.check(Audio.radio_key==&"last","urgent warning interrupted the wager")
	Audio.radio_left=0.
	t.quiet=0.
	t.upper=true
	t.upper_exit_at=0.
	g.elapsed=10.
	t.damage_age=8.
	g.distance=13156.
	t._viaduct(g.distance,13154.)
	t.complete()
	test.check(t.wager==0 and not t.heard.has(&"upper_win") and t.memory.bet==0,"no wager or callback after interrupted terms")
	g.home()

func run(checks) -> void:
	test=checks
	g=test.g
	t=test.t
	var voice:=Audio.voice_enabled
	Audio.voice_enabled=true
	_voices()
	_context()
	_exchanges()
	_crew_radio()
	_continuity()
	Audio.voice_enabled=false
	var rng:=RandomNumberGenerator.new()
	rng.seed=55
	for race in Leg.POOLS.size():
		var pool:Array=Leg.POOLS[race]
		g.profile.outer_draws.erase(str(race))
		if race%2: g.begin_express(race>>1)
		else:
			g.begin_story(race>>1,false,0.,431)
			g._launch()
		var seen:=[]
		for i in pool.size()+1:
			if i>0: g.start_run()
			var o=t.outer
			test.check(o.race==race and o.mission in pool and o.caption(g).is_empty() and not o.started,"fresh attempt "+str(race))
			test.check(not seen.has(o.mission) if i<pool.size() else o.mission!=seen.back(),"rotate every compatible challenge on "+str(race))
			seen.append(o.mission)
			advance(Leg.START)
			test.check(o.remembered and not o.caption(g).is_empty() and not o.settled,"visible with radio muted "+str(race))
			var saved=g.Profile.new()
			saved.path=g.profile.path
			saved.load_data()
			test.check(saved.outer_draws==g.profile.outer_draws and saved.outer_draws.has(str(race)),"reload challenge history "+str(race))
			test.check(o._draw(rng,saved.outer_draws.get(str(race),[]),[])!=o.mission,"next session avoids last mission")
		for id in pool:
			for success in [false,true]:
				g.start_run()
				var o=t.outer
				o._plan(id,rng)
				var station:=-1.
				var valid:=false
				for cue in o.cues:
					test.check(cue[0]>station and (cue.size()==2 or cue[2]>cue[0]) and Audio.sounds.has(cue[1]),"ordered playable cue "+str(cue[1]))
					station=cue[0]
					if station==o.finish_at: valid=true
				test.check(valid,"result on scoring line")
				g.flight.collected=20
				g.flight.landings=7
				g.flight.fast_lanes=4
				g.traffic.rank=4
				g.speed=180.
				advance(Leg.START)
				if success: _achieve(o)
				var score:int=g.arcade.bonus_points
				advance(o.finish_at)
				advance(o.finish_at+300.)
				var pair:Array=RESULTS[id]
				var cue:StringName=o.cues.back()[1]
				if id==Leg.SOUND: cue=&"miles_both"
				if id==Leg.LANDINGS: cue=&"miles_full"
				if id==Leg.BRIDGES: cue=&"miles_decks"
				if id==Leg.PHOTO: g.traffic.rank=1
				test.check(o.settled and o.won==success and o._branch(cue,g)==pair[int(success)],"locked result %d %d %s"%[race,id,success])
				test.check(g.arcade.bonus_points-score==(Leg.BONUS if success else 0) and not Audio.radio_active(),"single payout while muted "+str(race))
				g.elapsed+=4.
				test.check(o.caption(g).is_empty(),"result fades "+str(race))
	Audio.voice_enabled=voice
	g.begin_story(4)
	test.check(t.outer.race<0,"no outer race in finale")
	g.home()
	g.start_run()
	test.check(t.outer.race<0,"no outer race in endless")
	g.home()

func _achieve(o) -> void:
	match o.mission:
		Leg.SOUND:
			var event=g.events.Event.new()
			event.kind=g.events.TIDE
			event.start=11900.
			g.events.active=event
			g.events.ride=.6
			advance(12100.)
			advance(12200.)
			test.check(o.value==1 and o._branch(&"miles_both",g)==&"miles_one","one sample per tide")
			event.start=19070.
			advance(19300.)
		Leg.CHIMES: g.flight.collected+=5
		Leg.LANDINGS:
			for at in [11360.,14960.,16760.]:
				g.flight.arc=g.story.offset+at
				g.pilot.air=3.
				advance(at+40.)
				g.pilot.air=0.
				advance(at+260.)
				advance(at+280.)
			test.check(o.value==3,"each flight counts once even without a landing boost")
		Leg.BRIDGES: g.flight.fast_lanes+=2
		Leg.BEAT:
			for i in 4: t.event(&"reward",&"upper")
		Leg.STREAK:
			t.event(&"reward",&"upper")
			var gate=g.traffic._free()
			gate.active=true
			gate.portal=true
			gate.anchor=g.story.offset+10680.
			advance(10682.)
			test.check(o.streak==0 and o.value==1,"a missed gate resets the live streak")
			for at in [11860.,13010.,13570.]:
				gate.anchor=g.story.offset+at
				var old:float=g.distance
				g.distance=g.story.offset+at+1.
				t.event(&"reward",&"upper")
				o.step(t,old,1./60.)
			gate.anchor=g.story.offset+15820.
			advance(15821.)
			test.check(o.streak==0 and o.value==3,"a later miss keeps earned three-in-a-row")
			gate.active=false
			gate.portal=false
		Leg.SPEED:
			g.speed=300.
			advance(12100.)
			g.speed=120.
		Leg.PHOTO: g.traffic.rank=3
