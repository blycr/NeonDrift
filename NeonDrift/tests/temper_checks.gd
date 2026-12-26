extends Node

var mode: String
@onready var g = get_parent()
@onready var t = g.tower
var failures:= 0
const DT:= 1. / 60.
const L:= &"left_bank"
const R:= &"right_bank"
const X:= &"thrust"
const S:= &"brake"
const W:= &"gas"
var ticks:= 0
var baseline:= []
var started:= false

func _ready() -> void:
	set_physics_process(false)
	call_deferred("_begin")

func _begin() -> void:
	if mode in ["temper_demo", "blink_demo", "walkout_demo"]:
		process_physics_priority = -20
		_start()
		set_physics_process(true)
		return
	g.set_physics_process(false)
	_tests()
	print("TEMPER CHECKS failures=", failures)
	get_tree().quit(int(failures > 0))

func _check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1

func _clear() -> void:
	for key in [L, R, X, S, W]: Input.action_release(key)

func _start() -> void:
	_clear()
	g.begin_story(0, false, 0., 431)
	g._launch()
	ticks = 0

func _snapshot() -> Array:
	return [g.distance, g.elapsed, g.arcade.energy, g.arcade.shields, g.arcade.hits, g.arcade.score, g.traffic.rank, g.traffic.race_clock]

func _wiggle(frame: int) -> void:
	Input.action_release(L)
	Input.action_release(R)
	if frame % 12 < 10: Input.action_press(L if (frame % 24) < 12 else R)

func _physics_process(_dt: float) -> void:
	ticks += 1
	if mode == "walkout_demo":
		_walk_demo()
		return
	var m = t.temper
	if not started:
		if ticks >= 64: _wiggle(ticks - 64)
		if m.active:
			started = true
			baseline = _snapshot()
			print("TAKEOVER frame=", ticks, " t=", g.elapsed)
			_clear()
	elif m.active:
		if ticks % 15 == 0: print("SLIDE ", m.time, " x=", g.pilot.lateral, " spin=", m.rotation, " hits=", m.contacts)
	elif mode == "blink_demo":
		_blink_drive()
	elif m.returned > 2.2 or m.returned < 0.:
		_check(m.contacts >= 2 and t.heard.has(&"mad_quiet"), "real rail contacts and released controls")
		_check(g.distance == baseline[0] and g.arcade.shields == baseline[3], "safe stationary handoff")
		_clear()
		print("TEMPER TAKE failures=", failures, " ticks=", ticks)
		set_physics_process(false)
		if failures: get_tree().quit(1)
		else: Audio.finish_capture()
		return
	if ticks >= (4000 if mode == "blink_demo" else 2700):
		print("FAIL no takeover ", m.warning, " flips=", m.reversals, " actor=", t.parked.stunts.current, " room=", m._room(t))
		get_tree().quit(1)



var departure:= -1
var fired:= false
var caught:= -1
func _nitro() -> void:
	for push in [true, false]:
		var key:= InputEventKey.new()
		key.physical_keycode = KEY_SPACE
		key.pressed = push
		key.set_meta("replay", true)
		Input.parse_input_event(key)
		Input.flush_buffered_events()

func _blink_drive() -> void:
	if not t.heard.has(&"mad_again"):
		if t.temper.returned > 2.1: _wiggle(ticks)
		return
	if departure < 0:
		_clear()
		if Audio.radio_left > 0.: return
		departure = ticks + 17
	if ticks < departure: return
	Input.action_press(W)
	_steer()
	if not fired and g.arcade.energy >= 8.:
		print("BURST at ", g.distance, " fuel=", g.arcade.energy, " t=", g.elapsed, " source=", Audio.radio_key)
		_nitro()
		fired = true
	if caught < 0 and t.heard.has(&"mad_hear") and Audio.radio_left <= 0.: caught = ticks
	if caught >= 0 and ticks - caught > 103:
		_clear()
		_check(t.heard.has(&"ride_glow") and t.heard.has(&"last_race"), "live blue trail instruction and the plot resumes")
		_check(g.arcade.boost_seconds > 0. and fired and not t.temper.active, "earned charge and launched under player control")
		print("BLINK TAKE failures=", failures, " ticks=", ticks)
		set_physics_process(false)
		if failures: get_tree().quit(1)
		else: Audio.finish_capture()

