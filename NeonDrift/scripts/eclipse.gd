extends Node3D
## Clocked waves, independent of the station of the endless causeway.
## Boss objects use the moving road frame. A wave closes in the same time
## whether the pilot is coasting or boosting. Shared positions drive contact,
## telegraph geometry, the demo planner and the free-lane audit.
const INTRO := 7.
const PASS_DURATION := 5.76
const SALVAGE_TIME:=25.
var salvage:=-1.
const CONTACT := 2.54
const LOCK := CONTACT-1.50
const FLIGHT := .37
const PICKUPS := [.86, .56, .26]
# Authored 5-beat phrases. Keep the first lesson stable, then syncopate.
const CADENCE := [[5.94,5.72,6.55,5.52,6.19],[5.62,6.21,5.43,6.46,5.85],[5.86,5.41,6.31,5.48,6.42]]
const DRIFT := 9.
const FILM := DRIFT+15.
const DAWN := FILM+9.
const SIX := FILM+4.6
# Her question comes while he still flies free, so his answer and her reply
# end before six o'clock. ASK_UNTIL is the last moment his boost counts.
const ASK_FROM := DRIFT+11.4
const ASK_UNTIL := FILM+2.5
const ROLL := DAWN+3.
const END := ROLL+45.
const HP := 9
var armed := false
var charge := 0.
var shot_time := -1.
var streak := 0
var closing := 0.
var finish := false
var pierce := -1.
var breach := 0.
const LANES := [[1,3,0,2,4],[2,0,3,1,4],[1,3,0,4,2]]
const PATTERNS := [[[0,1,0,1,0],[0,0,1,0,1],[0,1,0,0,1]],
	[[2,3,1,3,2],[3,2,3,1,2],[2,1,3,2,3]],
	[[4,5,4,5,5],[5,4,5,5,4],[4,5,5,4,5]]]
enum Attack { DROP, SWEEP, SCISSOR, PATROL, LOCK_ON, HELIX }
var art = preload("res://scripts/eclipse_art.gd").new()
var game
var age := 0.
var hp := HP
var hp_lag := 1.
var phase := 0
var round_in_phase := 0
var wave := -1
var attack := Attack.DROP
var beat := 0.
var gate_x := 0.
var ring_time := 5.94
var period := 7.42
var raid := -1.
var passes := 0
var take := 0
var pass_side := 1.
var view_bank := 0.
var aim := 0.
var spin := 1.
var victim := 0.
var targets := Vector3.ZERO
var count := 0
var safe := 0.
var fired := false
var hit_age := 99.
var change := 0.
var death := -1.
var dawn_called := false
var shots := 0
var warnings := 0
var warning_min := 99.
var min_free := 5
var missed := 0
var can_skip := false
var replay_intro := false
var track_side := 1.
var pilot_x := 0.
var light := 0.
var dusk := 0.
var daylight := 0.
var white := 0.
var collision_tests := 0

func setup(root) -> void:
	game = root
	name = "Eclipse"
	add_child(art)
	art.setup(root,self)
	reset()

func reset() -> void:
	salvage=-1.
	armed = false
	charge = 0.
	shot_time = -1.
	streak = 0
	closing = 0.
	finish = false
	pierce = -1.
	breach = 0.
	age = 0.
	hp = HP
	hp_lag = 1.
	phase = 0
	round_in_phase = 0
	wave = -1
	raid = -1.
	passes = 0
	view_bank = 0.
	take = 0
	gate_x = 0.
	beat = 0.
	death = -1.
	dawn_called = false
	change = 0.
	fired = false
	hit_age = 99.
	shots = 0
	warnings = 0
	warning_min = 99.
	min_free = 5
	missed = 0
	aim = 0.
	count = 0
	light = 0.
	white = 0.
	daylight = 0.
	dusk = 0.
	collision_tests = 0
	can_skip = game.profile.cleared
	hide()
	art.reset()

func stamp(event:String) -> void:
	print("ECLIPSE ",event," tick=",Engine.get_physics_frames()," t=",snappedf(age,.001)," tail=",snappedf(death,.001)," hp=",hp," x=",snappedf(game.pilot.lateral,.01))

