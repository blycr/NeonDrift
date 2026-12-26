extends RefCounted

const MINE:= &"mad_mine"
const QUIT:= &"mad_quit"
const WINDOW:= 5.
const END:= 10.6
var warning: StringName
var remaining:= 0.
var last:= 0
var since:= 10.
var reversals:= 0
var pokes:= 0
var down:= false
var held:= 0.
var pending:= -1.
var cool:= 0.
var active:= false
var time:= 0.
var entry_speed:= 0.
var origin:= 0.
var forward:= 0.
var rotation:= 0.
var impact:= -1.
var contacts:= 0
var struggle:= 0.
var hands_off:= 0.
var reacted:= false
var boost:= false
var brake:= false
var returned:= -1.
var apology:= false
var recover:= 0.
var return_pull:= 0.
var eyes_until:= -1.
var burst_at:= -1.
var launch_ok:= false
var slip: StringName
var quitting:= false

func _reset_stick() -> void:
	last = 0
	since = 10.
	reversals = 0


func _stick(dt: float) -> void:
	since += dt
	if since > .46: _reset_stick()
	var axis:= Input.get_axis("left_bank", "right_bank")
	if absf(axis) < .8: return
	var side:= 1 if axis > 0. else -1
	if side == last: return
	if last != 0: reversals += 1
	last = side
	since = 0.

func _room(t) -> bool:
	var g = t.g
	if t.quiet > 0. or Audio.radio_left > 0. or Audio.menu_left > 0. or t.damage_age < 2.: return false
	if g.braking or g.arcade.destroyed or g.arcade.shields < 1 or g.arcade.stop > 0.: return false
	if t.parked.stunts.busy() or t.parked.mic.state != t.parked.mic.QUIET or t.games.phase != t.games.CLOSED: return false
	if t.choices.pending != &"" or t.counting or g.events.active != null: return false
	if g.pilot.air > 0. or g.pilot.rise != 0. or g.pilot.deck > 0. or g.pilot.dash > 0. or g.pilot.slide > 0.: return false
	var s: float = g.distance
	if s - g.story.offset > g.Book.FINISH - 1400. or g.road.course.half_width(s) < 11.: return false
	if g.road.course.split(s) or g.road.course.overhead(s) or g.road.course.interchange(s) > 0.: return false
	if t.chapter == 1:
		for gap in g.road.GAPS:
			if absf(gap - s) < 340.: return false
	if t._approaching_event(2.5) or g.hud.jump_window() < 2.5: return false
	for e in g.traffic.actors:
		if e.active and e.live and absf(e.s - s) < 24.: return false
	return true

func _warn(t, id: StringName) -> void:
	if t.jokes.has(id) or not _room(t) or not t._banter(id): return
	warning = id
	remaining = WINDOW
	pokes = 0
	down = Input.is_action_pressed("thrust")
	held = 0.
	_reset_stick()



func nitro(g) -> void:

	if warning == &"mad_dare" and Audio.radio_key == warning and Audio.radio_left <= 1.25 and remaining > 0.:
		pokes += 1
		down = true
	if eyes_until < g.elapsed or burst_at >= 0. or Audio.radio_key != &"mad_again" or Audio.radio_left > .28: return
	burst_at = g.elapsed
	launch_ok = g.speed < 18.
	eyes_until = burst_at + 6.5

func _bend(t) -> StringName:
	var g = t.g
	if g.speed < 65. or not _room(t) or t._approaching_event(6., 130.): return &""
	var look: float = maxf(g.speed, 100.)
	var course = g.road.course
	var turn:= 0.
	for lead in [1., 1.35, 1.7]:
		var at: float = g.distance + lead * look
		if course.split(at): return &""
		turn += course.curvature(at)
	if absf(turn) < g.Track.MAX_CURVATURE * .85: return &""
	return &"mad_curve_l" if turn < 0. else &"mad_curve_r"



