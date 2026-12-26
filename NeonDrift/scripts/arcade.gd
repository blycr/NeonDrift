extends RefCounted
## Gameplay bus. s and x are track coordinates, so subscribers survive rebases.
## Subscribe through Run.arcade. Event value carries the source-specific detail:
## spawn = serial, warning = seconds (laser) or target x (patrol), turn = target x,
## sweep = elapsed warning, pass = clearance in m, reward = actual charge gained,
## combo = multiplier, boost_start = charge, boost_end = cumulative seconds,
## damage = shields left, crash = total hits, sector = zero-based index.
## Use event for one-shot effects and counters for the latest complete snapshot.
signal event(kind: StringName, source: StringName, s: float, x: float, value: float)
signal counters(shields: int, energy: float, chain: int, multiplier: float, best: int,
		cells: int, near_misses: int, hits: int, boost_seconds: float)
const GATE_SECONDS := 1.55
const MAX_SPEED := 212.
const GATE_SPEED := 156.
const STRIP_SPEED := 1080./3.6
const STRIP_BOOST_SPEED := 1200./3.6
const FLOW_SPEED := 264.
const FLOW_DURATION := 8.
var focus:=0.
var flow_left:=0.
var flow_edge:=0.
var focus_wait:=0.
var flow_count:=0

func build_flow(points:float,s:float,x:float) -> void:
	if destroyed or immunity>1.18:return
	if flow_left>0.:
		flow_left=minf(FLOW_DURATION,flow_left+points*.04)
		return
	focus_wait=4.
	focus=minf(100.,focus+points)
	if focus>=100.:
		focus=0.
		flow_left=FLOW_DURATION
		flow_edge=.58
		flow_count+=1
		event.emit(&"flow",&"start",s,x,FLOW_DURATION)

func break_flow() -> void:
	focus=0.
	flow_left=0.
	flow_edge=0.
	focus_wait=0.

var stop := 0.
var flash := 0.
var takedowns := 0
const DRAIN := 31.
const NITRO_SEGMENTS := 3
const NITRO_COST := 100. / NITRO_SEGMENTS
# Charge still available to this tap. Pickups cannot extend the burst.
var nitro_left := 0.
var shields := 3
var energy := 0.
var chain := 0
var multiplier := 1.
var best := 0
var cells := 0
var near_misses := 0
var hits := 0
var repairs := 0
var gates := 0
var boost_seconds := 0.
var immunity := 0.
var gate_time := 0.
var strip_time := 0.
var burst_source:=&"gate"
var decay := 0.
var mode: StringName = &""
var intensity := 0.
var depleted := false
var charge_flash := 0.
var destroyed := false
var damage_offset := 0.
var damage_side := 0.
var damage_source: StringName
var damage_portal:=false
var rub_loss:=0.
var rub_side:=0.
var score := 0
var peak_speed := 0.
var bonus_points := 0.
var fast_seconds := 0.

# Total = floor(metres * 2 + seconds at >= 90 m/s * 120 + event points).
# Cells +100, close passes +400 and gates +250, each multiplied once at pickup
# by the new chain tier (x1 to x10). Damage never removes earned points.
func score_step(metres: float, speed: float, dt: float) -> void:
	peak_speed = maxf(peak_speed,speed)
	if speed>=90.: fast_seconds += dt
	score = floori(metres*2.+fast_seconds*120.+bonus_points)

func reset() -> void:
	break_flow()
	flow_count=0
	stop = 0.
	flash = 0.
	takedowns = 0
	score = 0
	peak_speed = 0.
	fast_seconds = 0.
	bonus_points = 0.
	shields = 3
	energy = 0.
	nitro_left = 0.
	chain = 0
	multiplier = 1.
	best = 0
	cells = 0
	near_misses = 0
	hits = 0
	repairs = 0
	gates = 0
	boost_seconds = 0.
	immunity = 0.
	gate_time = 0.
	strip_time = 0.
	burst_source=&"gate"
	decay = 0.
	mode = &""
	intensity = 0.
	depleted = false
	charge_flash = 0.
	destroyed = false
	damage_side = 0.
	damage_source = &""
	damage_portal=false
	rub_loss=0.
	rub_side=0.
	event.emit(&"reset",&"pilot",0.,0.,0.)
	publish()

func publish() -> void:
	counters.emit(shields,energy,chain,multiplier,best,cells,near_misses,hits,boost_seconds)

func _set_mode(next: StringName, s: float, x: float) -> void:
	if mode==next:
		return
	if flow_left>0. and mode in [&"manual",&"flow"] and next in [&"manual",&"flow"]:
		mode=next
		return
	if mode!=&"":
		event.emit(&"boost_end",mode,s,x,boost_seconds)
	mode = next
	if mode!=&"":
		event.emit(&"boost_start",mode,s,x,energy)

func _combo(next: int, s: float, x: float) -> void:
	chain = maxi(0,next)
	best = maxi(chain,best)
	multiplier = 1.+minf(9.,floorf(chain/4.)*.25)
	event.emit(&"combo",&"pilot",s,x,multiplier)

# The longest running burst determines the remaining time and HUD source.
func extend_burst(source:StringName,duration:float) -> void:
	# A longer, weaker gate or landing must not mask a live strip.
	if source in [&"tide",&"pad",&"express",&"sky"]:
		strip_time=maxf(strip_time,duration)
	if duration>=gate_time:
		gate_time=duration
		burst_source=source

