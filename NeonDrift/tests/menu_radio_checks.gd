extends Node
## --check=menu_demo, MovieWriter at 30 fps. --check=menu_radio uses an isolated test save.
var mode: String
@onready var g = get_parent()
@onready var u = g.ui
var frame := 0
var failed := 0
var assertions := 0

func _ready() -> void:
	if mode in ["menu_demo","air_demo"]:
		Audio.cue.connect(_cue)
	else:
		g.set_physics_process(false)
		set_process(false)
		call_deferred("_test")

func _cue(id: StringName) -> void:
	if Audio.TOWER.has(id): print("MENU FILM ",frame," ",id," ",u.page," ",u.index)

func _key(code: Key) -> void:
	var k := InputEventKey.new()
	k.physical_keycode = code
	k.pressed = true
	k.set_meta("replay",true)
	g._input(k)

func _click(x: float, y: float) -> void:
	var b := InputEventMouseButton.new()
	b.button_index = MOUSE_BUTTON_LEFT
	b.position = Vector2(x,y)*u.size/u.SCREEN
	b.set_meta("replay",true)
	b.pressed = true
	g._input(b)
	b.pressed = false
	g._input(b)

var show_reply := -1
var reports := 0

func _comeback_demo() -> void:
	match frame:
		97: Input.action_press("gas")
		151: _key(KEY_ESCAPE)
		168: _click(320,639)
		194,336,505,581,820: _click(655,597)
		921,936: _key(KEY_ESCAPE)
		937: Input.action_press("gas")
	if frame<937: return
	var m = u.banter.muted
	if show_reply<0:
		if frame%45==0: print("BEHIND MIC ",frame," meters=",roundi(m.meters)," rank=",m.start_rank,"->",m.rank," hit=",m.source," gates=",m.gates," near=",m.near)
		if (m.hits>0 and m.seconds-m.last_hit>.55) or m.meters>=2100.:
			reports += 1
			show_reply = frame
			print("REPORT ",frame," meters=",roundi(m.meters)," rank=",m.start_rank,"->",m.rank," hit=",m.source," damage=",m.hits)
			_key(KEY_ESCAPE)
		return
	match frame-show_reply:
		20: _click(320,639)
		47: _click(966,597)
		210:
			if reports==1: _click(636,597)
		229,240:
			if reports==1: _key(KEY_ESCAPE)
		241:
			if reports==1:
				Input.action_press("gas")
				show_reply = -1
		258,269: _key(KEY_ESCAPE)
		270: Input.action_press("gas")
		332:
			print("MENU FILM COMPLETE ",frame," ",u.banter.played.keys()," resumed ",g.distance)
			set_process(false)
			Audio.finish_capture()

func _process(_dt: float) -> void:
	frame += 1
	if mode=="air_demo":
		_comeback_demo()
		return
	match frame:
		98: Input.action_press("gas")
		118:
			Input.action_release("gas")
			_key(KEY_ESCAPE)
		356: _key(KEY_DOWN)
		577: _key(KEY_UP)
		727,735: _key(KEY_DOWN)
		750: _key(KEY_ENTER)
		768: _key(KEY_DOWN)
		787: _click(522,417)
		929: _click(852,417)
		1050,1060: _key(KEY_DOWN)
		1266,1418,1591: _key(KEY_ENTER)
		1735: _key(KEY_ENTER)
		1842,1856: _key(KEY_ESCAPE)
		1857: Input.action_press("gas")
		1960:
			print("MENU FILM COMPLETE ",u.banter.played.keys()," resumed ",g.distance)
			set_process(false)
			Audio.finish_capture()

func _tick(seconds: float) -> void:
	for i in ceili(seconds*60.):
		Audio._physics_process(1./60.)
		u.step(1./60.)

func _expect(ok: bool, description: String) -> void:
	assertions += 1
	if not ok:
		failed += 1
		print("FAIL ",description," page=",u.page," voice=",Audio.menu_key," scene=",u.banter.scene)

func _line(id: StringName, wait: float) -> void:
	_tick(wait)
	_expect(Audio.menu_key==id and Audio.menu_left>0. and (Audio.menu_voice.playing or id==&"dial_master"),id)


func _pause(id: StringName) -> void:
	g.elapsed += 6.
	g.pause_run()
	_tick(1.)
	_expect(Audio.menu_left==0.,"short pause quiet")
	_line(id,3.)
	g.resume_run()
	_expect(Audio.menu_left==0. and not Audio.menu_voice.playing,"no menu spill")

