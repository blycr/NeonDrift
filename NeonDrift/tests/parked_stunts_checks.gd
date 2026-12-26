extends RefCounted

var test
var g
var t
var p
const L:=&"left_bank"
const R:=&"right_bank"
const X:=&"thrust"
const GAS:=&"gas"

func _clear() -> void:
	for key in [L,R,X,GAS]: Input.action_release(key)

func _story() -> void:
	_clear()
	# A ground station. The lengthened route has the ship airborne at 5390.
	g.begin_story(0,false,5200.,431)
	p=t.parked.stunts

func _start() -> void:
	_story()

func _step(seconds:float) -> void:
	test._hold_still(roundi(seconds*60.))

func _await(key:StringName,limit:=9.) -> bool:
	for _i in roundi(limit*60.):
		if t.heard.has(key): break
		test._hold_still(1)
	var ok:bool=t.heard.has(key)
	test.check(ok,"stunt "+str(key))
	if not ok: print("STUNT ",p.current," age=",p.age," pending=",p.pending," seat=",p.seat," heard=",t.heard.keys()," game=",t.games.phase)
	return ok

func _wiggle(n:=5) -> void:
	for i in n:
		var key:=R if i%2 else L
		Input.action_press(key)
		_step(.16)
		Input.action_release(key)
		_step(.06)

func _roll() -> void:
	_wiggle()
	test.check(not t.heard.has(&"rock_slide"),"observe alternation before speaking")
	_await(&"rock_slide")
	_await(&"rock_right")
	test.check(Audio.seat.pan<-.7 and Audio.radio.bus==&"Cabin","voice slid left before asking for right")
	_step(3.8)

func _launch(id:StringName) -> void:
	Input.action_press(GAS)
	test._wait_park(71)
	var position_ok:bool=Audio.radio.bus==&"Comms"
	test.check(t.heard.has(id) and g.speed>55. and position_ok,"real departure "+str(id))
	_clear()

func _rock() -> void:
	_start()
	_wiggle(3)
	_step(1.)
	Input.action_press(L)
	Input.action_press(R)
	_step(2.)
	_clear()
	test.check(not p.busy(),"a correction or opposing keys do not trigger rocking")
	_start()
	_roll()
	Input.action_press(R)
	_step(.58)
	_clear()
	test.check(absf(Audio.seat.pan)<.17 and t.heard.has(&"rock_move"),"voice follows hand to the centre")
	_await(&"rock_ok")
	_step(6.)
	_wiggle(8)
	_step(1.2)
	test.check(not p.busy(),"one session per stop")
	# The next stop of the same free run.
	p.reset()
	_wiggle()
	_await(&"rock_again")
	_start()
	_roll()
	Input.action_press(L)
	_step(.9)
	_clear()
	_await(&"rock_wrong")
	Input.action_press(R)
	_step(.57)
	_clear()
	_await(&"rock_late")
	_start()
	_roll()
	Input.action_press(R)
	_step(1.32)
	_clear()
	_await(&"rock_over_l")
	Input.action_press(L)
	_step(1.3)
	_clear()
	_await(&"rock_pin")
	_start()
	_wiggle(6)
	_await(&"rock_left")
	_step(3.9)
	Input.action_press(L)
	_step(1.3)
	_clear()
	_await(&"rock_over_r")
	_await(&"rock_stay",12.)
	_start()
	_wiggle(6)
	_await(&"rock_left")
	_step(3.9)
	Input.action_press(L)
	_step(1.3)
	_clear()
	_await(&"rock_over_r")
	Input.action_press(R)
	_step(1.3)
	_clear()
	_await(&"rock_pin")
	_start()
	_roll()
	Input.action_press(L)
	Input.action_press(R)
	_step(.17)
	_clear()
	_await(&"rock_both")
	_step(2.1)
	Input.action_press(X)
	_step(.14)
	_clear()
	_await(&"rock_jet")
	Input.action_press(R)
	_step(1.22)
	_clear()
	_await(&"rock_seat",18.)
	_start()
	_roll()
	_launch(&"rock_run")
	_start()
	_roll()
	g.arcade.damage(&"wall",g.distance,0.,0.)
	_step(.2)
	test.check(not p.busy() and Audio.seat.pan==0. and Audio.radio.bus==&"Master","damage clears the moving voice")
	_start()
	_roll()
	g.begin_story(4)
	test.check(Audio.seat.pan==0. and Audio.radio.bus==&"Master","new stage resets spatial routing")

