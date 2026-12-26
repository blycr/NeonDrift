extends RefCounted
## Free play at a standstill. No route controls are consumed here. All dates
## below are seconds on the same unpaused clock as the rest of the parked radio.
const LEFT:=1
const RIGHT:=2
const BOOST:=4
const BOTH:=LEFT|RIGHT
const SLIDE:=&"rock_slide"
const MOTOR:=&"rev_wait"
const RACE:=&"stunt_live"
const FOLLOW:= {SLIDE:&"rock_again", MOTOR:&"rev_again", RACE:&"stunt_again"}
const LIMIT:=.82
const SIDE_THRESHOLD:=.4
var last_side:=0
var flips:=0
var last_flip:=-10.
var rev:=0.
var together:=0
var pending:StringName
var ready:=0.
var current:StringName
var scene:StringName
var finished:=false
var age:=0.
var after:=0.
var blocked:=0.
var seen:={}
var seat:=0.
var stable:=0.
var wrong:=0.
var crossed:=0
var side:=0
var nudged:=false
var answer:StringName
var pressed:=false
var let_go:=false
var release_lag:=0.
var departure:StringName
var delay:=0.

func _clear_motion() -> void:
	last_side=0
	last_flip=-10.
	flips=0
	rev=0.
	together=0
	pending=&""

func reset() -> void:
	if scene==SLIDE and current==Audio.radio_key and Audio.radio_left<=0.: Audio.seat_pan(0.)
	_clear_motion()
	current=&""
	scene=&""
	finished=false
	seen.clear()
	blocked=0.

func busy() -> bool:
	return current!=&"" or pending!=&""

func cut_intro(t) -> bool:
	if pending==&"" or t.parked.still<ready or Audio.radio_key!=&"bean_list": return false
	var at:float=Audio.sounds[&"bean_list"].get_length()-Audio.radio_left
	for beat:float in [.62,1.94,2.55,3.14,3.72,4.24,4.79,5.41,6.12,6.96,8.04,9.88]:
		if at>=beat and at<beat+.06 or Audio.radio_left<=0.:
			Audio.silence()
			t.quiet=.22
			break
	return true

func opening() -> bool:
	return busy() or rev>.85 or flips>=2 or not seen.is_empty()

func _observe(t,dt:float,held:int,edge:int) -> void:
	var now:float=t.parked.still
	rev=rev+dt if held&BOOST else 0.
	if rev==0.: together=0
	if now-last_flip>.64:
		last_side=0
		flips=0
		together=0
	var bank:=held&BOTH
	if bank==0: bank=edge&BOTH
	if bank in [LEFT,RIGHT] and bank!=last_side:
		if last_side!=0:
			flips+=1
			if rev>0.: together+=1
		last_side=bank
		last_flip=now
	if now<blocked or finished: return
	var choice:=&""
	if together>=4 and rev>=1.15: choice=RACE
	elif current==&"":
		if flips>=4: choice=SLIDE
		elif rev>=2.35: choice=MOTOR
	if choice==&"" or seen.has(choice) or (pending!=&"" and choice!=RACE): return
	if t.jokes.has(choice):
		if t.jokes.has(FOLLOW[choice]): return
		if choice==MOTOR and not (t.jokes.has(&"rev_hum") or t.jokes.has(&"rev_duet")): return
	if pending!=choice:
		pending=choice
		ready=now+.58

func _say(t,id:StringName,end:=false) -> bool:
	if not t.parked._speak(t,id): return false
	current=id
	age=0.
	after=-Audio.radio_left
	finished=end
	if scene==SLIDE: Audio.seat_pan(seat)
	return true

func _finish(t) -> void:
	if scene==SLIDE and current==Audio.radio_key: Audio.seat_pan(0.)
	_clear_motion()
	current=&""
	scene=&""
	t.parked.line=&"done"
	blocked=t.parked.still+2.
	finished=false

func _start(t) -> void:
	scene=pending
	seen[scene]=true
	seat=-LIMIT if last_side==LEFT else LIMIT
	pending=&""
	stable=0.
	wrong=0.
	crossed=0
	pressed=false
	let_go=false
	release_lag=0.
	nudged=false
	answer=&""
	if t.jokes.has(scene):
		_say(t,FOLLOW[scene],true)
	else:
		_say(t,scene)