func _tick(n:= 1) -> void:
	for i in n:
		Audio._physics_process(DT)
		g._physics_process(DT)

func _tests() -> void:
	_start()
	for i in 2100:
		_wiggle(i)
		_tick()
		if t.temper.active: break
	_clear()
	_check(t.temper.active, "real takeover")
	if not t.temper.active:
		print("WHY ", t.temper.warning, " flips=", t.temper.reversals, " actor=", t.parked.stunts.current, " room=", t.temper._room(t), " idle=", t.parked.line)
		return
	var before:= _snapshot()
	_tick(630)
	_check(before == _snapshot(), "no race penalty")
	_check(t.temper.contacts == 2, "two visible rail impacts")
	_tick(46)
	_check(not t.temper.active and t.heard.has(&"mad_quiet"), "returns to idle")
	_check(not t.heard.has(&"mad_secret"), "no secret without the first half")
	_limits()
	_blink_cases()
	_walkout()



func _after_spin(seed_id:= 431, express:= false) -> void:
	_clear()
	if express: g.begin_express(0, false)
	else:
		g.begin_story(0, false, g.Track.Dusk.LIP - 155. if seed_id == 432 else g.Book.FIRST_CURRENT - 600., seed_id)

	_tick(275)
	if express:
		_tick(420)
		_check(g.distance == 0. and not t.heard.has(&"link_grid"), "no express ramp call while parked")
	t.jokes[&"mad_mine"] = true
	t.temper.returned = 2.5
	t.temper.reversals = 6
	t.temper.since = 0.
	_tick()
	if not t.heard.has(&"mad_again"): print("WHY_AGAIN radio=", Audio.radio_key, " left=", Audio.radio_left, " quiet=", t.quiet, " room=", t.temper._room(t), " dmg=", t.damage_age, " audible=", t.trip.audible(), " phase=", g.phase, " stunts=", t.parked.stunts.busy(), " mic=", t.parked.mic.state, " games=", t.games.phase, " choice=", t.choices.pending, " counting=", t.counting, " ev=", g.events.active, " s=", g.distance, " air=", g.pilot.air)
	_check(t.heard.has(&"mad_again"), "one closing remark after the handoff")
	_tick(153)

func _blink_cases() -> void:
	_after_spin(432)
	Input.action_press(W)
	Input.action_press(X)
	_moving(6)
	Input.action_release(X)
	_moving(544)
	_check(t.heard.has(&"drop_l") or t.heard.has(&"drop_r"), "the carrier actually announced its side")
	_check(t.heard.has(&"mad_peek") and not t.heard.has(&"mad_hear"), "an airdrop never gets the blue line joke")
	_after_spin()
	Input.action_press(X)
	_tick(60)
	_clear()
	Input.action_press(W)
	_moving(566)
	_check(not t.heard.has(&"mad_hear") and t.heard.has(&"ride_glow"), "revving without moving is not a launch")
	_after_spin()
	Input.action_press(W)
	_moving(565)
	_check(not t.heard.has(&"mad_hear") and t.heard.has(&"ride_glow"), "ordinary departure keeps the normal instruction")
	_after_spin()
	_tick(311)
	Input.action_press(W)
	_nitro()
	_moving(565)
	_check(not t.heard.has(&"mad_hear") and t.temper.eyes_until < 0., "no delayed callback once the exchange is over")
	_after_spin()
	Input.action_press(W)
	_nitro()
	_moving(285)
	_check(t.temper.slip == &"ride_glow", "the cover waits until the actual warning")
	t.say(&"last", true)
	_moving(240)
	_check(not t.heard.has(&"mad_hear"), "a replacement call cancels the joke")
	_after_spin(431, true)
	Input.action_press(W)
	_nitro()
	_moving(391)
	_check(t.heard.has(&"mad_curve_r") and not t.heard.has(&"mad_curve_l"), "the first express bend turns right")
	_check(t.heard.has(&"mad_memory"), "a bend gets its own excuse")
	for frame in 300:
		if t.heard.has(&"link_grid") and t.quiet <= 0. and Audio.radio_left <= 0.: break
		_moving(1)
	_check(t.heard.has(&"link_grid") and t.quiet <= 0. and Audio.radio_left <= 0., "ramp call finishes on the approach after the handoff")
	_clear()