func eyes(t) -> void:
	if eyes_until < 0.: return
	var g = t.g
	if g.demo or not t.trip.audible() or g.profile.settings.master == 0 or t.damage_age < 1.5 or g.braking or g.arcade.destroyed:
		eyes_until = -1.
		return
	if slip != &"":
		if Audio.radio_key != slip or g.speed < 10.:
			eyes_until = -1.
			return
		if t.quiet > 0. or Audio.radio_left > 0.: return
		eyes_until = -1.
		var line:= &"mad_memory"
		if slip == &"ride_glow": line = &"mad_hear"
		elif slip in [&"drop_l", &"drop_r"]: line = &"mad_peek"
		var span: float = Audio.sounds[line].get_length() + .6
		if not t._approaching_event(span) and g.hud.jump_window() > span: t._banter(line)
		return
	if g.elapsed > eyes_until:
		eyes_until = -1.
		return
	var thrust:= Input.is_action_pressed("thrust")
	if thrust and not down: nitro(g)
	down = thrust
	if burst_at < 0.: return
	var age: float = g.elapsed - burst_at
	if g.arcade.mode == &"manual": launch_ok = true
	if age < .48: return
	if not launch_ok or g.speed < 23.:
		eyes_until = -1.
		return
	var id:= Audio.radio_key
	if id == &"mad_again":
		id = _bend(t)
		if id == &"" or not t._banter(id): return
	elif id not in [&"ride_glow", &"drop_l", &"drop_r", &"lift_l", &"lift_r", &"pulse_l", &"pulse_r", &"cargo_ship", &"fall_dive", &"relay_mid", &"pack_draft"]:
		eyes_until = -1.
		return
	slip = id
	t.quiet = maxf(t.quiet, Audio.radio_left + .72)

func watch(t, dt: float) -> void:
	var g = t.g
	if g.demo or Audio.showcase or g.phase != g.Phase.RUNNING: return
	if not t.trip.audible() or g.profile.settings.master == 0 or t.damage_age < 1.5:
		warning = &""
		pending = -1.
		_reset_stick()
		return
	if t.jokes.has(MINE):
		if returned < 0.:
			_sulk(t, dt)
			return
		returned += dt
		if brake and returned > .4 and returned < 1.25 and Audio.radio_left <= 0. and not t._approaching_event(2.2):
			if t._banter(&"mad_brake"): brake = false
		if returned > 19.: returned = -1.
		elif returned > 2.4:
			_stick(dt)
			if apology and _room(t) and t._banter(&"mad_secret"): apology = false
			elif reversals >= 6 and _room(t) and t._banter(&"mad_again"):
				returned = -1.
				eyes_until = g.elapsed + Audio.radio_left + 5.
				down = Input.is_action_pressed("thrust")
		return
	if pending >= 0.:
		pending += dt
		if pending > 3. or g.braking:
			pending = -1.
			return
		if pending > .68 and _room(t) and t._banter(MINE):
			active = true
			origin = g.pilot.lateral
			entry_speed = g.speed
			down = Input.is_action_pressed("thrust")
			g.queued_side = 0.
			g.tap_time = -1.
			g.pilot.reset_idle()
			g.pilot.cancel_bank()
			g.pilot.velocity = 0.
			pending = -1.
		return
	if warning != &"":

		if Audio.radio_key != warning or g.braking:
			warning = &""
			_reset_stick()
			return
		var thrust:= Input.is_action_pressed("thrust")
		if Audio.radio_left > 0.:
			if thrust and not down and warning == &"mad_dare" and Audio.radio_left <= 1.25: pokes += 1
			down = thrust
			return
		remaining -= dt
		_stick(dt)
		if thrust and not down: pokes += 1
		down = thrust
		held = held + dt if pokes > 0 and thrust else 0.
		var persists: bool = (pokes >= 2 or held > .75) if warning == &"mad_dare" else reversals >= 6
		if persists:
			warning = &""
			pending = 0.
			_reset_stick()
		elif remaining <= 0.:
			var once:= warning == &"mad_dare" and pokes == 1
			warning = &""
			_reset_stick()
			cool = 9.
			if _room(t): t._banter(&"answer_tap_once" if once else &"mad_cool")
		return
	if cool > 0.:
		cool -= dt
		return
	if t.games.phase != t.games.CLOSED or t.parked.mic.state != t.parked.mic.QUIET:
		_reset_stick()
		return
	_stick(dt)


	var ignored: int = t.memory.get("ignored", 0)
	if ignored >= 3 and not t.jokes.has(&"mad_dare") and g.elapsed > 7. and g.throttle and g.speed > 55. and g.distance - g.story.offset > (3900. if g.story.link else 9850.):
		_warn(t, &"mad_dare")
	elif reversals >= 18 - 3 * mini(ignored, 2):
		_warn(t, &"mad_last" if t.jokes.has(&"mad_warn") else &"mad_warn")