func begin(retry:bool) -> void:
	reset()
	replay_intro = retry
	take = game.attempts if retry else 0
	show()
	Audio.play_once(&"overflight",4.)
	stamp("ARRIVAL")

func skip_intro() -> void:
	if not replay_intro or age>=INTRO: return
	age = INTRO
	Audio.stop(&"overflight")
	Audio.silence()
	game.ui.open(&"")
	_start()
	stamp("SKIP")

func _start() -> void:
	_next_wave()


func _next_wave() -> void:
	armed = false
	charge = 0.
	shot_time = -1.
	breach = 0.
	wave += 1
	beat = 0.
	fired = false
	# A retry or five extra missed opportunities changes the phrase, but its
	# actual hit deadline and centre are shared with the art and flight planner.
	var slot := round_in_phase%5
	var variant := take+floori(round_in_phase/5.)
	var lane:int = LANES[phase][(slot+variant*2)%5]
	if variant%2: lane=4-lane
	if hp==1: lane=2
	elif wave>0 and lane==roundi(gate_x/4.2)+2: lane=(lane+2)%5
	gate_x = (lane-2)*4.2
	attack = PATTERNS[phase][variant%3][slot]
	# Phase two now opens with the reflection drill. Warn about the lock
	# only when the targeting wave itself has started.
	if phase==2 and round_in_phase==0: game.radio(10)
	# At full throttle the late helix still needs room to cross back
	# from an outside dodge to the opposite gold ring.
	ring_time = maxf(CONTACT+2.75,CADENCE[phase][(slot+variant)%5] - phase*.32)
	period = ring_time+2.25
	round_in_phase += 1
	spin = 1. if wave%2==0 else -1.
	victim = clampf(roundf(game.pilot.lateral/4.2),-2.,2.)*4.2
	count = 2 if attack in [Attack.SCISSOR,Attack.PATROL,Attack.HELIX] else 1
	_targets(CONTACT)
	_choose()
	_targets(0.)
	warnings += count
	if attack in [Attack.SWEEP,Attack.SCISSOR,Attack.HELIX]: Audio.play_once(&"beam_charge",1.)
	elif attack==Attack.PATROL: Audio.play_once(&"warning_patrol")
	elif attack==Attack.DROP: Audio.play_once(&"lock",-4.)
	stamp("WAVE %d %s"%[wave+1,Attack.keys()[attack]])

func _targets(b:float) -> void:
	var dir := spin
	match attack:
		Attack.DROP, Attack.LOCK_ON:
			targets.x = victim
		Attack.PATROL:
			targets.x = -8.4+4.2*smoothstep(.32,1.81,b)
			targets.y = 8.4-4.2*smoothstep(1.06,2.51,b)
		Attack.SWEEP:
			var travel:=maxf(b-.21,0.)*(6.1 if phase==0 else 10.9)
			targets.x = dir*(8.4-absf(fposmod(travel,33.6)-16.8))
		Attack.SCISSOR:
			targets.x = dir*lerpf(-8.52,5.,smoothstep(.57,2.4,b))
			targets.y = -targets.x
		Attack.HELIX:
			targets.x = victim
			targets.y = 7.22*sin(b*2.31+wave*1.2)
	if count==1: targets.y = 0.

func radius(i:int) -> float:
	if attack==Attack.PATROL: return 2.64
	if attack==Attack.DROP: return 2.92
	if attack==Attack.LOCK_ON or (attack==Attack.HELIX and i==0): return 2.31
	return 1.83

func gap(x:float) -> float:
	var clear := 99.
	for i in count: clear=minf(clear,absf(targets[i]-x)-radius(i))
	return clear

func _choose() -> void:
	var best := INF
	for k in 5:
		var x:float = (k-2)*4.2
		if gap(x)<.51 or (attack==Attack.LOCK_ON and absf(x)<5.8): continue
		var price := absf(game.pilot.lateral-x)+absf(gate_x-x)*.18
		if price<best:
			best=price
			safe=x
	aim = safe