func _provoke() -> bool:
	for i in 2140:
		_wiggle(i)
		_tick()
		if t.heard.has(&"mad_warn"): break
	_clear()
	_check(t.heard.has(&"mad_warn") and not t.temper.active, "warning before touching controls")
	return t.heard.has(&"mad_warn")

func _steer() -> void:
	var axis: float = g._story_line()
	Input.action_release(L)
	Input.action_release(R)
	if absf(axis) > .001: Input.action_press(L if axis < 0. else R, absf(axis))

func _moving(n: int) -> void:
	for i in n:
		_steer()
		_tick()

func _trip() -> void:
	_start()
	t.plan = -1
	t.chosen = 1
	t.clean = true
	t.complete()
	g.story.enter(1)
	t.begin(g)
	t.passed_ramp = true
	t.complete()
	g.story.enter(2)
	t.begin(g)
	t.heard[&"count_before"] = true
	t.complete()
	g.story.enter(2, true)
	g.start_run()
	_check(t.memory.get("ignored", 0) == 3, "the fork, missed ramp and countdown carry into the expressway")
	Input.action_press(W)
	for i in 3900:
		_steer()
		_tick()
		if t.heard.has(&"mad_dare") and Audio.radio_left <= 0.: break
	_check(t.temper.warning == &"mad_dare" and Audio.radio_left <= 0. and not t.temper.active, "moving last chance after three orders")

func _limits() -> void:
	_start()
	for i in 197:
		_wiggle(i)
		_tick()
	_clear()
	_tick(250)
	_check(not t.heard.has(&"mad_warn") and not t.temper.active, "brief wiggle only plays the existing conversation")
	_start()
	if _provoke():
		_tick(540)
		_check(t.heard.has(&"mad_cool") and not t.temper.active, "stop after the warning")
		for i in 1150:
			_wiggle(i)
			_tick()
			if t.temper.active: break
		_clear()
		_check(t.heard.has(&"mad_last") and t.temper.active, "renewed provocation after backing off")
		if t.temper.active:
			_tick(360)
			var frozen: float = t.temper.time
			g.pause_run()
			_tick(150)
			g.resume_run()
			_check(t.temper.time == frozen, "pause really freezes her spin")
			Input.action_press(S)
			_tick()
			_check(not t.temper.active and g.braking and t.temper.recover > 0., "brake on the very next physics tick")
			_clear()
			_tick(42)
			_check(t.heard.has(&"mad_brake") and t.temper.recover == 0., "brake releases the camera and voice")
			g.start_run()
			g._launch()
			for i in 380:
				_wiggle(i)
				_tick()
			_check(not t.temper.active and not t.heard.has(&"mad_mine") and t.jokes.has(&"mad_mine"), "no second takeover on retry")
	_start()
	Audio.voice_enabled = false
	for i in 430:
		_wiggle(i)
		_tick()
	_clear()
	Audio.voice_enabled = true
	_check(not t.heard.has(&"mad_warn") and not t.temper.active, "never take over without an audible warning")
	_start()
	t.memory.ignored = 2
	_tick(120)
	_check(not t.heard.has(&"mad_dare") and not t.temper.active, "route history alone cannot take the controls")
	g.begin_story(4)
	for i in 440:
		_wiggle(i)
		_tick()
	_clear()
	_check(not t.heard.has(&"mad_warn") and not t.temper.active, "boss encounter stays playable")
	_trip()
	Input.action_press(X)
	_moving(6)
	Input.action_release(X)
	_moving(334)
	_check(not t.temper.active and not t.heard.has(&"mad_mine"), "one bump on boost is forgiven")
	_trip()
	Input.action_press(X)
	_moving(7)
	Input.action_release(X)
	_moving(20)
	Input.action_press(X)
	for i in 245:
		_moving(1)
		if t.temper.active: break
	_clear()
	_check(t.temper.active, "two fresh boost presses after the request")
	if t.temper.active:
		var before:= _snapshot()
		_tick(280)
		_check(not t.temper.boost, "previous boost press is not a new answer")
		Input.action_press(X)
		_tick(132)
		_clear()
		_check(t.heard.has(&"mad_more") and before == _snapshot(), "boost gets its own reply without costing fuel or places")
		_tick(230)
		_check(not t.temper.active, "road control returned")
	_start()
	t.jokes[&"open_keys"] = true
	if _provoke():
		for i in 430:
			_wiggle(i)
			_tick()
			if t.temper.active: break
		_clear()
		Input.action_press(R)
		_tick(490)
		_clear()
		_check(t.heard.has(&"mad_grab"), "trying to grab it back")
		_tick(321)
		_check(t.heard.has(&"mad_secret"), "only a driver who caught the earlier denial gets the callback")
		_tick(160)
		for i in 136:
			_wiggle(i)
			_tick()
		_check(t.heard.has(&"mad_again") and not t.temper.active, "keeps teasing after handoff")
	_clear()

