extends Node
## -- --check=flow uses only public input events; neither state nor traffic is altered.
var mode: String
@onready var game = get_parent()
var frame := 0
var base_nodes := 0
var step := 0
var mark := 0
var first_launch := 0
var shot := ""
var last_page := &""
var result_count := 0
var result_hook := 0
var countdowns := 0
var near := 0
var damages := 0
var manual := 0
var paused := false
var freeze: Array
var saved_points := 0
var last_damage := ""
var shots := {}
var pause_tick := 0
var records := 0
var clock := 0
var decoded := 0.
var intro_ref: WeakRef
var finished_intro := false

func _ready() -> void:
	print("TEST ",mode," profile ",ProjectSettings.globalize_path(game.profile.path))
	if game.video: intro_ref = weakref(game.video)
	game.arcade.event.connect(_signal)
	Audio.cue.connect(_cue)
	if DisplayServer.get_name()!="headless":
		RenderingServer.frame_post_draw.connect(_capture)

func _signal(kind: StringName, source: StringName, s: float, _x: float, value: float) -> void:
	if game.phase==game.Phase.ATTRACT: return
	if kind==&"damage":
		damages += 1
		last_damage = source
	if kind==&"reward" and source==&"near": near += 1
	if kind==&"boost_start" and source==&"manual": manual += 1
	if mode in ["tour","flow","movie_flow","export_smoke"] and (kind in [&"damage",&"boost_start",&"crash",&"pass"] or (kind==&"reward" and source!=&"cell")):
		print(frame," | ",kind," ",source," at ",snappedf(s,.1)," | ",value," | player ",game.pilot.lateral)

func _cue(id: StringName) -> void:
	if id==&"results_down": result_hook += 1
	if id==&"countdown": countdowns += 1

func _capture() -> void:
	if shot.is_empty(): return
	var out := OS.get_environment("NEON_PROOF")
	if out.is_empty(): out = ProjectSettings.globalize_path("user://")
	var path := out.path_join(("r5_ex_" if mode=="export_smoke" else "r5_")+shot+".png")
	if get_viewport().get_texture().get_image().save_png(path)!=OK:
		_fail("capture "+shot)
	shots[shot] = frame
	shot = ""

func _fail(why: String) -> void:
	push_error(why+" tick "+str(frame)+" page "+str(game.ui.page))
	set_physics_process(false)
	get_tree().quit(1)

func key(k: Key, held:=true, tap:=true) -> void:
	var ev := InputEventKey.new()
	ev.set_meta("replay",true)
	ev.physical_keycode = k
	ev.pressed = held
	Input.parse_input_event(ev)
	if tap: key(k,false,false)

func button(b: JoyButton, held:=true, tap:=true) -> void:
	var ev := InputEventJoypadButton.new()
	ev.set_meta("replay",true)
	ev.button_index = b
	ev.pressed = held
	Input.parse_input_event(ev)
	if tap: button(b,false,false)