# After she has taken the wheel once, more weaving ends in a walkout.
func _sulk(t, dt: float) -> void:
	var g = t.g
	if quitting:
		if Audio.radio_key == QUIT and Audio.radio_left > 0.:
			t.quiet = maxf(t.quiet, Audio.radio_left + .6)
			return
		quitting = false
		g.pause_run()
		g.ui.banter.walk_out()
		return
	if t.jokes.has(QUIT) or eyes_until >= 0. or not g.departed or g.speed < 40.:
		_reset_stick()
		return
	_stick(dt)
	if reversals >= 12 and _room(t) and t._banter(QUIT):
		quitting = true
		_reset_stick()

func press(event: InputEvent) -> void:
	if event.is_action_pressed("brake"): brake = true
	if event.is_action_pressed("thrust"): boost = true

func _finish(t, cut: bool) -> void:
	var g = t.g
	active = false
	returned = 0.
	apology = t.jokes.has(&"open_keys")
	_reset_stick()
	g.speed = entry_speed
	if cut:
		brake = true
		recover = .38
		return_pull = smoothstep(.25, 1.92, time) * (1. - smoothstep(9.25, END, time))
		rotation = wrapf(rotation, -PI, PI)
	g.pilot.velocity = 0.
	g.pilot.lateral_load = 0.
	g.pilot.rail_contact = 0.
	g.pilot.rail_lock = 0.
	g.traffic.prev_x = g.pilot.lateral
	g.queued_side = 0.
	g.tap_time = -1.
	Audio.idle_burn = 0.
	Audio.idle_load = 0.
	if cut and Audio.voice_enabled:
		Audio.silence()
		t.quiet = .37



func settle(g, dt: float) -> void:
	recover = maxf(0., recover - dt)
	var ease:= smoothstep(0., .38, recover)
	var back: Vector3 = g.road.center.basis.z
	g.pilot.basis *= Basis(Vector3.UP, rotation * ease)
	g.pilot.position -= back * forward * ease
	g.camera.position += back * (1.35 * return_pull - forward) * ease + g.road.center.basis.y * (1.75 * return_pull * ease)
	g.camera.rotate_object_local(Vector3.RIGHT, -.081 * return_pull * ease)

func _talk(t) -> void:
	if Audio.radio_left > 0. or t.quiet > 0.: return
	if time < 3.9 and not t.jokes.has(&"mad_left"):
		t._banter(&"mad_left")
	elif impact >= 0. and time - impact > .23 and not t.jokes.has(&"mad_hit"):
		t._banter(&"mad_hit")
	elif not reacted and time > 5.36 and time < 7.7:
		if boost: t._banter(&"mad_more")
		elif struggle > .65: t._banter(&"mad_grab")
		elif hands_off > 1.3: t._banter(&"mad_quiet")
		elif impact >= 0.: t._banter(&"mad_blame")
		reacted = true
	elif time > 8.74:
		t._banter(&"mad_give")