func _rock(t,dt:float,held:int,edge:int,free:bool) -> void:
	if current==SLIDE:
		if age<2.8 and last_side!=0:
			seat=move_toward(seat,-LIMIT if last_side==LEFT else LIMIT,dt*6.)
		else: seat=move_toward(seat,LIMIT if seat>=0. else -LIMIT,dt*6.)
		Audio.seat_pan(seat)
		if free and after>.75: _say(t,&"rock_left" if seat>0. else &"rock_right")
		return
	if current in [&"rock_left",&"rock_right"] and age<1.1: return
	var axis:=Input.get_axis("left_bank","right_bank")
	if absf(seat)>.35: side=signi(roundi(seat*10.))
	seat=clampf(seat+axis*dt*1.42,-LIMIT,LIMIT)
	Audio.seat_pan(seat)
	if absf(axis)>.15:
		nudged=true
		if seat*side<-.35: crossed+=1
	wrong=wrong+dt if absf(seat)>=.81 and axis*seat>.25 else 0.
	stable=stable+dt if absf(axis)<.14 and absf(seat)<.25 and not (held&BOTH) else 0.
	if edge&BOOST and not t.jokes.has(&"rock_jet"): answer=&"rock_jet"
	if (held&BOTH)==BOTH and not t.jokes.has(&"rock_both"): answer=&"rock_both"
	if wrong>.35 and not t.jokes.has(&"rock_wrong") and crossed==0: answer=&"rock_wrong"
	if not free: return
	if stable>.54:
		_say(t,&"rock_late" if crossed>0 or t.heard.has(&"rock_wrong") else &"rock_ok",true)
	elif crossed>=2 and after>.65:
		_say(t,&"rock_pin",true)
	elif crossed==1 and absf(seat)>.46 and after>.55 and not (t.heard.has(&"rock_over_l") or t.heard.has(&"rock_over_r")):
		_say(t,&"rock_over_l" if seat>0. else &"rock_over_r")
	elif answer!=&"" and after>.61:
		_say(t,answer)
		answer=&""
	elif nudged and absf(seat)<.71 and not t.heard.has(&"rock_move") and stable==0.:
		_say(t,&"rock_move")
	elif after>6.5:
		if seat>SIDE_THRESHOLD:
			_say(t,&"rock_seat",true)
		elif seat< -SIDE_THRESHOLD: _say(t,&"rock_stay",true)
		else: _say(t,&"rock_ok",true)

func _motor(t,dt:float,held:int,edge:int,free:bool) -> void:
	var down:=bool(held&BOOST)
	release_lag=0. if down else release_lag+dt
	match current:
		MOTOR:
			if free and after>.88: _say(t,&"rev_pass" if down else &"rev_release")
		&"rev_pass",&"rev_release",&"rev_air":
			if down or edge&BOOST: pressed=true
			if current!=&"rev_release": pressed=true
			if not free: return
			if release_lag>.27 and pressed: _say(t,&"rev_hum")
			elif not pressed and after>6.: _finish(t)
			elif down and after>3.5: _say(t,&"rev_nope" if current==&"rev_air" else &"rev_air")
		&"rev_hum":
			if edge&BOOST:
				answer=&"rev_cut" if Audio.radio_left>.32 else &"rev_offer"
			if free and answer!=&"": _say(t,answer)
			elif free and after>1.85: _say(t,&"rev_who",true)
		&"rev_cut":
			if free and after>1.05: _say(t,&"rev_offer")
		&"rev_offer",&"rev_nope":
			if free and rev>.36: _say(t,&"rev_duet")
			elif free and after>6.: _finish(t)
		&"rev_duet":
			if not down and Audio.radio_left>.22: let_go=true
			if free and after>.82: _say(t,&"rev_fade" if let_go else &"rev_pair",true)

func step(t,dt:float,held:int,edge:int) -> bool:
	if current!=&"" and current!=Audio.radio_key:
		_finish(t)
		return false
	_observe(t,dt,held,edge)
	var free:bool=Audio.radio_left<=0. and t.quiet<=0.
	if current!=&"":
		age+=dt
		after+=dt
		if finished:
			if current==&"rock_late":
				seat=move_toward(seat,0.,dt*.72)
				Audio.seat_pan(seat)
			if free and after>1.5: _finish(t)
			return true
	if pending!=&"" and t.parked.still>=ready:
		if free: _start(t)
		return true
	if current==&"": return pending!=&""
	match scene:
		SLIDE: _rock(t,dt,held,edge,free)
		MOTOR: _motor(t,dt,held,edge,free)
		RACE:
			if free and after>.64:
				var stopped:bool=rev==0. and t.parked.still-last_flip>1.5
				_say(t,&"stunt_cut" if stopped else &"stunt_zero",true)
	return true

# Leave the controls live while she talks. A real departure can steal the
# punch line, but only reply once the boat has actually moved.
func drive(t,dt:float) -> void:
	var g=t.g
	if busy() or not seen.is_empty() or rev>0. or last_side!=0:
		if current!=&"" and Audio.radio_key==current:
			if current==RACE and age>2.: departure=&"stunt_launch"
			elif current==&"stunt_zero": departure=&"stunt_bait"
			elif scene==SLIDE and not finished:
				# Capture her actual position before resetting the parked controls.
				# Damage also enters drive(), but isn't an invitation.
				departure=&"rock_run"
			elif scene==MOTOR and current in [&"rev_hum",&"rev_duet",&"rev_pass",&"rev_air"]: departure=&"rev_tookoff"
			if Audio.radio_left>0. and not finished:
				Audio.silence()
				t.quiet=.24
		delay=.86
		reset()
	if departure==&"": return
	delay-=dt
	if delay>0.: return
	var id:=departure
	departure=&""
	if g.speed<36. or t.damage_age<2. or t.chapter==4 or not Audio.voice_enabled: return
	var duration:float=Audio.sounds[id].get_length()
	if t.chapter==0 and g.distance+duration*maxf(g.speed,150.)>6580.: return
	if t.chapter in [1,2,3] and not g.story.link: return
	if not t._approaching_event(duration+.7): t._banter(id)