func _test() -> void:
	g.profile = g.Profile.new()
	g.profile.path = "user://menu_radio_test.json"
	g._apply_settings()
	g.begin_story(0, false, 7080., 431)
	g.distance += 10.
	_pause(&"freeze_start")
	g.traffic.rivals[g.Book.CHALLENGERS[0]].s = g.distance + 6337.
	_pause(&"freeze_late")
	g.distance += 150.
	g.departed = true
	g.speed = 0.
	_pause(&"freeze_still")
	g.tower.games.phase = g.tower.games.GUESS
	_pause(&"freeze_play")
	g.tower.games.phase = g.tower.games.CLOSED
	g.speed = 82.
	g.pilot.air = 5.
	g.elapsed += 6.
	g.pause_run()
	_line(&"freeze_air", 4.)
	_line(&"freeze_hang", 17.4)
	g.resume_run()
	g.pilot.air = 0.
	Audio.silence()
	_pause(&"freeze_song")
	g.pause_run()
	g.resume_run()
	g.pause_run()
	_line(&"freeze_loop", 1.5)
	g.resume_run()
	g.distance = g.story.offset + g.Book.FINISH - 72.
	_pause(&"freeze_line")
	g.begin_story(4, false, 0., 431)
	g.eclipse.armed = true
	g.eclipse.fired = false
	_pause(&"freeze_boss")
	g.begin_story(0, false, 7010., 431)
	g.distance += 380.
	g.speed = 80.
	Audio.speak(&"gold")
	var left:= Audio.radio_left
	g.pause_run()
	_line(&"freeze_mid", 4.)
	_line(&"freeze_clock", 17.3)
	_expect(Audio.radio_left == left and Audio.radio.stream_paused and Audio.frozen, "navigation held")
	g.resume_run()
	_expect(Audio.radio_left == left and not Audio.radio.stream_paused and Audio.radio.playing, "resume same call")
	g.pause_run()
	_key(KEY_DOWN)
	_line(&"freeze_retry", 3.)
	_tick(4.)
	_key(KEY_UP)
	_line(&"freeze_keep", 1.4)
	_tick(4.)
	for k in [KEY_DOWN, KEY_UP, KEY_DOWN, KEY_UP]: _key(k)
	_line(&"freeze_dither", .9)
	_click(343, 639)
	_expect(u.page == &"settings" and not Audio.menu_voice.playing, "nested settings")
	_click(524, 417)
	_tick(.1)
	_click(852, 417)
	_tick(1.)
	_expect(Audio.menu_left == 0., "slider scrub cancelled")
	_click(524, 417)
	_line(&"dial_music", .8)
	_expect(AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")), "music really muted")
	_tick(3.5)
	_click(852, 417)
	_line(&"dial_return", 1.)
	_tick(3.)
	_click(524, 417)
	_line(&"dial_again", .8)
	_tick(3.5)
	_click(852, 417)
	_tick(1.)
	_expect(Audio.menu_left == 0., "no repeat")
	_click(524, 327)
	_line(&"dial_master", .6)
	_expect(AudioServer.is_bus_mute(0) and not Audio.menu_voice.playing, "master is absolute")
	_click(921, 327)
	_line(&"dial_sound", 1.)
	_tick(6.)
	_click(524, 507)
	_line(&"dial_engine", .9)
	_expect(AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")) and Audio.menu_voice.bus == &"Master", "effects independent")
	_tick(5.)
	_click(921, 507)
	_key(KEY_DOWN)
	_line(&"dial_hover", 3.)
	_click(615, 597)
	_tick(.45)
	_expect(u._setting(3) == 0 and not Audio.menu_voice.playing, "visible off")
	_line(&"dial_first", .65)
	_expect(u._setting(3) == 1, "self restore")
	_tick(3.5)
	var stick:= InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_LEFT_X
	stick.axis_value = -.8
	u.handle(stick)
	_line(&"dial_second", 1.6)
	_tick(4.)
	_expect(u._setting(3) == 1 and g.profile.voice_tries == 2, "held stick cannot spend attempts")
	stick.axis_value = 0.
	u.handle(stick)
	_key(KEY_ENTER)
	_line(&"dial_third", .45)
	_tick(1.5)
	_key(KEY_ENTER)
	_tick(2.65)
	_expect(u._setting(3) == 0, "she waits on the fourth round")
	_line(&"dial_fourth", .7)
	_tick(4.)
	_key(KEY_ENTER)
	_line(&"dial_yield", .6)
	_tick(4.)
	var reload = g.Profile.new()
	reload.path = g.profile.path
	reload.load_data()
	_expect(not reload.settings.voice and reload.voice_tries == 5 and u._setting(3) == 0, "real off persisted")
	_key(KEY_ESCAPE)
	_tick(24.)
	_expect(not Audio.voice_enabled and not Audio.menu_voice.playing, "disabled pause")
	_key(KEY_ESCAPE)
	_expect(not Audio.radio.playing and not Audio.frozen and Audio.radio_text.is_empty(), "frozen voice and caption did not resume")
	for id in [&"radio_01", &"drop_l", &"ling_leads", &"outtake"]:
		Audio.speak(id)
		_expect(Audio.radio_left > 0. and Audio.radio_key == id and not Audio.radio.playing, "muted cue preserves timing " + id)
		_expect(Audio.radio_text.is_empty() and not Audio.radio_active() and u.radio_driver() == -1, "no caption or badge " + id)
	g.pause_run()
	_click(343, 639)
	_click(974, 597)
	_expect(not Audio.radio_active() and Audio.radio_left > 0., "unmuting cannot reveal a stale replay")
	_click(615, 597)
	g.home()
	_click(250, 647)
	_click(974, 597)
	_line(&"dial_back", .8)
	_tick(3.)
	_click(615, 597)
	_tick(4.)
	_expect(not Audio.voice_enabled and not Audio.menu_voice.playing and u._setting(3) == 0, "respects later choices")
	_click(974, 597)
	g.begin_story(0, false, 7080., 431)
	Audio.speak(&"gold")
	g.pause_run()
	_click(343, 639)
	_click(615, 597)
	_tick(.5)
	_click(974, 597)
	_key(KEY_ESCAPE)
	_key(KEY_ESCAPE)
	_expect(Audio.radio.playing and not Audio.radio.stream_paused and Audio.radio_key == &"gold" and Audio.radio_left == left, "restore interrupted call if re-enabled before resume")
	_expect(Audio.radio_active() and Audio.radio_text == Audio.TOWER[&"gold"], "resumed call has its own caption")
	g.pause_run()
	_click(343, 639)
	u._focus(u.VOICE_ROW)
	g.profile.voice_tries = 0
	g.profile.settings.voice = true
	g._apply_settings()
	_key(KEY_ENTER)
	_tick(.25)
	_key(KEY_ENTER)
	_line(&"dial_save", .7)
	_tick(4.)
	g.profile.voice_tries = 3
	_key(KEY_ENTER)
	_tick(.95)
	_key(KEY_ENTER)
	_line(&"dial_same", .6)
	_expect(u.banter.played.size() == 30 and Audio.misses == 0, "all menu lines covered")
	_reports()
	print("MENU RADIO CHECKS ", assertions, " lines=", u.banter.played.size(), " failed=", failed)
	get_tree().quit(int(failed > 0))

func _reports() -> void:
	var cases:= {
		"bump": {"source": &"racer", "hits": 1, "collisions": 1, "last_hit": 9.},
		"twice": {"source": &"hauler", "hits": 2, "collisions": 2, "last_hit": 9.},
		"repeat": {"source": &"patrol", "hits": 1, "collisions": 1, "last_hit": 9.},
		"repair": {"source": &"racer", "repairs": 1, "hits": 1},
		"empty": {"source": &"racer", "hits": 2},
		"rail": {"rails": 3, "scrapes": 3},
		"wall": {"source": &"wall", "hits": 1, "last_hit": 7.},
		"laser": {"source": &"laser", "hits": 1, "last_hit": 9.},
		"wreck": {"wreck": true},
		"first": {"start_rank": 3, "rank": 1},
		"chase": {"start_rank": 6, "rank": 1},
		"back": {"start_rank": 1, "rank": 1, "worst": 3},
		"hold": {"start_rank": 1, "rank": 1, "worst": 1, "segment": 1300.},
		"drop": {"start_rank": 1, "rank": 4},
		"two": {"start_rank": 5, "rank": 3},
		"gain": {"start_rank": 6, "rank": 3},
		"last": {"start_rank": 4, "rank": 6},
		"win": {"finish": 1},
		"photo": {"finish": 2},
		"boss": {"shots": 2},
		"shot": {"shots": 1},
		"near": {"near": 4},
		"kill": {"kills": 1},
		"gate": {"gates": 3},
		"clean": {"meters": 2100.},
		"better": {"meters": 1200.},
		"still": {"seconds": 16., "meters": 0.},
		"music": {"engine_only": true},
		"steady": {},
		"scrape": {"hits": 1, "source": &"wall", "start_shields": 3},
		"long": {"meters": 3200., "scrapes": 1},
		"short": {"meters": 73.}
	}
	for name in cases:
		var m = u.banter.Report.new()
		g.arcade.shields = 0 if name == "empty" else (2 if name == "scrape" else 3)
		m.engine_only = false
		m.meters = 650.
		m.segment = 650.
		m.seconds = 10.
		for field in cases[name]: m.set(field, cases[name][field])
		var prev:= &"bump" if name in ["repeat", "better"] else &""
		var id:= StringName("unmute_" + name)
		_expect(m.reply(g, prev, {}) == id and Audio.sounds.has(id) and Audio.TOWER.has(id), "candidate " + name)
		var used:= {}
		used[id] = true
		_expect(m.reply(g, prev, used) != id, "non-repeat " + name)

	u.banter.muted.rank = 1
	g.traffic.rank = 2
	u.banter._queue(&"unmute_hold", .55)
	u.banter.step(u, .6)
	_expect(u.banter.pending == &"" and Audio.menu_key != &"unmute_hold", "lead lost during unmute delay")
	_tick(4.)
	g.profile.voice_tries = 5
	g.arcade.shields = 3
	g.arcade.hits = 8
	g.traffic.rank = 5
	g.elapsed = 9.
	_click(635, 597)
	_tick(15.)
	_expect(u.banter.muted.hits == 0 and u.banter.muted.seconds == 0., "exclude old hits and settings time")
	_key(KEY_ESCAPE)
	_key(KEY_ESCAPE)
	g.arcade.immunity = 0.
	g.arcade.damage(&"racer", g.distance, 0., 0.)
	u.banter.muted.drive(g, 100., 1.)
	g.pause_run()
	_click(320, 639)
	_click(960, 597)
	_key(KEY_ESCAPE)
	_key(KEY_ESCAPE)
	_line(&"unmute_bump", .75)
	Audio.speak(&"gold")
	_expect(not Audio.menu_voice.playing and Audio.radio.playing, "next navigation has priority")
	for attempt in 2:
		g.pause_run()
		_click(320, 639)
		_click(635, 597)
		_key(KEY_ESCAPE)
		_key(KEY_ESCAPE)
		g.arcade.immunity = 0.
		g.arcade.damage(&"racer", g.distance, 0., 0.)
		if attempt == 1:
			for i in 3: g.arcade.reward(&"repair", 0., 0.)
		u.banter.muted.drive(g, 110., 1.5)
		g.pause_run()
		_click(320, 639)
		_click(960, 597)
		_line(&"unmute_repeat" if attempt == 0 else &"unmute_repair", .7)
		_tick(6.)
		_key(KEY_ESCAPE)
		_key(KEY_ESCAPE)
	g.pause_run()
	_click(320, 639)
	_click(635, 597)
	var trip = u.banter.muted
	trip.crossed(1)
	g.traffic.rank = 6
	trip.drive(g, 140., 1.)
	_expect(trip.start_rank == 6 and trip.reply(g, &"", {}) == &"unmute_win", "no rank comparison across races")
	g.home()
	for i in 60: g._physics_process(1. / 60.)
	_expect(trip.meters == 140. and trip.hits == 0, "menu demo is not player driving")
	var legacy = g.Profile.new()
	legacy.path = "user://old_menu_test.json"
	for n in [2, 3]:
		var f:= FileAccess.open(legacy.path, FileAccess.WRITE)
		f.store_string(JSON.stringify({"version": 1, "settings": {"voice": true}, "voice_tries": n}))
		f.close()
		legacy.load_data()
		_expect(legacy.settings.voice and legacy.voice_tries == (5 if n == 3 else n), "old save " + str(n))
	for n in [3, 4]:
		legacy.voice_tries = n
		legacy.save()
		legacy.load_data()
		_expect(legacy.voice_tries == n, "new save " + str(n))