func _strike() -> void:
	shots += 1
	light = 1.
	hit_age = 0.
	hp -= 1
	game.arcade.bonus_points += 1600+phase*450
	game.arcade.event.emit(&"lance",&"eclipse",game.distance,gate_x,hp)
	stamp("IMPACT")
	if hp==0:
		Audio.silence()
		death = 0.
		Engine.time_scale = .23
		Audio.begin_finale()
		Audio.play_once(&"rupture",5.)
		game.arcade.bonus_points += 15000
		stamp("SPLIT")
		return
	Audio.play_once(&"lance_hit",2.)
	if hp==1:
		finish = true
		game.tower.say(&"core",true)
		count = 0
		aim = 0.
		gate_x = 0.
		beat = 0.
		ring_time = 2.35
		fired = false
		charge = 0.
		return
	if hp%3==0:
		phase += 1
		round_in_phase = 0
		change = 1.8
		Engine.time_scale = .32
		Audio.play_once(&"shear",.5)
		stamp("PHASE %d"%(phase+1))

func step(dt:float) -> void:
	var wall := dt/Engine.time_scale
	var old := age
	age += wall
	light = move_toward(light,0.,wall*2.3)
	hit_age += wall
	hp_lag = move_toward(hp_lag,float(hp)/HP,wall*.109)
	dusk = smoothstep(0.,42.,age)
	if change>0.:
		if phase==1 and change>1.05 and change-wall<=1.05: game.radio(9)
		change=maxf(0.,change-wall)
		if change<.86: Engine.time_scale=1.
	if old<3.31 and age>=3.31: game.radio(7)
	if old<INTRO and age>=INTRO: _start()
	if old<7.62 and age>=7.62: game.radio(8)
	if wave<0: return
	if salvage>=0.:
		salvage+=dt
		if salvage>=SALVAGE_TIME:
			salvage=-1.
			_next_wave()
		return
	if finish:
		_finale(dt)
		return
	if raid>=0.:
		if raid<2.88 and raid+wall>=2.88:
			if game.pilot.air<1.25:game.arcade.damage(&"wing",game.distance,0.,game.pilot.lateral)
			else:
				game.pilot.cleared_jump=true
				if absf(game.pilot.lateral-pass_side*4.2)<2.05:
					for i in 3: game.arcade.reward(&"air",game.distance,game.pilot.lateral)
					game.flight.collected+=3
					Audio.play_once(&"resonate",-3.)
		raid+=wall
		if raid>=PASS_DURATION:
			raid=-1.
			_next_wave()
		return
	var b := beat
	beat += dt
	if b<LOCK and beat>=LOCK and attack in [Attack.LOCK_ON,Attack.HELIX]:
		victim = clampf(roundf(game.pilot.lateral/4.2),-2.,2.)*4.2
		_targets(CONTACT)
		_choose()
		Audio.play_once(&"lock",1.5)
	if b<1.7 and beat>=1.7 and attack in [Attack.SWEEP,Attack.SCISSOR,Attack.HELIX]:
		Audio.play_once(&"beam_cast",1.)
	_targets(beat)
	if beat<=CONTACT+.1:
		var free := 0
		for i in 5:
			if gap((i-2)*4.2)>0.: free+=1
		min_free = mini(min_free,free)
		collision_tests += 1
	if attack==Attack.LOCK_ON:
		breach = maxf(-15.,(CONTACT+.68-beat)*game.speed) if beat>LOCK else 0.
		if b<CONTACT+.68 and beat>=CONTACT+.68:
			aim=gate_x
			if absf(game.pilot.lateral)<5.8 and game.pilot.air<.35: game.arcade.damage(&"breach",game.distance,0.,game.pilot.lateral)
	if b<CONTACT and beat>=CONTACT:
		_targets(CONTACT)
		var a:float = lerpf(pilot_x,game.pilot.lateral,clampf((CONTACT-b)/dt,0.,1.))
		warning_min=minf(warning_min,CONTACT-LOCK if attack in [Attack.LOCK_ON,Attack.HELIX] else CONTACT)
		for j in count:
			if absf(a-targets[j])<radius(j) and not (attack==Attack.PATROL and game.pilot.air>1.6):
				game.arcade.damage(&"eclipse",game.distance,targets[j],a)
		if attack in [Attack.DROP,Attack.LOCK_ON,Attack.HELIX]: Audio.play_once(&"detonate",1.5)
		elif attack==Attack.PATROL: Audio.play_once(&"approach")
		if attack!=Attack.LOCK_ON: aim = gate_x
	for lead:float in PICKUPS:
		var at := ring_time-lead
		if b<at and beat>=at:
			var lane_x:float = lerpf(pilot_x,game.pilot.lateral,(at-b)/dt)
			if absf(lane_x-gate_x)<=2.05 and game.throttle:
				game.arcade.reward(&"air",game.distance,gate_x)
				game.flight.collected+=1
	if b<ring_time and beat>=ring_time:
		var cross:float = lerpf(pilot_x,game.pilot.lateral,clampf((ring_time-b)/dt,0.,1.))
		armed = game.throttle and absf(cross-gate_x)<=2.72
		if armed:
			aim = gate_x
			game.arcade.reward(&"armed",game.distance,gate_x)
			Audio.play_once(&"resonate",1.)
			stamp("ARMED")
		else:
			missed+=1
			game.tower.missed(&"miss_ring")
			stamp("MISS")
	if armed:
		var lock:bool = game.arcade.mode==&"manual" and game.throttle
		charge = move_toward(charge,1. if lock else 0.,dt*(5. if lock else 3.))
		if charge>=1.:
			armed = false
			fired = true
			shot_time = beat
			period = beat+FLIGHT+1.06
			Audio.play_once(&"beam_cast")
	if fired and b<shot_time+FLIGHT and beat>=shot_time+FLIGHT:
		_strike()
		if finish: return
	if beat>=period and not (armed and charge>0. and game.arcade.mode==&"manual"):
		if armed:
			missed+=1
			game.tower.missed(&"miss_hold")
		armed = false
		if round_in_phase==0 and phase>0:
			# Each armour break leaves a field of shrapnel. Finish the old
			# impact before borrowing the road for the two counterattacks.
			salvage=0.
			count=0
			fired=false
			breach=0.
			aim=0.
			game.night.begin_salvage(phase)
			stamp("SALVAGE %d"%phase)
		elif round_in_phase==2 and passes==phase and phase<2:
			# No collision volume, projectiles or gate during the fly-by.
			raid=0.
			passes+=1
			count=0
			fired=false
			aim=0.
			pass_side=-1. if phase==1 else 1.
			Audio.play_once(&"overflight",3.+phase*.5)
			stamp("RAID %d"%passes)
		else: _next_wave()