func drive(g, dt: float) -> bool:
	var t = g.tower
	if brake or g.braking or not t.trip.audible() or g.profile.settings.master == 0:
		_finish(t, true)
		return false
	time += dt
	t.quiet = maxf(0., t.quiet - dt)
	var p = g.pilot
	var axis:= Input.get_axis("left_bank", "right_bank")
	if time > 1.95 and absf(axis) > .5: struggle += dt
	var thrust:= Input.is_action_pressed("thrust")
	boost = boost or (thrust and not down)
	down = thrust
	var released: bool = absf(axis) < .12 and not thrust and not g.throttle
	hands_off = hands_off + dt if released else 0.
	var at: float = g.distance
	var road = g.road
	var limit: float = road.course.half_width(at) - g.Track.HULL_MARGIN
	var circle:= smoothstep(5.65, 9.33, time)
	var phase:= circle * TAU * 2.
	var radius:= minf(5.5, limit * .55)
	var target:= origin * (1. - smoothstep(.25, 1.82, time))
	if time >= 5.68:
		target = lerpf(radius * cos(phase), origin, smoothstep(9.15, 10.27, time))
	elif contacts >= 2: target = radius
	elif contacts == 1: target = limit + 4.
	elif time > 3.06: target = -limit - 4.
	var before: float = p.velocity
	var drive_rate:= limit / .88 if contacts == 0 else 24.
	var pace:= clampf((target - p.lateral) * 6.8, -drive_rate, drive_rate)
	p.velocity = move_toward(p.velocity, pace, dt * 109.)
	p.lateral_load = lerpf(p.lateral_load, clampf((p.velocity - before) / (dt * 125.), -1., 1.), 1. - exp(-15. * dt))
	p.lateral += p.velocity * dt
	p.settle(dt)
	if absf(p.lateral) >= limit:
		var side: float = signf(p.lateral)
		p.lateral = side * (limit - .08)
		if contacts < 2 and side == (-1. if contacts == 0 else 1.) and side * p.velocity > 3.:
			contacts += 1
			if impact < 0.: impact = time
			p.strike(-side, .84)
			p.rail_lock = .88
			Audio.play_once(&"scrape")
		else: p.velocity = 0.
	var old:= forward
	var lunge:= smoothstep(1.83, 3.94, time) - smoothstep(4.15, 5.75, time)
	forward = 5.2 * lunge + radius * .8 * sin(phase)
	var speed:= Vector2(p.velocity, (forward - old) / dt).length()
	var burn:= smoothstep(1.55, 2.4, time) * (1. - smoothstep(9.55, 10.4, time))
	if boost: burn *= 1.22
	g.speed = lerpf(entry_speed, speed, smoothstep(0., 1.2, time) * (1. - smoothstep(9.54, END, time)))
	Audio.idle_burn = burn * .7
	Audio.idle_load = burn
	rotation = phase
	var pose: Transform3D = road.course.frame(at + forward, p.lateral)
	var centre: Transform3D = road.course.frame(at)
	p.transform = Transform3D(pose.basis * Basis(Vector3.UP, rotation), pose.origin - centre.origin)
	p.animate(g.world_time, dt, g._ratio(), burn, 0., burn * .88)
	road.advance(at, g.world_time, p.lateral, p.power)
	var c = g.camera
	var pull:= smoothstep(.25, 1.92, time) * (1. - smoothstep(9.25, END, time))
	c.height = 1.75 * pull
	c.punch = p.kick * .58 * c.shake_strength
	c.update_speed(g.speed, dt, false, false, false)
	c.follow(road.course, at, p.lateral, p.velocity, g._ratio(), dt, -1., burn * .55)
	c.position += centre.basis.z * (pull * 1.35 - forward)
	c.rotate_object_local(Vector3.RIGHT, -.081 * pull)
	Audio.dynamics(g.speed, burn * .6, dt)
	_talk(t)
	if time >= END:
		_finish(t, false)
	return true
