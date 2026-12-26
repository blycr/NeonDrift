extends RefCounted
## A live mic on a parked boat. Only the current stop owns a pending reply.
## The tower remembers takes actually sent on this trip, including on retries.
const L:=1
const R:=2
const X:=4
const S:=8
const GAS:=16
enum {QUIET, TALKING, REACTING, LISTENING}
# Seconds without controls, then each take and its gap after the previous clip.
# Her feelings for the driver stay unspoken until the sunrise.
const SCENES:=[
	[135.,[&"open_name",&"open_gone",&"open_gruff",&"open_polite",&"open_parking"],[0.,4.1,2.3,1.6,.52]],
	[224.,[&"open_swap",&"open_swap_two",&"open_turn",&"open_scold"],[0.,1.6,1.2,.78]],
	[588.,[&"open_song",&"open_choice"],[0.,3.5]],
	[741.,[&"open_spy",&"open_promise",&"open_safe",&"open_end"],[0.,1.8,9.4,4.5]]
]
const REVEAL:={&"open_turn":1.37}
var state:=QUIET
var away:=0.
var scene:=0
var index:=0
var current:StringName
var prior:StringName
var reply:StringName
var gap:=0.
var delay:=0.
var cut:=-1.
var invitation:Dictionary={}

func reset() -> void:
	state=QUIET
	away=0.
	current=&""
	cut=-1.

func _ready_scene(t) -> int:
	for i in SCENES.size():
		var part:Array=SCENES[i]
		if away<part[0]: break
		if t.jokes.has(part[1][0]): continue
		# Only confess she owes a drink if she really offered to pay.
		return i
	return -1

func _play(t,id:StringName) -> bool:
	if not t._banter(id): return false
	if t.parked.still>0.: t.parked.line=id
	prior=current
	current=id
	gap=0.
	if REVEAL.has(id): Audio.radio_text=Audio.TOWER[id].get_slice("……",0)+"……"
	return true

func _next(t) -> void:
	var takes:Array=SCENES[scene][1]
	var i:=index+1
	if i<takes.size() and takes[i]==&"open_gruff" and not t.heard.has(&"idle_start"): i+=1
	if i==takes.size():
		if gap>11.: state=QUIET
		return
	if gap<SCENES[scene][2][i] or t.quiet>0.: return
	if _play(t,takes[i]): index=i
	else: reset()

# Use the words that had reached the speaker when input arrived. The driver
# cannot answer "right" from the caption while Lan is still saying "left".
func _cover(edge:int,age:float,go:bool) -> StringName:
	var id:=prior if age<.37 and prior!=&"" else current
	var side:=edge&3
	match id:
		&"open_name",&"open_gone": return &"open_startle"
		&"open_gruff": return &"open_soft" if age>1.5 or id==prior else &"open_startle"
		&"open_polite": return &"open_roll" if go else &"open_practice"
		&"open_parking": return &"open_roll" if go else &"open_sir"
		&"open_swap",&"open_swap_two",&"open_turn",&"open_scold":
			if go: return &"open_drive"
			if edge&S: return &"open_keys"
			if id==&"open_scold" or (id==&"open_turn" and (age>.88 or id==prior)):
				if side==L: return &"open_turn_l"
				if side==R and (id==&"open_scold" or age>2. or id==prior): return &"open_turn_r"
			return &"open_swap_caught"
		&"open_song",&"open_choice": return &"open_go" if go else &"open_real"
		&"open_promise",&"open_safe":
			if age>1.4 or id!=&"open_promise" or id==prior:
				if side==L: return &"open_hide"
				if side==R: return &"open_since"
		&"open_end": return &"open_tape"
	return &"open_bolt" if go else &"open_return"

func _queue(id:StringName,seconds:float) -> void:
	reply=id
	delay=seconds
	state=REACTING
	cut=.18 if Audio.radio_left>.18 else -1.