func tap_nitro() -> bool:
	if nitro_left>0. or destroyed or immunity>=1.18: return false
	nitro_left = NITRO_COST if flow_left>0. else minf(energy,NITRO_COST)
	depleted = false
	return nitro_left>0.

func tick(dt: float, held: bool, s: float, x: float, powered:=true, starting:=false) -> void:
	flow_left=maxf(0.,flow_left-dt)
	flow_edge=maxf(0.,flow_edge-dt)
	focus_wait=maxf(0.,focus_wait-dt)
	if focus_wait==0.:focus=maxf(0.,focus-dt*3.)
	flash = maxf(0.,flash-dt*6.)
	immunity = maxf(0.,immunity-dt)
	charge_flash = maxf(0.,charge_flash-dt*3.)
	gate_time = maxf(0.,gate_time-dt)
	strip_time = maxf(0.,strip_time-dt)
	decay -= dt
	if chain>0 and decay<=0.:
		_combo(chain-1,s,x)
		decay = .33
	if not powered or (energy<=0. and flow_left<=0.): nitro_left=0.
	var boosting:=held or nitro_left>0.
	var spend:=minf(dt*DRAIN,nitro_left) if not held else dt*DRAIN
	nitro_left=maxf(0.,nitro_left-spend)
	if not boosting or energy>=8.:
		depleted = false
	if not powered:
		_set_mode(&"",s,x)
	elif starting:
		_set_mode(&"manual",s,x)
	elif flow_left>0.:
		# The boss still requires a deliberate nitro press to fire.
		_set_mode(&"manual" if boosting else &"flow",s,x)
	elif gate_time>0. and (not boosting or energy<=0.):
		_set_mode(&"gate",s,x)
	elif boosting and energy>0. and not depleted and immunity<1.18:
		_set_mode(&"manual",s,x)
		energy = maxf(0.,energy-spend)
		if energy<.00001: energy=0.
		if energy<=0.:
			nitro_left=0.
			depleted = true
			event.emit(&"depleted",&"manual",s,x,0.)
			_set_mode(&"",s,x)
	else:
		_set_mode(&"",s,x)
	if mode!=&"":
		boost_seconds += dt
	intensity = move_toward(intensity,1. if mode!=&"" else 0.,dt*7.)

func reward(kind: StringName, s: float, x: float) -> void:
	if destroyed:
		return
	var charge := 0.
	match kind:
		&"tide":
			charge=0. # continuous charge is measured in seconds on the stream
		&"cargo", &"air":
			charge=9.
			cells+=1
		&"cell":
			cells += 1
			charge = 0. if mode==&"manual" else 5.
		&"near":
			near_misses += 1
			charge = 32.
		&"shift_near":
			near_misses += 1
			charge = 50.
			bonus_points += 950.*multiplier
		&"kill":
			takedowns += 1
			shields = mini(3,shields+1)
			charge = 60.
			bonus_points += 1400.*multiplier
		&"apex", &"upper":
			charge = 14.
			bonus_points += 500.*multiplier
		&"slam":
			charge = 8.
			extend_burst(&"slam",.6)
		&"armed":
			charge = 100.
			gates += 1
		&"gate":
			gates += 1
			charge = 24.
			extend_burst(&"gate",GATE_SECONDS)
			intensity = 1.
		&"repair":
			if shields<3:
				shields += 1
				repairs += 1
			else:
				kind = &"surplus"
				charge = 12.
		_:
			return
	if kind in [&"near",&"shift_near",&"kill",&"slam"]:
		if kind!=&"kill" or mode!=&"manual":
			stop = .040
		flash = 1.
	charge = minf(100.-energy,charge)
	energy += charge
	charge_flash = 1.
	if kind==&"gate" and flow_left<=0.:
		_set_mode(&"gate",s,x)
	if kind!=&"repair" and kind!=&"surplus":
		_combo(chain+1,s,x)
		match kind:
			&"kill": build_flow(32.,s,x)
			&"shift_near":build_flow(27.,s,x)
			&"near":build_flow(20.,s,x)
			&"apex":build_flow(9.,s,x)
			&"armed":build_flow(26.,s,x)
		bonus_points += (100. if kind==&"cell" else (400. if kind==&"near" else 250.))*multiplier
		decay = 3.
	event.emit(&"reward",kind,s,x,charge)
	publish()

func side_contact(x:float,pilot_x:float,offset:float,loss:=-1.) -> void:
	if immunity>0. or rub_loss>0.: return
	rub_side=signf(pilot_x-x)
	rub_loss=loss if loss>0. else lerpf(.095,.045,smoothstep(.53,.96,offset))

func damage(source: StringName, s: float, x: float, pilot_x: float, portal:=false) -> void:
	if immunity>.00001 or destroyed:
		return
	break_flow()
	hits += 1
	stop = .040
	damage_side = signf(pilot_x-x) if absf(pilot_x-x)>.22 and source in [&"racer",&"patrol",&"hauler",&"wall",&"laser",&"eclipse"] else 0.
	damage_offset = absf(pilot_x-x)
	damage_source = source
	damage_portal=source==&"laser" and portal
	immunity = 1.5
	nitro_left = 0.
	gate_time = 0.
	strip_time = 0.
	intensity = 0.
	_set_mode(&"",s,pilot_x)
	_combo(0,s,pilot_x)
	destroyed = shields==0
	shields = maxi(0,shields-1)
	event.emit(&"damage",source,s,x,shields)
	if destroyed:
		event.emit(&"crash",source,s,x,hits)
	publish()
