extends RefCounted
## These reactions use real menu time. Never advance a race prompt or a parked game.
const Report = preload("res://scripts/muted_run.gd")
const RETORTS := [&"dial_first",&"dial_second",&"dial_third",&"dial_fourth"]
const DELAYS := [.95,1.48,.28,3.15]
var muted := Report.new()
var previous: StringName = &""
var played := {}
var pending: StringName = &""
var delay := 0.
var dwell := 0.
var changes := 0
var reconsider := false
var pause_count := 0
var resumed := -10.
var scene: StringName = &""
var pause_done := false
var lingered := false
var restore_in := 0.
# She pauses the run herself, switches her voice off and drives you back.
const WALKOUT := [[.55,&"down"],[.8,&"down"],[1.15,&"settings"],[1.55,&"down"],[1.77,&"down"],[1.99,&"down"],[2.6,&"off"],[3.15,&"back"],[3.6,&"resume"]]
var walkout := -1.
var walk_step := 0
var sulking := false

func open(ui, next: StringName) -> void:
	var g = ui.game
	# A report follows a quick Esc back to the pause screen and the road.
	# All other menu jokes stay on the page that triggered them.
	var carry: bool = next in [&"pause",&"menu",&""] and ui.page in [&"pause",&"settings"]
	var listening:bool = Audio.menu_key.begins_with("encore_") and next in [&"menu",&"chapters",&"demo",&"help"]
	var keep_dawn: bool = next in [&"settings",&"pause",&"menu",&"chapters",&"help",&"demo",&""]
	if not keep_dawn: g.profile.missed_dawn.queue.clear()
	var dawn: bool = keep_dawn and (Audio.menu_key.begins_with("unmute_dawn_") or Audio.menu_key in [&"radio_12",&"seat_dawn"])
	if not listening and not dawn and not (carry and Audio.menu_key.begins_with("unmute_")): Audio.stop_menu_voice()
	if not carry or not pending.begins_with("unmute_"): pending = &""
	if ui.page in [&"pause",&"settings"]:
		restore_in = 0.
		dwell = 0.
		changes = 0
		reconsider = false
	if next==&"pause":
		if ui.page!=&"settings":
			pause_count = pause_count+1 if g.elapsed>=resumed and g.elapsed-resumed<2.8 else 1
			pause_done = false
			lingered = false
			scene = _scene(ui)
		else:
			pause_done = true
	elif ui.page==&"pause" and next==&"":
		resumed = g.elapsed
	elif next not in [&"settings",&""]:
		resumed = -10.
		pause_count = 0

func _scene(ui) -> StringName:
	var g = ui.game
	if pause_count>=3 and not played.has(&"freeze_loop"): return &"freeze_loop"
	if g.pilot.air>1.5: return &"freeze_air"
	if g.boss() and g.eclipse.armed and not g.eclipse.fired: return &"freeze_boss"
	if g.tower.games.phase==g.tower.games.GUESS: return &"freeze_play"
	var traveled: float = g.distance
	if g.story.active and not g.boss():
		traveled -= g.story.start_station()
		var left: float = g.story.offset+g.Book.FINISH-g.distance
		if left>0. and left<=100.: return &"freeze_line"
		if not g.story.link and traveled<50.:
			var rival = g.traffic.rivals[g.Book.CHALLENGERS[g.story.chapter]]
			if rival.s-g.distance>=3000.: return &"freeze_late"
	if g.departed and g.speed<.5: return &"freeze_still"
	if traveled<50. and g.elapsed<8.: return &"freeze_start"
	if Audio.radio_left>.65 and ui.radio_driver()<0 and Audio.radio.playing: return &"freeze_mid"
	if g.profile.settings.music>0: return &"freeze_song"
	return &""

func focus(ui, which: int) -> void:
	dwell = 0.
	if ui.page!=&"pause": return
	changes = changes+1 if ui.index<2 and which<2 else 0
	if which>1: reconsider = false

func _say(id: StringName) -> void:
	if id==&"" or played.has(id): return
	if not Audio.voice_enabled and id!=&"dial_yield": return
	Audio.menu_speak(id)
	played[id] = true

func _queue(id: StringName, wait: float) -> void:
	pending = id
	delay = wait

func new_race(retry: bool) -> void:
	if pending.begins_with("unmute_"): pending=&""
	var wrecked := muted.wreck
	muted = Report.new()
	muted.retry = wrecked and retry