func _finale(dt:float) -> void:
	closing = move_toward(closing,minf(streak,2.),dt*1.7)
	if pierce>=0.:
		pierce += dt
		game.speed = 304.
		if pierce>=.46: _strike()
		return
	var previous := beat
	beat += dt
	if streak>0. and game.throttle: game.speed = maxf(game.speed,156.+streak*48.)
	if previous<ring_time and beat>=ring_time:
		if absf(game.pilot.lateral)<2.85 and game.throttle:
			streak += 1
			game.arcade.reward(&"gate",game.distance,0.)
			if streak==3:
				Audio.play_once(&"salvo",-2.)
				if Audio.radio_left<=0.:
					# He went straight through all three, as she asked.
					game.tower.say(&"ln_x_ok4",true)
				pierce = 0.
				game.speed = 304.
				Engine.time_scale = .42
				return
		else:
			streak = 0
			missed += 1
			game.tower.once(&"core_gas" if absf(game.pilot.lateral)<2.85 and not game.throttle else &"core_retry")
		beat = 0.
		ring_time = .86 if streak>0 else 1.7

func credits(dt:float) -> void:
	var last:=death
	death+=dt/Engine.time_scale
	hit_age=death
	if last<2.1 and death>=2.1: Engine.time_scale=1.
	if last<4.68 and death>=4.68:
		Audio.play_once(&"breaker",2.)
		stamp("IMPACT SEA")
	if last<DRIFT and death>=DRIFT:
		game.radio(11)
		Audio.wind_only=false
		stamp("RELEASE")
	game.tower.decide_tape(death,death-last)
	if last<DRIFT+6.6 and death>=DRIFT+6.6 and not game.tower.heard.has(&"tape_ask"):
		game.tower.sign_off()
	# One personal question on the open sea, once the channel is clear.
	if death>=ASK_FROM and death<ASK_FROM+1.5 and Audio.radio_left<=0. and not game.tower.heard.has(&"passenger"):
		game.tower.say(&"passenger",true)
	if last<FILM and death>=FILM:
		# Stay on the inside of the vehicle for the entire dolly, even after it
		# returns to the central lane. A roadside light must never cross the lens.
		track_side = -1. if game.pilot.lateral>0. else 1.
		stamp("DOLLY")
	# Six o'clock. The city takes the stick for a moment and she gives it back.
	# His answer to her question comes first. The line waits for a clear channel.
	var tower=game.tower
	if death>=SIX and not tower.heard.has(&"ln_x_six") and tower.seat_press<0. and Audio.radio_left<=0. and Audio.sounds.has(&"ln_x_six"):
		if death+Audio.call_length(&"ln_x_six")<DAWN+3.: tower.say(&"ln_x_six",true)
	if last<DAWN and death>=DAWN:
		stamp("DAYBREAK")
	# The sunrise line waits for a six o'clock line pushed late by his answer.
	if death>=DAWN+1.68 and not dawn_called and (Audio.radio_left<=0. or death>=DAWN+3.2):
		dawn_called = true
		game.radio(12)
	if last<ROLL and death>=ROLL: stamp("CREDITS")
	if last<ROLL+21. and death>=ROLL+21.: game.tower.play_tape()
	if death>=FILM: game.tower.private_channel(death)
	dusk = 1.-smoothstep(1.,10.,death)
	white = smoothstep(DAWN-1.57,DAWN-.09,death)*(1.-smoothstep(DAWN+.21,DAWN+1.98,death))
	daylight = 1. if death>=DAWN else 0.