func _rev() -> void:
	_start()
	Input.action_press(X)
	_step(2.37)
	test.check(not p.busy() or not t.heard.has(&"rev_wait"), "a long press gets a reaction delay")
	_await(&"rev_wait")
	_await(&"rev_pass")
	_step(4.15)
	_clear()
	_await(&"rev_hum")
	_await(&"rev_who")
	_step(6.)
	g.start_run()
	p = t.parked.stunts
	Input.action_press(X)
	_await(&"rev_again")
	_start()
	Input.action_press(X)
	_await(&"rev_wait")
	_clear()
	_await(&"rev_release")
	_step(5.)
	Input.action_press(X)
	_step(.82)
	_clear()
	_await(&"rev_hum")
	_step(.69)
	Input.action_press(X)
	_step(.12)
	_clear()
	_await(&"rev_cut")
	_await(&"rev_offer")
	_step(2.5)
	Input.action_press(X)
	_await(&"rev_duet")
	_step(.8)
	_clear()
	_await(&"rev_fade")
	_start()
	Input.action_press(X)
	_await(&"rev_pass", 12.)
	_await(&"rev_air")
	_await(&"rev_nope")
	_await(&"rev_duet")
	_await(&"rev_pair")
	test.check(g.arcade.energy == 0. and not g.departed and g.distance == 5200., "duet needs no fuel or driving")
	_start()
	Input.action_press(X)
	_await(&"rev_pass", 12.)
	_step(1.7)
	_launch(&"rev_tookoff")

func _endless() -> void:
	_clear()
	g.home()
	g.start_run()
	g._launch()
	t.jokes.clear()
	# The free run teaches drifting on the first launch. Keep the channel for the stunt reply.
	for key in [&"drift_key",&"drift_pad"]: t.lessons[key]=true
	t.heard[&"free"]=true
	p=t.parked.stunts

func _commentary() -> void:
	_start()
	Input.action_press(X)
	_wiggle(8)
	_await(&"stunt_live")
	_await(&"stunt_zero")
	_step(.85)
	_launch(&"stunt_bait")
	g.start_run()
	p = t.parked.stunts
	Input.action_press(X)
	_wiggle(8)
	_await(&"stunt_again")
	_start()
	Input.action_press(X)
	_wiggle(8)
	_await(&"stunt_live")
	_step(5.4)
	_launch(&"stunt_launch")
	test.check(not t.heard.has(&"stunt_zero"), "never call zero after moving")
	_start()
	Input.action_press(X)
	_wiggle(8)
	_await(&"stunt_live")
	_clear()
	_await(&"stunt_cut")

func _integration() -> void:
	_start()
	_step(2.)
	for i in 2:
		test._space(true)
		test._space(false)
		_step(.19)
	_await(&"knock_secret")
	_wiggle(7)
	test.check(not p.busy() and t.games.phase != t.games.CLOSED, "parking game owns answers")
	_start()
	_step(2.)
	Input.action_press(X)
	g.pause_run()
	test._wait_park(360)
	g.resume_run()
	_clear()
	_step(1.)
	test.check(not p.busy(), "pause never accumulates a rev")
	_start()
	g.begin_story(0)
	g._launch()
	p = t.parked.stunts
	test._wait_park(320)
	test.check(Audio.radio_key == &"bean_list", "untouched start retains long answer")
	Input.action_press(X)
	test._wait_park(304)
	test.check(t.heard.has(&"rev_wait") and not t.heard.has(&"bean_still"), "react during the long answer at a breath")
	_clear()
	_start()
	Input.action_press(X)
	test._wait_park(196)
	test.check(t.heard.has(&"rev_wait") and g.speed == 0. and g.pilot.idle_rev > .35, "actual nozzle and narration agree")
	_clear()
	g.begin_story(4)
	g._launch()
	_wiggle()
	_await(&"rock_slide")
	Input.action_press(GAS)
	test._wait_park(3)
	test.check(not t.parked.stunts.busy() and Audio.seat.pan == 0., "boss intro restores the announcer channel")
	_clear()

func _in_cabin() -> bool:
	return Audio.radio.bus==&"Cabin" and is_equal_approx(Audio.seat.pan,Audio.PASSENGER_PAN)

func _passenger() -> void:
	# A departure from her right is an ordinary departure. She never moves seats.
	_start()
	_wiggle(6)
	_await(&"rock_left")
	_step(3.55)
	_launch(&"rock_run")
	test.check(t.say(&"gold",true) and Audio.radio.bus==&"Comms" and Audio.seat.pan==0.,"guidance stays on the radio after a right-side departure")
	_start()
	_wiggle(6)
	_await(&"rock_left")
	g.arcade.damage(&"wall",g.distance,0.,0.)
	_step(.3)
	test.check(Audio.seat.pan==0. and Audio.radio.bus==&"Master","damage clears the moving voice")

func run(owner) -> void:
	test=owner
	g=test.g
	t=g.tower
	_rock()
	_rev()
	_commentary()
	_integration()
	_passenger()