func voice_change(g, value: int) -> int:
	var profile = g.profile
	if walkout>=0.: return value
	if value!=0:
		if restore_in>0.:
			_queue(&"dial_same" if profile.voice_tries==4 else &"dial_save",.42)
		elif not profile.settings.voice:
			Audio.stop_menu_voice()
			pending = &""
			if profile.missed_dawn.reopen(): return 1
			if sulking:
				sulking = false
				_queue(&"mad_back",.55)
				restore_in = 0.
				return 1
			_queue(muted.reply(g,previous,played),.55)
			if muted.meters>=65. or muted.hits>0 or muted.seconds>=12.:
				previous = &"bump" if muted.just_crashed() else &""
		restore_in = 0.
		return 1
	if not profile.settings.voice: return 0
	profile.missed_dawn.queue.clear()
	pending = &""
	Audio.stop_menu_voice()
	if profile.voice_tries<profile.VOICE_LIMIT:
		profile.voice_tries += 1
		if profile.voice_tries<profile.VOICE_LIMIT:
			restore_in = DELAYS[profile.voice_tries-1]
			return 1
		_queue(&"dial_yield",.37)
	restore_in = 0.
	muted = Report.new()
	muted.begin(g)
	return 0

func volume(key: String, previous: int, value: int) -> void:
	if not Audio.voice_enabled or restore_in>0. or (previous==0)==(value==0): return
	if key=="master":
		Audio.stop_menu_voice()
		if value==0: _queue(&"dial_master",.45)
		elif played.has(&"dial_master"): _queue(&"dial_sound",.72)
		else: pending = &""
	elif key=="music":
		if value==0: _queue(&"dial_again" if played.has(&"dial_music") else &"dial_music",.6)
		elif played.has(&"dial_music"): _queue(&"dial_return",.74)
		elif pending in [&"dial_music",&"dial_again"]: pending = &""
	elif key=="sfx":
		if value==0: _queue(&"dial_engine",.65)
		elif pending==&"dial_engine": pending = &""

func walk_out() -> void:
	walkout = 0.
	walk_step = 0

func _walk(ui, dt: float) -> void:
	walkout += dt
	while walk_step<WALKOUT.size() and walkout>=WALKOUT[walk_step][0]:
		var act: StringName = WALKOUT[walk_step][1]
		walk_step += 1
		match act:
			&"down": ui._focus(ui.index+1)
			&"settings":
				Audio.play_once(&"ui_select")
				ui.open(&"settings")
			&"off":
				if ui.game.profile.settings.voice: ui._change(1)
				sulking = true
				muted = Report.new()
				muted.begin(ui.game)
			&"back":
				Audio.play_once(&"ui_back")
				ui.open(&"pause",2)
			&"resume":
				walkout = -1.
				ui.game.resume_run()

func step(ui, dt: float) -> void:
	dt /= maxf(.01,Engine.time_scale)
	if walkout>=0.:
		_walk(ui,dt)
		return
	dwell += dt
	if ui.game.profile.missed_dawn.active:
		pending = &""
		ui.game.profile.missed_dawn.step(ui.game,dt)
		return
	if pending.begins_with("unmute_"):
		delay -= dt
		if delay<=0.:
			# Esc resumes physics during the reaction delay. A finish memory
			# is historical, but "还在领跑" has to be true right now.
			if pending in [&"unmute_first",&"unmute_chase",&"unmute_back",&"unmute_hold",&"unmute_drop",&"unmute_two",&"unmute_gain",&"unmute_last"] and (not ui.game.story.active or ui.game.boss() or muted.rank!=ui.game.traffic.rank):
				pending=&""
				return
			if ui.page!=&"" or not Audio.radio.playing: _say(pending)
			pending = &""
		return
	if ui.page==&"pause":
		if Audio.voice_enabled and not AudioServer.is_bus_mute(0): _pause(ui)
		return
	var profile = ui.game.profile
	if restore_in>0.:
		restore_in = maxf(0.,restore_in-dt)
		if restore_in==0.:
			Audio.play_once(&"ui_move")
			_say(RETORTS[profile.voice_tries-1])
	elif pending!=&"":
		delay -= dt
		if delay>0.: return
		var id := pending
		pending = &""
		if id==&"dial_sound" and profile.settings.music==0: return
		_say(id)
	elif ui.index==ui.VOICE_ROW and dwell>2.85 and profile.voice_tries==0 and Audio.menu_left<=0.:
		_say(&"dial_hover")

func _pause(ui) -> void:
	if Audio.menu_left>0.: return
	if changes>=4 and dwell>.68 and not played.has(&"freeze_dither"):
		reconsider = false
		pause_done = true
		_say(&"freeze_dither")
	elif ui.index==1 and dwell>=2.75 and not played.has(&"freeze_retry") and changes<4:
		reconsider = true
		pause_done = true
		_say(&"freeze_retry")
	elif reconsider and ui.index==0 and dwell>1.2:
		reconsider = false
		_say(&"freeze_keep")
	elif not pause_done and ui.index==0 and dwell>(1.3 if scene==&"freeze_loop" else 3.8):
		pause_done = true
		_say(scene)
	elif dwell>21. and ui.index==0 and not lingered:
		lingered = true
		_say(&"freeze_hang" if ui.game.pilot.air>1.5 else &"freeze_clock")