func _follow(t,edge:int,go:bool) -> void:
	if go:
		reset()
		return
	# The test is real: a third change gets a protest, then she sneaks back.
	var side:=edge&3
	match current:
		&"open_practice":
			if side: _queue(&"open_teacher",.95)
		&"open_real":
			if gap>=1.35: _queue(&"open_yes_rule",.1)
		&"open_yes_rule":
			if edge&X:
				# Keep the moment the player pressed, before the radio reaction delay.
				invitation=t.g.encore.snapshot()
				_queue(&"open_yes",1.18)
			elif side: _queue(&"open_no",.97)
		&"open_no":
			# A boost press after her complaint is still a yes.
			if edge&X:
				invitation=t.g.encore.snapshot()
				_queue(&"open_yes",1.18)
		&"open_since":
			if gap>=.84: _queue(&"open_oops",.1)
		_: state=QUIET
	if gap>12. and state==LISTENING: state=QUIET

func _answer(t,dt:float,driving:bool) -> void:
	if cut>=0.:
		cut-=dt
		if cut<=0.:
			cut=-1.
			if Audio.radio_left>0.:
				Audio.silence()
				t.quiet=.12
	delay-=dt
	if delay>0. or t.quiet>0. or Audio.radio_left>0.: return
	# Two quick knocks still enter the original parked game.
	if not driving and t.games.taps>=2: return
	if driving:
		var duration:float=Audio.sounds[reply].get_length()
		var approach:float=t.g.arcade.FLOW_SPEED if t.g.arcade.mode in [&"flow",&"manual",&"gate"] else t.g.BASE_SPEED
		if t.chapter==4 or t._approaching_event(duration+1.5,approach):
			reset()
			return
	if not _play(t,reply):
		reset()
		return
	if reply==&"open_yes" and not invitation.is_empty():
		t.g.profile.listening_date=invitation
		if not t.g.profile.save(): push_warning("Could not save the listening date")
	state=LISTENING

func step(t,dt:float,held:int,edge:int,driving:bool) -> bool:
	if driving or held!=0 or edge!=0: away=0.
	else: away+=dt
	if state==QUIET:
		if (edge!=0 or driving) and current!=&"" and current==Audio.radio_key and Audio.radio_left<=0.:
			# Once the moment has passed there is no reason to confess.
			if not t.jokes.has(&"open_return") and not t.jokes.has(&"open_bolt"):
				_queue(&"open_bolt" if driving else &"open_return",1.04)
				return true
		if away<SCENES[0][0] or Audio.radio_left>0. or t.quiet>0.: return false
		scene=_ready_scene(t)
		if scene<0: return false
		current=&""
		if not _play(t,SCENES[scene][1][0]): return false
		index=0
		state=TALKING
		return true
	# If a route call, a crash or another station took the channel, drop
	# this exchange. Never stop that transmission or deliver a stale excuse.
	if Audio.radio_key!=current and not (state==REACTING and Audio.radio_key==&""):
		reset()
		return false
	if state==REACTING:
		_answer(t,dt,driving)
		return true
	if Audio.radio_left<=0.: gap+=dt
	if state==LISTENING:
		# Accept an immediate answer as soon as the instruction is audible.
		var early_yes:bool=current==&"open_yes_rule" and (edge&X)!=0 and Audio.radio_left<=2.68
		if driving or early_yes or Audio.radio_left<=.22:
			_follow(t,edge,driving)
			if state==QUIET: current=&""
		return true
	var age:float=Audio.sounds[current].get_length()-Audio.radio_left
	if REVEAL.has(current) and age>=REVEAL[current]: Audio.radio_text=Audio.TOWER[current]
	if edge!=0 or driving:
		var go:=driving or (edge&GAS)!=0
		var id:=_cover(edge,age,go)
		var beat:=.94
		if id in [&"open_startle",&"open_since"]: beat=.64
		if id in [&"open_sir",&"open_real"]: beat=1.38
		if go: beat=.75
		_queue(id,maxf(beat,1.13) if edge&X else beat)
	elif Audio.radio_left<=0.: _next(t)
	return true
