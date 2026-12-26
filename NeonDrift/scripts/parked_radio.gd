extends RefCounted
## One stop is a conversation. State here belongs to one stage; the tower
## remembers delivered lines (including the pilot's first answer) across retries.
const LEFT := 1
const RIGHT := 2
const BOOST := 4
const BRAKE := 8
const GAS := 16
var mic:=preload("res://scripts/open_mic.gd").new()
var stunts:=preload("res://scripts/parked_stunts.gd").new()
const QUESTIONS := [&"idle_start",&"idle_stop",&"idle_pass",&"idle_again"]
var line:StringName
var still := 0.
var silence := 0.
var rank_at_stop := 0
var lost_field := false
var gifted := false
var brake_lead := false
var stopped_at := -1.
var nudges := 0
var nudging := false
var left_on_cue := false
var returning := -1.
var leaving_game:=false
var pedals := 0.
var previous := 0
var pending := 0
var first := 0
var last := 0
var changes := 0
var taps := 0
var delay := -1.

func _buttons() -> int:
	var mask:=0
	if Input.get_action_strength("left_bank")>.55: mask|=LEFT
	if Input.get_action_strength("right_bank")>.55: mask|=RIGHT
	if Input.is_action_pressed("thrust"): mask|=BOOST
	if Input.get_action_strength("brake")>.5: mask|=BRAKE
	if Input.is_action_pressed("gas"): mask|=GAS
	return mask

# Also keep a tap whose release arrived before the next physics tick.
func press(event:InputEvent) -> void:
	if event.is_action_pressed("left_bank"): pending|=LEFT
	if event.is_action_pressed("right_bank"): pending|=RIGHT
	if event.is_action_pressed("thrust"): pending|=BOOST
	if event.is_action_pressed("brake"): pending|=BRAKE
	if event.is_action_pressed("gas"): pending|=GAS

func _speak(t,id:StringName) -> bool:
	if not t._banter(id): return false
	line=id
	silence=0.
	first=0
	last=0
	taps=0
	changes=0
	delay=-1.
	previous=_buttons()
	pending=0
	return true

func _answer() -> StringName:
	if line==&"idle_quiet": return &"idle_late"
	if first==(LEFT|RIGHT): return &"idle_both"
	if changes>=2: return &"idle_wiggle"
	if changes==1: return &"idle_fix" if line==&"idle_check" and last==LEFT else &"idle_wiggle"
	if first==0 and taps==0: return &"idle_brake"
	if first==0: return &"idle_taps" if taps>=3 else &"idle_tap"
	if line==&"idle_reverse": return &"idle_same" if first==RIGHT else &"idle_opposite"
	return &"idle_left" if first==LEFT else &"idle_right"

func _listen(t,dt:float,held:int,edge:int) -> void:
	# Ignore steering already held before the question, including stick drift.
	if Audio.radio_left>.48: return
	var direction:=edge&(LEFT|RIGHT)
	if direction!=0:
		if (held&3)==3: direction=LEFT|RIGHT
		if first==0: first=direction
		elif direction!=last: changes+=1
		last=direction
	if edge&BOOST: taps+=1
	# Let a second input correct the first before commenting on it.
	if edge!=0 and delay<0.: delay=.92
	if delay>=0.:
		delay=maxf(0.,delay-dt)
		if delay<=0. and silence>0.:
			if first==0 and taps==2:
				t.games._open(t,&"knock_secret")
			elif not _speak(t,_answer()): line=&"done"
		return
	if line!=&"idle_quiet" and silence>12.5:
		if not _speak(t,&"idle_quiet"): line=&"done"

func _leave(t) -> void:
	var g=t.g
	if still>0.:
		leaving_game=t.games.phase!=t.games.CLOSED and t.games.round_no>0
		if leaving_game and line==Audio.radio_key and Audio.radio_left<=.3: returning=g.elapsed
		t.games.leave()
		if line in QUESTIONS and silence<2.1: left_on_cue=true
		if line==&"idle_quiet" and silence>2. or (line==&"idle_check" and Audio.radio_left<=.3): returning=g.elapsed
		if still>=.42:
			stopped_at=g.distance
			nudging=true
		# A nearby gate or an immediate launch has priority over a parked exchange.
		if line!=&"" and Audio.radio_key==line and Audio.radio_left>0.:
			var near_finish:bool=t.chapter>=0 and g.story.offset+t.Track.Book.FINISH-g.distance<480.
			if near_finish or leaving_game or line in [&"knock_offer",&"knock_idle"] or t._approaching_event(Audio.radio_left+.5,g.arcade.FLOW_SPEED):
				Audio.silence()
				t.quiet=.12
		line=&""
		still=0.
		silence=0.
		pending=0
	if nudging and (g.speed>36. or g.distance-stopped_at>22.):
		nudges=0
		nudging=false
	if returning<0.: return
	var age:float=g.elapsed-returning
	if age<.95: return
	returning=-1.
	var approach:float=g.arcade.FLOW_SPEED if g.arcade.mode in [&"flow",&"manual",&"gate"] else g.BASE_SPEED
	var id:=&"idle_go" if Audio.radio_key==&"idle_check" else &"idle_back"
	if g.speed<45. or t.damage_age<3.: return
	if leaving_game:
		if t.chapter in [1,3,4] or (t.chapter==0 and g.distance>5850.): return
		id=&"wait_go"
	elif Audio.radio_key not in [&"idle_quiet",&"idle_check"]: return
	if not t._approaching_event(Audio.sounds[id].get_length()+1.8,approach): t._banter(id)

