extends Node
## In an isolated test profile, play the final chapter with steering and pedal
## inputs. A second process reads that save, and a third checks one-shot delivery.
var mode: String
@onready var g = get_parent()
@onready var ui = g.ui
var calls: Array[StringName] = []
var frame := 0
var failures := 0

func check(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ",msg)

func _ready() -> void:
	Audio.cue.connect(_cue)
	if mode=="dawn_finish":
		set_process(false)
		ui.open(&"settings",ui.VOICE_ROW)
		for i in 5: g.change_option(6,0)
		check(not Audio.voice_enabled,"actually muted")
		g.begin_story(4,false,0.,431)
		Input.action_press("gas")
	else:
		set_physics_process(false)
		if mode!="dawn_return":
			set_process(false)
			call_deferred("_other")

func _cue(id: StringName) -> void:
	if not Audio.TOWER.has(id): return
	print("DAWN HEARD ",frame," ",id," ",ui.page)
	calls.append(id)

func _physics_process(_dt: float) -> void:
	frame += 1
	if g.phase==g.Phase.RUNNING:
		var steering: float = g.eclipse.steer()
		Input.action_release("left_bank")
		Input.action_release("right_bank")
		if absf(steering)>.001:
			Input.action_press("left_bank" if steering<0. else "right_bank",absf(steering))
		if g.eclipse.armed: g.arcade.tap_nitro()
	if g.phase!=g.Phase.RESULTS and frame<16000: return
	check(ui.page==&"summary" and g.profile.cleared and g.eclipse.hp==0,"real boss victory")
	check(not g.demo and not g.story.auto and g.profile.save_ok,"manual story save")
	check(g.profile.missed_dawn.take==&"radio_12" and g.profile.missed_dawn.finished>0,"stored dawn take")
	check(calls.is_empty() and not Audio.radio_active(),"no voice or captions at finish")
	print("DAWN FINISH ",g.profile.missed_dawn.data()," failures=",failures)
	set_physics_process(false)
	get_tree().quit(int(failures>0))

func _process(_dt: float) -> void:
	frame += 1
	match frame:
		1:
			check(g.profile.cleared and not Audio.voice_enabled,"saved mute and victory")
			check(not g.encore.start(g.profile),"quiet at launch")
		24: ui._focus(3)
		40: ui._accept()
		58,67,76: ui._navigate(0,1)
		104:
			check(calls.is_empty() and ui.page==&"settings" and ui._setting(3)==0,"silent until manual action")
			ui._accept()
		202: ui._back()
		624:
			check(calls==[&"unmute_dawn_next",&"unmute_dawn_kept",&"radio_12"],"next-day sequence")
			check(g.profile.missed_dawn.finished<0 and g.profile.save_ok,"saved once")
			print("DAWN RETURN ",calls," failures=",failures)
			set_process(false)
			if not Engine.get_write_movie_path().is_empty(): Audio.finish_capture()
			else: get_tree().quit(int(failures>0))

func _other() -> void:
	if mode=="dawn_done":
		check(g.profile.settings.voice and g.profile.cleared and g.profile.missed_dawn.finished<0,"read delivered save")
		ui.open(&"settings",3)
		ui._accept()
		ui._accept()
		check(not g.profile.missed_dawn.active and ui.banter.pending==&"dial_back","normal toggle on third launch")
	else: _edges()
	print("DAWN ",mode," failures=",failures)
	get_tree().quit(int(failures>0))

func _edges() -> void:
	var note = g.profile.missed_dawn
	var now: int = note.Calendar.local_stamp()
	note.remember({&"radio_12":true})
	check(not note.reopen() and not note.active,"same day is not yesterday")
	note.read({"finished":now-172800,"take":"seat_dawn"})
	check(note.reopen() and note.queue[0]==&"unmute_dawn_late" and note.queue[-1]==&"seat_dawn","later and passenger version")
	note.read({"finished":now-86400,"take":"unmute_dawn_cut"})
	check(note.reopen() and note.queue==[&"unmute_dawn_cut"],"skipped cinematic never gets the sunrise")
	note.read({"finished":now+86400,"take":"radio_12"})
	check(not note.reopen() and note.finished>0,"clock rollback")
	var midnight := floori(now/86400.)*86400
	note.read(JSON.parse_string(JSON.stringify({"finished":midnight-30,"take":"radio_12","progress":0})))
	check(note.reopen(midnight+30) and note.queue[0]==&"unmute_dawn_midnight","JSON load across midnight")
	note.read(JSON.parse_string(JSON.stringify({"finished":now-86400,"take":"radio_12","progress":1})))
	check(note.reopen() and note.queue==[&"unmute_dawn_again",&"radio_12"],"interrupted opening")
	note.read({"finished":now-86400,"take":"radio_12","progress":2.0})
	check(note.reopen() and note.queue==[&"radio_12"],"only the lost take remains")
	for invalid in [null,42,{},{"finished":"bad","take":"seat_dawn"},{"finished":now,"take":"outtake"},{"finished":-1,"take":"radio_12"},{"finished":now,"take":"radio_12","progress":1.5}]:
		note.read(invalid)
		check(note.finished==0 and not note.active,"bad or old save")
	# Preserve the letter through a muted master slider and an impatient second mute.
	g.profile.cleared = true
	g.profile.voice_tries = 5
	g.profile.settings.master = 0
	g.profile.settings.voice = false
	g._apply_settings()
	note.read({"finished":now-86400,"take":"seat_dawn"})
	ui.open(&"settings",3)
	ui._accept()
	ui.step(1.3)
	check(calls.is_empty() and note.progress==0 and note.active,"no cue or caption with master down")
	g.change_option(0,85)
	ui.step(1.)
	check(Audio.menu_key==&"unmute_dawn_next" and note.progress==1,"manual volume restoration")
	ui._accept()
	check(not note.active and not Audio.menu_voice.playing and Audio.menu_left==0.,"close mid-sentence")
	ui._accept()
	ui.step(1.)
	check(Audio.menu_key==&"unmute_dawn_again","she notices the second mute")
	Audio._physics_process(4.)
	ui.step(1.)
	check(Audio.menu_key==&"seat_dawn" and note.finished<0,"passenger take restored")
	note.remember({&"radio_12":true})
	check(not note.reopen(),"winning again cannot repeat the same easter egg")