func stick(axis: JoyAxis, v: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.set_meta("replay",true)
	ev.axis = axis
	ev.axis_value = v
	Input.parse_input_event(ev)

func click(x:float,y:float,pressed:=true) -> void:
	var ev := InputEventMouseButton.new()
	ev.position = Vector2(x,y)
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressed
	get_viewport().push_input(ev,true)
	if pressed: click(x,y,false)

func _state() -> Array:
	var a = game.arcade
	var p = game.pilot
	return [game.elapsed,game.distance,game.speed,a.score,a.chain,a.energy,a.boost_seconds,a.immunity,
		game.camera.transform,p.transform,p.shell.transform,p.velocity,game.traffic.racer.s,
		game.traffic.prev_s,game.traffic.actors[0].turn_time,game.traffic.actors[1].x,game.road.course.rebases]

func _physics_process(_dt: float) -> void:
	clock += 1
	if game.phase==game.Phase.INTRO:
		if not game.video.is_playing() or (clock>625 or (clock>94 and mode.begins_with("intro_") and mode!="intro_end")):
			_fail("intro hung")
			return
		decoded = maxf(decoded,game.video.stream_position)
		if mode in ["movie_flow","export_smoke"]:
			if clock==58: shot = "intro"
			if clock==185: shot = "skip"
		if clock==92:
			match mode:
				"intro_skip": key(KEY_SPACE)
				"intro_pad": button(JOY_BUTTON_A)
				"intro_mouse": click(290.,460.)
		if clock==214 and mode=="export_smoke": key(KEY_ENTER)
		return
	frame += 1
	if intro_ref and not finished_intro and frame==2:
		var skipped := mode in ["intro_skip","intro_pad","intro_mouse","export_smoke"]
		if (not skipped and clock<596) or decoded<1. or game.video or intro_ref.get_ref()!=null or game.phase!=game.Phase.ATTRACT or game.ui.page!=&"menu":
			_fail("intro release or timing")
			return
		finished_intro = true
		print("PASS INTRO ",mode," total ticks=",clock," last position=",decoded," released, ATTRACT")
		if mode.begins_with("intro_"):
			get_tree().quit()
			return
	if frame==2: base_nodes = get_tree().get_node_count()
	if frame>3 and get_tree().get_node_count()!=base_nodes:
		_fail("nodes")
		return
	if game.ui.page!=last_page:
		last_page = game.ui.page
		if mode in ["tour","flow","movie_flow","export_smoke"]: print("PAGE ",clock," local ",frame," ",last_page," | distance ",game.distance," speed ",game.speed)
	match mode:
		"tour","flow","movie_flow": _tour()
		"export_smoke":
			# Manual throttle: hold W once the race is live.
			if game.phase==game.Phase.RUNNING: Input.action_press("gas")
			match frame:
				52: shot = "menu"
				77: key(KEY_ENTER)
				88: key(KEY_ENTER)
				146: shot = "count"
				560: shot = "drive"
				620: button(JOY_BUTTON_X,true,false)
				900:
					game.profile.save()
					var reloaded = game.Profile.new()
					reloaded.path = game.profile.path
					reloaded.load_data()
					if not game.profile.save_ok or not FileAccess.file_exists(reloaded.path) or reloaded.settings!=game.profile.settings or game.distance<200. or Audio.misses or not Audio.loops[0].playing or not Audio.loops[1].playing or not Audio.decks[Audio.current].playing or not Audio.heard.has(&"go") or not Audio.heard.keys().any(func(k): return String(k).begins_with("reward_") or k==&"boost"):
						print("SMOKE WHY save=",game.profile.save_ok," d=",game.distance," misses=",Audio.misses," loops=",Audio.loops[0].playing,Audio.loops[1].playing," deck=",Audio.decks[Audio.current].playing," go=",Audio.heard.has(&"go")," heard=",Audio.heard.keys())
						_fail("export smoke")
						return
					print("PASS EXE ",OS.get_executable_path()," save ",ProjectSettings.globalize_path(reloaded.path)," distance ",game.distance," audio ",Audio.heard," shots ",shots)
					set_physics_process(false)
					Audio.finish_capture()
		"pages": _pages()
		"storage": _storage()
		"settings_read": _readback()
		"fullscreen": _fullscreen()
		"close":
			if frame==4: game.get_window().close_requested.emit()
			if frame>30: _fail("close event ignored")

func _tour() -> void:
	match frame:
		58: shot = "menu"
		122: key(KEY_DOWN)
		144: key(KEY_DOWN)
		164: key(KEY_ENTER)
		224: shot = "help"
		388: key(KEY_ESCAPE)
		407: key(KEY_DOWN)
		429: key(KEY_ENTER)
		461: key(KEY_LEFT)
		478: key(KEY_DOWN)
		499: key(KEY_RIGHT)
		526: key(KEY_DOWN)
		542: key(KEY_DOWN)
		558: key(KEY_LEFT)
		590: shot = "settings"
		629: key(KEY_RIGHT)
		652: key(KEY_ESCAPE)
		681: key(KEY_UP)
		701: key(KEY_UP)
		735: key(KEY_ENTER)
		765: shot = "count"
		1028: shot = "drive"
	if frame<736: return
	match game.phase:
		game.Phase.COUNTDOWN:
			if game.distance!=0. or game.elapsed!=0. or game.speed!=0. or game.arcade.score!=0 or game.pilot.lateral!=0.:
				_fail("unlocked countdown")
		game.Phase.RUNNING:
			if step==0:
				first_launch = frame
				# GO releases the controls. Acceleration starts on the next pedal input.
				if abs(frame-915)>2 or game.speed!=0. or countdowns!=3: _fail("release timing")
				step = 1
			if frame==first_launch+60 and game.speed<55.: _fail("throttle after GO")
			if step==1: _race()
			elif step==4 and game.elapsed>.65:
				button(JOY_BUTTON_START)
				step = 5
				mark = frame
		game.Phase.PAUSED:
			if step==1:
				step = 2
				mark = frame
				freeze = _state()
			elif step==2:
				if freeze!=_state(): _fail("simulation not frozen")
				if frame==mark+54: shot = "pause"
				if frame==mark+165:
					paused = true
					step = 1
					key(KEY_ESCAPE)
			elif step==5:
				match frame-mark:
					21: button(JOY_BUTTON_DPAD_UP)
					52:
						button(JOY_BUTTON_A)
						step = 6
						mark = frame
		game.Phase.CRASH:
			if game.wreck_time>.32 and not shots.has("crash"): shot = "crash"
		game.Phase.RESULTS:
			if step==1:
				step = 3
				mark = frame
				result_count += 1
				if game.new_record: records += 1
				saved_points = game.arcade.score
				var a = game.arcade
				print("RESULT ",saved_points," | high ",game.profile.high," | record ",game.new_record,
					" | survival ",game.elapsed," | cells ",a.cells," | top ",a.peak_speed," | boost ",a.boost_seconds," | chain ",a.best)
				if damages!=4 or manual==0 or near==0 or not paused or saved_points==0 or game.profile.high<saved_points or result_hook!=1:
					_fail("missing play event")
			if step==3 and frame==mark+73: shot = "results"
			if step==3 and frame==mark+302:
				key(KEY_ENTER)
				step = 4
		game.Phase.ATTRACT:
			if step==6 and frame>=mark+185:
				if countdowns!=6 or game.profile.high<saved_points or result_count!=1 or game.ui.page!=&"menu":
					_fail("incomplete retry")
					return
				print("PASS FLOW ticks ",frame," first GO ",first_launch," | near ",near," | manual ",manual,
					" | hits ",damages," | results hook ",result_hook," | saved ",saved_points," | captures ",shots)
				set_physics_process(false)
				Audio.finish_capture()
	if frame>6400: _fail("flow timeout")

func _race() -> void:
	var s:float = game.distance
	if s>930. and not paused:
		key(KEY_ESCAPE)
		return
	var p = game.pilot
	var e = game.traffic.nearest(s)
	var aim := 0.
	if s>115. and s<285.: aim = -3.62
	elif e and s>285.:
		if e.kind==&"patrol": aim = 5.96
		elif e.kind==&"laser": aim = game.Director.laser_x(maxf(0.,e.sweep_time)+.25)
		else: aim = e.x
		if s>1660. and s<1762.: aim = 4.15
	var control := clampf((aim-p.lateral)*.49-p.velocity*.024,-1.,1.)
	stick(JOY_AXIS_LEFT_X,control*.86+signf(control)*.14)
	stick(JOY_AXIS_TRIGGER_RIGHT,1.)
	if s>125. and s<303. and manual==0: button(JOY_BUTTON_X,true,false)
	if s>305. and Input.is_action_pressed("thrust"): button(JOY_BUTTON_X,false,false)

func _pages() -> void:
	var u = game.ui
	if frame<922:
		if frame==893 and u.page!=&"menu": _fail("early demo")
		if frame==907:
			if u.page!=&"demo" or game.hud.visible: _fail("missing demo")
			shot = "badge"
		if frame==912: button(JOY_BUTTON_X)
		if frame==918 and u.page!=&"menu": _fail("failed to leave demo")
		return
	var j := (frame-922)%240
	var lap := (frame-922)/240
	match j:
		0:
			if u.page!=&"menu": _fail("home")
			if lap==20:
				print("PASS | 20x help + settings + countdown + pause + settings + resume + pause + home | nodes ",base_nodes," orphans ",Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
				get_tree().quit()
				return
			click(300.,553.)
		2:
			if u.page!=&"help": _fail("mouse instructions")
			button(JOY_BUTTON_B)
		4:
			if u.page!=&"menu" or u.index!=1: _fail("back from guide")
			stick(JOY_AXIS_LEFT_Y,.88)
		5: stick(JOY_AXIS_LEFT_Y,0.)
		6: button(JOY_BUTTON_A)
		8:
			if u.page!=&"settings": _fail("pad settings")
			click(758.,331.)
		10:
			if game.profile.settings.master!=50: _fail("slider")
			click(583.,679.)
		12:
			if game.camera.shake_strength!=0.: _fail("shake")
			button(JOY_BUTTON_DPAD_RIGHT)
		14:
			if game.camera.shake_strength<=0.: _fail("shake enabled")
			key(KEY_ESCAPE)
		15: key(KEY_UP)
		16:
			key(KEY_UP)
			button(JOY_BUTTON_START)
		17:
			if u.page!=&"chapters": _fail("story mode opens chapters")
			button(JOY_BUTTON_A)
		19:
			if u.page!=&"count" or game.speed!=0: _fail("count")
			key(KEY_W,true,false)
		198:
			if game.phase!=game.Phase.RUNNING or game.elapsed>.06: _fail("release")
			key(KEY_W,false,false)
			key(KEY_D,true,false)
		203: button(JOY_BUTTON_START)
		205:
			if u.page!=&"pause": _fail("pause")
			freeze = _state()
			click(343.,639.)
		207:
			if u.page!=&"settings": _fail("settings in pause")
			button(JOY_BUTTON_B)
		209:
			if u.page!=&"pause" or _state()!=freeze: _fail("nested pause")
			key(KEY_ESCAPE)
		211:
			if game.phase!=game.Phase.RUNNING or Input.is_action_pressed("right_bank"): _fail("input persisted")
			key(KEY_D,false,false)
			key(KEY_ESCAPE)
		213: key(KEY_S)
		215:
			if u.index!=1: _fail("WASD")
			key(KEY_ENTER)
		217:
			if game.phase!=game.Phase.COUNTDOWN or game.elapsed!=0: _fail("restart in pause")
			key(KEY_ESCAPE)
		220:
			if game.phase!=game.Phase.ATTRACT: _fail("countdown back")
			if lap==19: print("all menu round trips complete")

func _storage() -> void:
	var p = game.Profile.new()
	# Never corrupt an active save while exercising recovery.
	p.path = "user://profile_fixture.json"
	for file in [p.path,p.path+".bak",p.path+".tmp"]:
		if FileAccess.file_exists(file): DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	var file := FileAccess.open(p.path,FileAccess.WRITE)
	file.store_string("{incomplete")
	file.close()
	p.load_data()
	if p.high!=0 or p.runs!=0 or p.settings.sfx!=85: _fail("corrupt fallback")
	file = FileAccess.open(p.path,FileAccess.WRITE)
	file.store_string('{"version":1,"runs":"12","best_distance":-1,"settings":{"sfx":false,"master":105,"music":45,"fullscreen":"no"}}')
	file.close()
	p.load_data()
	if p.runs!=0 or p.settings.music!=45 or p.settings.sfx!=85 or p.settings.fullscreen or p.settings.master!=85 or p.farthest!=0.:
		_fail("invalid value fallback")
		return
	if not p.finish(2000,900.,20.) or p.finish(2000,1100.,10.) or p.finish(1400,888.,33.) or not p.finish(2900,811.,14.):
		_fail("record ties")
		return
	p.load_data()
	if not p.save_ok or p.high!=2900 or p.runs!=4 or p.longest!=33. or p.farthest!=1100.:
		_fail("save roundtrip")
		return
	file = FileAccess.open(p.path,FileAccess.WRITE)
	file.store_string("broken primary")
	file.close()
	p.load_data()
	if p.high!=2000 or p.runs!=3 or p.longest!=33.: _fail("backup generation")
	for tail in ["",".bak"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p.path+tail))
	var a = game.Arcade.new()
	for i in 3: a.reward(&"cell",0.,0.)
	a.reward(&"near",0.,0.)
	a.reward(&"gate",0.,0.)
	a.score_step(123.,91.,2.)
	if a.score!=1598 or a.multiplier!=1.25:
		_fail("score formula")
		return
	for i in 180: a.reward(&"cell",0.,0.)
	if a.multiplier!=10.: _fail("ceiling")
	a.damage(&"wall",0.,0.,0.)
	if a.chain!=0 or a.multiplier!=1.: _fail("combo reset")
	game.change_option(0,27)
	game.change_option(1,0)
	game.change_option(2,79)
	game.change_option(3,1)
	game.change_option(4,1)
	if not game.profile.save_ok: _fail("cannot save")
	print("PASS | score 1598, ceiling x10 | JSON corrupt/default/backup/schema/record/tie/4 runs | persisted settings ",game.profile.settings)
	get_tree().quit()

func _readback() -> void:
	var p = game.profile
	var good: bool = p.settings.master==27 and p.settings.music==0 and p.settings.sfx==79 and p.settings.shake==1 and p.settings.fullscreen
	for i in 3:
		var idx := AudioServer.get_bus_index(Audio.BUSES[i])
		var level := db_to_linear(AudioServer.get_bus_volume_db(idx))
		good = good and absf(level-[.27,0.,.79][i])<.001 and AudioServer.is_bus_mute(idx)==(i==1)
	if not good or absf(game.camera.shake_strength-.52)>.001:
		_fail("settings reload")
		return
	print("PASS | process restart > settings ",p.settings," | volume + mute | shake ",game.camera.shake_strength)
	get_tree().quit()

func _fullscreen() -> void:
	match frame:
		5: key(KEY_F11)
		42:
			if not game.profile.settings.fullscreen or get_window().mode!=Window.MODE_FULLSCREEN:
				_fail("F11")
				return
			button(JOY_BUTTON_BACK)
		84:
			if game.profile.settings.fullscreen or get_window().mode!=Window.MODE_WINDOWED:
				_fail("view button")
				return
			print("PASS | F11 fullscreen > Xbox View windowed")
			get_tree().quit()