func step(t,dt:float) -> void:
	var g=t.g
	if g.demo or Audio.showcase or g.phase!=g.Phase.RUNNING: return
	if t.chapter==4 and g.departed: return
	var racing:bool=t.chapter in [0,1,2,3] or g.story.link
	var close:bool=racing and g.story.offset+t.Track.Book.FINISH-g.distance<120.
	var held:=_buttons()
	var edge:=(held|pending)&~previous
	previous=held
	pending=0
	if g.throttle or g.speed>=.5 or g.pilot.air>.1 or t.damage_age<2.:
		stunts.drive(t,dt)
		pedals=0.
		if t.damage_age<2. or g.pilot.air>.1:
			mic.reset()
		elif t.chapter>=0:
			mic.step(t,dt,held,edge,true)
		_leave(t)
		if g.speed>1.:
			brake_lead=close and g.braking and g.traffic.rank==1 and t.damage_age>3.
		if gifted and (g.traffic.rank==1 or t.damage_age<2.): gifted=false
		return
	if still==0.:
		stunts.departure=&""
		rank_at_stop=g.traffic.rank
		if nudging and g.distance-stopped_at>=.4: nudges+=1
		nudging=false
		returning=-1.
	still+=dt
	pedals=pedals+dt if g.braking and Input.is_action_pressed("gas") else 0.
	if racing and g.departed:
		if still>3. and rank_at_stop<6 and g.traffic.rank==6: lost_field=true
		if close and brake_lead and still>1. and g.traffic.rank==2: gifted=true
	# Give the recording, the bluff and the deliberate pass their own silence.
	if t.bluff!=t.NONE and t.chosen==t.NONE and g.braking: return
	if t.chapter==3 and g.distance<33300. and (t.yield_time>0. or t.let_yan_by): return
	if Audio.radio_key in [&"take_one",&"take_two",&"take_brake",&"take_mute",&"take_stop"] and still<24.: return
	var available:bool=Audio.voice_enabled and not close and not (held&GAS) and t.games.phase==t.games.CLOSED and mic.state==mic.QUIET
	if not available and stunts.busy(): stunts.reset()
	if Audio.radio_key==&"bean_list" and still<24.:
		if available: stunts.step(t,dt,held,edge)
		return
	if line!=&"" and Audio.radio_key!=line: line=&"done"
	if Audio.radio_left>0. or t.quiet>0.: silence=0.
	else: silence+=dt
	if available and stunts.busy():
		mic.away=0.
		stunts.step(t,dt,held,edge)
		return
	var playing:=false
	if not close and line not in [&"idle_check",&"idle_reverse"]:
		playing=t.games.step(t,dt,held&~GAS,edge&~GAS)
	if t.games.phase!=t.games.CLOSED or (racing and g.story.offset+t.Track.Book.FINISH-g.distance<480.):
		mic.reset()
	elif t.chapter>=0 and mic.step(t,dt,held,edge,false): return
	if playing: return
	if line in [&"idle_check",&"idle_reverse",&"idle_quiet"]:
		_listen(t,dt,held&~GAS,edge&~GAS)
		return
	if available and stunts.step(t,dt,held,edge): return
	if silence==0.: return
	if line==&"idle_pedals":
		if g.braking and not Input.is_action_pressed("gas") and silence>.68 and silence<6.:
			_speak(t,&"idle_wrong_pedal")
		return
	if line in QUESTIONS:
		if silence>4.8 and not t.jokes.has(&"idle_check"): _speak(t,&"idle_check")
		return
	if line!=&"": return
	if pedals>2.4 and still>4. and silence>.7:
		if _speak(t,&"idle_pedals"): return
	if nudges>=2 and still>1.6 and silence>1.:
		if _speak(t,&"idle_inch"): return
	if still<6.6 or silence<3.2: return
	if close:
		_speak(t,&"idle_finish")
		return
	if t.jokes.has(&"idle_right") and not t.jokes.has(&"idle_reverse"):
		_speak(t,&"idle_reverse")
	elif left_on_cue and g.distance-stopped_at>80. and not t.jokes.has(&"idle_again"):
		_speak(t,&"idle_again")
	elif not g.departed: _speak(t,&"idle_start")
	elif racing and rank_at_stop<6 and g.traffic.rank==6: _speak(t,&"idle_pass")
	else: _speak(t,&"idle_stop")