func steer() -> float:
	if salvage>=0.: return game.night.steer()
	if raid>=0.:
		var line:=pass_side*4.2*smoothstep(.1,1.21,raid)*(1.-smoothstep(3.08,4.25,raid))
		return clampf((line-game.pilot.lateral)*.57-game.pilot.velocity*.033,-1.,1.)
	if death>=18.45 and death<18.95 and game.tower.heard.has(&"tape_ask"): return -.82
	if death>=0.: return sin(death*.62)*.21
	return clampf((aim-game.pilot.lateral)*.57-game.pilot.velocity*.033,-1.,1.)

func free_flight() -> bool:
	return death>=DRIFT and death<FILM

func camera_pose() -> void:
	var cam: Camera3D=game.camera
	var x:float=game.pilot.lateral
	var p:=Vector3(x,1.,0.)
	var tremor:=0.
	var eye:=Vector3(x*.78,2.85,11.55)
	var axis:=Vector3(x*.56,3.97,-22.)
	var fov:float=75.+27.*smoothstep(0.,1.,game.camera.hyper)
	view_bank=0.
	if death<0.:
		var launch:=1.-smoothstep(4.95,INTRO,age)
		var over:=smoothstep(1.35,2.95,age)*(1.-smoothstep(3.27,5.,age))
		var tilt:=sin(PI*change/1.8)*(1. if game.demo else .38)
		var close:=.5+.5*sin(.361*age)
		eye+=Vector3(launch*4.7,launch*1.4-tilt*.85,launch*2.1)
		axis.y+=.381*close+1.23*tilt+over*15.
		fov+=6.*over-11.*tilt-6.*close*launch
		tremor=over*.61+light*.75
		var weight:=1. if game.demo else .38
		if raid>=0.:
			var sweep:=smoothstep(.35,2.76,raid)*(1.-smoothstep(3.03,5.43,raid))
			var look:=sin(smoothstep(.42,5.32,raid)*PI)
			var sign_x:=pass_side
			eye+=Vector3(-3.28*sign_x,-1.43,1.76)*look*weight
			axis+=Vector3(sign_x*(3.5+phase*4.),7.5+phase*.71,5.)*weight*sweep
			view_bank=sign_x*(.086+.024*phase)*look*weight
			fov+=(16.+phase*3.)*sweep*weight
			tremor+=.72*exp(-absf(raid-2.84)*4.3)
		elif salvage>=0.:
			var panning:=sin(PI*salvage/SALVAGE_TIME)
			eye+=Vector3(1.7*sin(salvage*.61)*weight,2.1,4.25)*panning
			axis.y+=.95*panning
			view_bank=.054*panning*sin(salvage*.73)*weight
			fov+=6.*panning
		elif wave>=0:
			var angle:float=sin(change*PI/1.8)*weight
			var lock_shot:float=0.
			if attack in [Attack.HELIX,Attack.LOCK_ON]:
				lock_shot=smoothstep(.0,.51,beat)*(1.-smoothstep(.9,1.72,beat))*weight
			var last_gate:float=0.
			if hp==1:
				last_gate=smoothstep(-2.48,-1.46,beat-ring_time)*(1.-smoothstep(-1.23,-.47,beat-ring_time))*weight
			var dir:float=1. if phase==1 else -1.
			eye+=Vector3(4.7*dir*angle+spin*2.18*lock_shot, -1.07*angle+.83*lock_shot-.96*last_gate, .8*angle+.41*lock_shot-1.62*last_gate)
			eye.x=clampf(eye.x,-9.4,9.4)
			axis+=Vector3(-dir*angle*3.6,angle*2.48+last_gate*1.21,.0)
			view_bank=(angle*dir*.076+lock_shot*spin*.034)
			fov+=4.*angle+3.7*lock_shot-4.*last_gate
	elif death<DRIFT:
		eye=eye.lerp(Vector3(-4.6,2.05,12.5),sin(PI*death/DRIFT))
		axis=axis.lerp(Vector3(0,7.,-29),1.-smoothstep(3.2,8.,death))
		fov=lerpf(57.,81.,smoothstep(.82,5.,death))
		tremor=exp(-death*.86)+.61*exp(-absf(death-5.3)*1.63)
	elif death<FILM:
		fov=81.-10.*smoothstep(DRIFT,FILM,death)
	elif death<DAWN:
		var t:=death-FILM
		var pan:=smoothstep(2.17,5.66,t)
		var pull:=smoothstep(4.4,8.44,t)
		eye=p+Vector3(track_side*8.08*cos(pan*PI*.5),.25+1.6*pan+4.5*pull,1.06+pan*7.+pull*32.)
		eye.x=clampf(eye.x,-9.5,9.5)
		axis=p+Vector3(0,.29+pan*1.06,-.58-pan*8.-pull*15.)
		fov=lerpf(52.,62.,pan)
	else:
		var t:=death-DAWN
		eye=p+Vector3(-1.95+.84*sin(t*.13),1.49+.54*cos(t*.18),10.95+sin(t*.16)*1.27)
		axis=p+Vector3(-2.57,1.82,-6.62)
		fov=56.+sin(t*.24)*4.
	eye += Vector3(cos(age*131.+death*113.),sin(age*151.+death*91.),0)*tremor*cam.shake_strength*.25
	if death<0.:
		eye.y+=game.pilot.air*.52
		var surge:=charge*(1.-smoothstep(0.,.72,hit_age) if fired else 1.)
		var kick:=sin(PI*smoothstep(0.,.48,hit_age))
		eye.z+=surge*1.7+kick*.68*cam.shake_strength
		axis.y+=surge*1.42
		fov+=surge*7.-kick*4.
		if finish:
			var rush:=closing
			eye.y-=.35*rush
			fov=lerpf(fov+4.*rush,57.,smoothstep(.05,.46,pierce))
	cam.position=eye
	cam.look_at(axis)
	if absf(view_bank)>.00001: cam.rotate_object_local(Vector3.BACK,view_bank)
	cam.fov=fov