func _walkout() -> void:
	_start()
	_tick(120)
	var tries: int = g.profile.voice_tries
	t.jokes[&"mad_mine"] = true
	t.temper.returned = -1.
	for i in 60:
		_wiggle(i)
		_tick()
	_clear()
	_tick(30)
	_check(not t.heard.has(&"mad_quit"), "weaving while parked stays the rocking game")
	Input.action_press(W)
	_moving(600)
	for i in 3000:
		_wiggle(i)
		_tick()
		if t.heard.has(&"mad_quit"): break
	if not t.heard.has(&"mad_quit"): print("WHY_QUIT speed=", g.speed, " flips=", t.temper.reversals, " room=", t.temper._room(t), " radio=", Audio.radio_key)
	_clear()
	_check(t.heard.has(&"mad_quit") and g.phase == g.Phase.RUNNING, "more weaving after the takeover: she gives up on the radio")
	for i in 400:
		_tick()
		if g.phase == g.Phase.PAUSED: break
	_check(g.phase == g.Phase.PAUSED and Audio.radio_left <= 0., "pauses the run once the line is finished")
	var pages:= {}
	for i in 400:
		pages[g.ui.page] = true
		_tick()
		if g.phase == g.Phase.RUNNING: break
	_check(pages.has(&"settings") and pages.has(&"pause"), "walks through pause and settings")
	_check(g.phase == g.Phase.RUNNING and g.ui.page == &"", "drives you back to the road")
	_check(not g.profile.settings.voice and not Audio.voice_enabled, "her voice is switched off")
	_check(g.profile.voice_tries == tries and g.ui.banter.restore_in == 0., "no dial argument with herself")
	var spoke:= false
	for i in 600:
		_steer()
		_tick()
		if Audio.radio.playing or Audio.radio_active(): spoke = true
	_check(not spoke, "silent afterwards")
	g.pause_run()
	g.ui.open(&"settings", g.ui.VOICE_ROW)
	g.ui._change(1)
	var back:= false
	for i in 120:
		_tick()
		if Audio.menu_key == &"mad_back": back = true
	_check(g.profile.settings.voice and back, "turning her back on gets the sulk reply")
	_check(not g.ui.banter.sulking, "sulk reply only once")
	g.ui.open(&"pause", 2)
	g.resume_run()
	_clear()

var walk_phase:= 0
var walk_mark:= 0
func _walk_demo() -> void:
	if ticks == 1:
		t.jokes[&"mad_mine"] = true
		t.temper.returned = -1.
	match walk_phase:
		0:
			if ticks < 90: return
			Input.action_press(W)
			_steer()
			if g.speed > 120. and ticks > 420:
				walk_phase = 1
				walk_mark = ticks
		1:
			Input.action_press(W)
			_wiggle(ticks - walk_mark)
			if t.heard.has(&"mad_quit"):
				Input.action_release(L)
				Input.action_release(R)
				walk_phase = 2
		2:
			if g.phase != g.Phase.RUNNING: walk_phase = 3
			else: _steer()
		3:
			if g.phase == g.Phase.RUNNING and g.ui.banter.walkout < 0.:
				walk_phase = 4
				walk_mark = ticks
		4:
			_steer()
			if ticks - walk_mark > 240:
				_clear()
				print("WALKOUT TAKE voice=", g.profile.settings.voice)
				set_physics_process(false)
				g.set_physics_process(false)
				Audio.finish_capture()
	if ticks > 5000:
		print("FAIL walkout demo stuck phase=", walk_phase)
		get_tree().quit(1)
