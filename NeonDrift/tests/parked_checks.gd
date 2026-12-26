extends RefCounted
## Exercise the parked channel with the actual radio and between-tick taps.
## --park-long includes the whole ten-minute stop with live traffic and timers.
var test
var g
var t
var game
var trace:=false
var full:=false
var bad:=false

func _tick(n:=1) -> void:
	if full: test._wait_park(n)
	else: test._hold_still(n)

func _log(id:StringName) -> void:
	if trace and (Audio.TOWER.has(id) or String(id).begins_with("knock_")):
		print("PARK NOTE ",snappedf(t.parked.still,.001)," ",id)

func _check(ok:bool,label:String) -> void:
	test.check(ok,label)
	if not ok:
		bad=true
		print("PARK STATE phase=",game.phase," round=",game.round_no," answer=",game.answer," mic=",Audio.radio_key," still=",t.parked.still," melody=",game.melody," delay=",game.delay)

func _until(phase:int,seconds:=20.) -> bool:
	if bad: return false
	for i in int(seconds*60):
		if game.phase==phase and Audio.radio_left<=0. and t.quiet<=0. and game.delay<=0.:
			if phase!=game.GRADE or game.age>0.: return true
		_tick()
	_check(false,"reach parked stage "+str(phase))
	return false

func _say(id:StringName,seconds:=12.) -> bool:
	if bad: return false
	for i in int(seconds*60):
		if t.heard.has(id): return true
		_tick()
	_check(false,"heard "+str(id))
	return false

func _keys(seq:String,gap:=9) -> void:
	for ch in seq:
		if ch=="X":
			test._space(true)
			test._space(false)
		else:
			if ch in ["L","B"]: Input.action_press("left_bank")
			if ch in ["R","B"]: Input.action_press("right_bank")
			if ch=="S": Input.action_press("brake")
		_tick(3)
		for action in ["left_bank","right_bank","brake"]: Input.action_release(action)
		_tick(gap)

func _begin() -> void:
	g.begin_story(3,false,35200.,431)
	g.departed=true
	game=t.games
	bad=false

# The parked games only open in the free run. Skip the free run's first-launch lessons.
func _free() -> void:
	g.home()
	g.start_run()
	g._launch()
	# The mid-game questions take place after the launch input window.
	test._wait_park(7)
	_quiet_start()
	g.departed=true
	game=t.games
	bad=false

func _quiet_start() -> void:
	t.heard[&"free"]=true
	for key in [&"drift_key",&"drift_pad"]: t.lessons[key]=true

func _long_stop() -> void:
	g.home()
	g.start_run()
	if not full: g._launch()
	_quiet_start()
	game=t.games
	trace=true
	test.played.clear()
	if not _say(&"idle_check",42.): return
	_tick(145)
	_keys("R")
	if not _say(&"knock_offer",14.): return
	_tick(285)
	_keys("XX")
	if not _until(game.GUESS): return
	_check(t.heard.has(&"idle_right") and t.heard.has(&"hide_r"),"invitation after deliberately steering the wrong way")
	var start:float=t.parked.still
	g.pause_run()
	test._wait_park(180)
	g.resume_run()
	_check(absf(t.parked.still-start)<.001,"pause keeps the game and ten-minute clock frozen")
	for k in ["R","L","L","L","L","X","L","","RR","","LRX","S",""]:
		if not _until(game.GUESS): return
		var n:int=game.round_no
		_tick(21)
		_keys(k)
		for i in 420:
			if game.round_no!=n: break
			_tick()
		_check(game.round_no==n+1,"answered prompt "+str(n))
	if not _until(game.RECORD): return
	_check(t.heard.has(&"hide_fooled") and t.heard.has(&"says_perfect"),"believe her false position, then catch every trick")
	_keys("LX")
	if not _say(&"echo_more"): return
	_tick(248)
	_keys("R",63)
	_keys("LRX")
	if not _until(game.GRADE): return
	_check(game.signature=="LRLR" and game.spacing[2]-game.spacing[1]>1. and game.notes==game.signature,"keeps the player's pauses and keys")
	_keys("L")
	if not _until(game.RECORD): return
	_check(t.heard.has(&"echo_yes"),"heard the pause")
	_keys("LLRRX")
	if not _until(game.GRADE): return
	_check(game.notes=="LLLR" and game.signature=="LRLR","one altered note, original stays safe")
	_keys("R")
	if not _until(game.LISTEN,38.): return
	_check(t.heard.has(&"echo_caught") and t.heard.has(&"echo_save"),"called the bluff in her replay")
	var original:String=game.melody
	_keys("X")
	if not _until(game.LISTEN): return
	_check(game.melody==original and game.times.size()==original.length(),"request a replay without changing the phrase")
	var rounds:=0
	var budget:=0
	while t.parked.still<670. and rounds<120 and not bad and budget<42000:
		budget+=1
		_tick()
		if Audio.radio_left>0. or t.quiet>0. or game.delay>0. or game.answer!="": continue
		match game.phase:
			game.FIST:
				if Audio.radio_key in [&"fist_rock",&"fist_cheat",&"fist_last"]:
					_tick(25)
					_keys(["X","R","L"][game.hands.length()])
			game.BREAK:
				if t.heard.has(&"hush_give"):
					_tick(34)
					_keys("R")
			game.REST:
				_tick(155)
				_keys("X")
			game.QUESTION:
				_tick(25)
				_keys("R")
			game.SECRET:
				if not _say(&"wait_code"): return
				_tick(222)
				_keys("LRLR")
			game.LISTEN:
				if t.heard.has(&"wait_match"): break
				_tick(28)
				_keys(game._invert(game.melody) if rounds in [2,3] else game.melody,14)
				rounds+=1
	trace=false
	print("PARK FINISH seconds=",t.parked.still," rounds=",rounds," calls=",test.played.size()," full=",full)
	_check(t.heard.has(&"wait_me") and t.heard.has(&"tune_rev_win") and t.heard.has(&"tune_long"),"private answer, deliberate inversions and eight notes")
	_check(t.heard.has(&"fist_truth") and t.heard.has(&"fist_foul") and t.heard.has(&"fist_tie"),"three throws, including one deliberate lie")
	_check(t.heard.has(&"hush_story") and t.heard.has(&"hush_continue"),"wait until she concedes and answer")
	_check(t.parked.still>=600. and t.heard.has(&"wait_ten") and t.heard.has(&"wait_match"),"ten minutes of play and the original secret knock")
	_check(g.phase==g.Phase.RUNNING and g.speed==0. and g.arcade.energy==0. and not g.departed,"no launch, fuel consumption or forced timeout")
	var seen:={}
	for id in test.played: seen[id]=true
	_check(seen.size()==test.played.size(),"no repeated voiced line in the full stop")
	for i in 146: test.tick()
	Input.action_release("gas")
	_check(g.speed>50. and game.phase==game.CLOSED and t.heard.has(&"wait_go"),"drive straight out of the game")
	Input.action_press("brake")
	for i in 440:
		test._wait_park(1)
		if t.parked.still>=1.64: break
	Input.action_release("brake")
	_keys("LRLR")
	_check(_say(&"echo_name",4.),"recognise a signature on the next real stop")

func _variations() -> void:
	# Enter a round directly, then drive only via input edges. Check the
	# reaction that reached the speaker, not the prospective response.
	_free()
	_tick(60*71)
	_keys("X")
	_check(_say(&"knock_single"),"one knock needs another")
	for row in [[0,"L",&"hide_other"],[1,"B",&"hide_double"],[3,"R",&"hide_clever"],
			[4,"R",&"hide_early"],[6,"R",&"says_back"],[7,"R",&"says_hook"],
			[8,"R",&"says_two_bad"],[9,"X",&"says_me_bad"],[10,"LR",&"says_close"],
			[11,"",&"says_hold"],[12,"L",&"says_tricked"],[12,"",&"says_safe"],[12,"L",&"says_mutiny"]]:
		_free()
		game.round_no=row[0]
		game.phase=game.NEXT
		game.right_ear=3
		game.strikes=1
		if row[2]==&"says_mutiny": game.traps=2
		if row[2]==&"says_hold": Input.action_press("brake")
		if row[2]==&"hide_early": _tick(35)
		else: _until(game.GUESS)
		_keys(row[1])
		_check(_say(row[2]),"alternative response "+str(row[2]))
	_free()
	game.round_no=6
	game.phase=game.NEXT
	_check(_say(&"hide_none"),"offer non-spatial rules to struggling listeners")
	for side in ["L","R"]:
		_free()
		game.phase=game.RECORD
		if side=="L":
			_keys("LLRLLLRLR")
			_check(_say(&"echo_limit"),"limit the recorded pattern")
			test.wait_radio()
		else: _keys("RL")
		_keys("X")
		_until(game.GRADE)
		_keys(side)
		_check(_say(&"echo_no" if side=="R" else &"echo_ok"),"score first imitation "+side)
		if side=="R":
			_until(game.RECORD)
			_keys("RLX")
			_until(game.GRADE)
			_keys("L")
			_check(_say(&"echo_forgiven"),"let her get away with a swapped note")
	for mirrored in [false,true]:
		_free()
		game.signature="LRL"
		game.spacing.assign([0.,.26,.51])
		t.jokes[&"echo_name"]=true
		_tick(100)
		_keys("RLR" if mirrored else "LRL")
		_check(_say(&"echo_mirror" if mirrored else &"echo_name_again"),"familiar knock "+str(mirrored))
	_free()
	game.phase=game.LISTEN
	game.melody="LRR"
	game.times.assign([0.,.38,.82])
	_keys("RRL")
	_check(_say(&"tune_backwards"),"reversing order differs from inverting all notes")
	_until(game.LISTEN)
	_keys("LLL")
	_check(_say(&"tune_slow"),"simplify after two missed phrases")
	_until(game.LISTEN)
	_keys("LLL")
	_check(_say(&"tune_guess"),"guess with a single key")
	_until(game.LISTEN)
	var previous:String=game.melody
	_tick(60*31)
	_keys("X")
	_check(_say(&"tune_resume") and game.notes==previous,"resume same phrase after waiting")
	for key in ["L","X","B"]:
		_free()
		game.phase=game.QUESTION
		_keys(key)
		_check(_say({"L":&"wait_song","X":&"wait_neither","B":&"wait_both"}[key]),"private answer "+key)
		if key=="L":
			t.jokes[&"echo_save"]=true
			t.jokes[&"tune_teach"]=true
			t.jokes[&"wait_ask"]=true
			game.round_no=13
			t.parked.still=401.
			_tick(600)
			_keys("X")
			_check(_say(&"wait_later"),"remembers the driver who just wanted music")
	_free()
	game.signature="RLL"
	game.spacing.assign([0.,.3,.9])
	game.phase=game.SECRET
	t.jokes[&"wait_code"]=true
	_keys("LRL")
	_check(_say(&"wait_miss") and game.notes==game.signature,"offers original code after a mistaken reply")
	for keys in ["LLL","RRX","XXR"]:
		_free()
		game.phase=game.FIST
		if keys=="LLL":
			_tick(190)
			_keys("B")
			_check(_say(&"fist_both"),"two hands")
			_tick(340)
			_keys("S")
			_check(_say(&"fist_brake"),"fourth gesture")
		for i in 3:
			if not _say(game.THROWS[i][0]): break
			_tick(325 if keys=="LLL" and i==0 else 230)
			_keys(keys[i])
		_check(_say(&"fist_again",15.) and game.hands==keys,"three precommitted throws "+keys)
	for i in 3:
		_free()
		game.signature="LRR"
		game.spacing.assign([0.,.3,.9])
		game.phase=game.HUSH
		_tick([85,470,755][i])
		_keys("R")
		_check(_say([&"hush_soon",&"hush_trap",&"hush_try"][i]),"break silence at "+str(i))

# Skip only long silences here. The passive test also runs the whole clock.
func _at_mic(first:StringName) -> void:
	_begin()
	_tick(240)
	var mic=t.parked.mic
	for part in mic.SCENES:
		if part[1][0]==first:
			mic.away=part[0]-.2
			_say(first)
			return
		t.jokes[part[1][0]]=true
	_check(false,"unknown open mic scene")

func _listen_through() -> void:
	var e=g.encore
	var deck=Audio.decks[Audio.current]
	var duration:float=deck.stream.get_length()
	# Feed the same position samples the audio server sends in real time.
	# Wall-clock audio does not advance in sync with fast headless physics.
	e.position=duration-.25
	e.remaining=duration+1.6
	e._advance(.25,duration)
	_check(absf(e.remaining-duration-1.1)<.001,"a near-immediate wrap is only half a second of music")
	var before:float=e.remaining
	e._advance(.25,duration)
	e._advance(12.,duration)
	_check(e.remaining==before,"a frozen playhead and a seek contribute no listening time")
	g.ui.idle=14.99
	test._wait_park(2)
	_check(g.ui.page==&"demo" and e.follow==&"encore_full","the menu moving into its idle flyby keeps the date alive")
	e.position=0.
	for i in floori(duration): e._advance(i+1.,duration)
	e.step(g,1./60.)
	_check(Audio.menu_key==&"" and e.remaining>0.,"room after the final bar")
	e.remaining=0.
	e.step(g,1./60.)
	_check(Audio.menu_key==&"encore_full" and deck.playing,"one full listen, one surprised reply")
	test._wait_park(172)
	_check(Audio.menu_key==&"" and e.follow==&"encore_stay","a breath between the two takes")
	e.remaining=0.
	e.step(g,1./60.)
	_check(Audio.menu_key==&"encore_stay" and e.follow==&"","the quiet second line closes the conversation")
	test._wait_park(340)
	e.remaining=-duration
	e.step(g,1./60.)
	_check(Audio.menu_key==&"" and Audio.decks[Audio.current]==deck and deck.playing,"more loops leave her quiet and keep the music")
	# A real button leaves the automatic flyby. Stick drift does not.
	e.follow=&"encore_full"
	var stick:=InputEventJoypadMotion.new()
	stick.axis=JOY_AXIS_LEFT_X
	stick.axis_value=.08
	g._input(stick)
	_check(e.follow==&"encore_full","controller drift does not cancel listening")
	var key:=InputEventKey.new()
	key.physical_keycode=KEY_RIGHT
	key.pressed=true
	g._input(key)
	e.step(g,1./60.)
	_check(g.ui.page==&"menu" and e.follow==&"" and not Audio.menu_voice.playing,"player returns to the controls without a delayed confession")

func _next_day() -> void:
	# Reload from disk before finishing the chapter. No real profile or OS clock changes.
	const Date = preload("res://scripts/encore.gd")
	var saved=g.Profile.new()
	saved.path=g.profile.path
	saved.load_data()
	var day:Dictionary=saved.listening_date
	_check(day.get("song")=="rain" and day.get("cue",-1.)>=0. and day.get("cue",1e6)<Audio.sounds[&"rain"].get_length(),"saved the actual fourth chapter song and position before the finish")
	if day.is_empty(): return
	var now:=Date.local_stamp()
	var midnight:=now-now%86400
	_check(Date.line_for(midnight,midnight+86399)==&"" and Date.line_for(now,now-86400)==&"","same date and clock rollback leave the promise intact")
	_check(Date.line_for(midnight-3,midnight+1)==&"encore_midnight" and Date.line_for(midnight-86400,midnight)==&"encore_today" and Date.line_for(midnight-90000,midnight)==&"encore_late","midnight, next day and late arrivals use different takes")
	_check(Date.read({"song":"menu","agreed":1,"cue":1}).is_empty() and Date.read({"song":"drive","agreed":1,"cue":-9}).is_empty() and Date.read("invalid").is_empty(),"malformed song cannot select an arbitrary sound")
	day.agreed=now-86400
	saved.settings.music=0
	_check(not Date.new().start(saved) and not saved.listening_date.is_empty(),"muted music keeps the appointment")
	test.wait_radio()
	g.profile.listening_date=day
	g.home()
	_check(g.encore.start(g.profile),"yesterday's song replaces the opening theme")
	g._intro()
	test._wait_park(92)
	var deck=Audio.decks[Audio.current]
	_check(Audio.menu_key==&"encore_today" and deck.get_meta("sound")==&"rain","she calls from the opening film")
	g._finish_intro()
	_check(Audio.menu_key==&"encore_today" and Audio.decks[Audio.current]==deck and deck.playing,"skipping the film does not cut the voice or restart the track")
	test._wait_park(365)
	_check(Audio.menu_key==&"" and not Audio.menu_voice.playing and Audio.decks[Audio.current]==deck and deck.playing,"only music at the saved moment after her greeting")
	saved.load_data()
	_check(saved.listening_date.is_empty() and not Date.new().start(saved),"a second launch cannot replay the same date")
	_listen_through()
	g.begin_story(0,false,0.,431)
	_check(not g.encore.active and Audio.menu_left<=0. and Audio.decks[Audio.current].get_meta("sound")==g.story.music(),"countdown takes back the channel")

func _more_catches() -> void:
	# Held controls are not an unattended boat, even at speed zero.
	_begin()
	Input.action_press("brake")
	_tick(60*141)
	Input.action_release("brake")
	_check(not t.heard.has(&"open_name") and t.parked.mic.away==0.,"held brake is not absence")
	_at_mic(&"open_name")
	_tick(51)
	var left:float=Audio.radio_left
	var away:float=t.parked.mic.away
	g.pause_run()
	test._wait_park(235)
	g.resume_run()
	_check(absf(away-t.parked.mic.away)<.001 and absf(left-Audio.radio_left)<.001,"pause freezes both the take and absence")
	_keys("X")
	_check(_say(&"open_startle"),"one between-tick knock interrupts the call")

	_at_mic(&"open_song")
	_tick(124)
	_keys("R")
	if _say(&"open_yes_rule"):
		_tick(128)
		_keys("X")
		_check(_say(&"open_yes") and game.phase==game.CLOSED,"quick answer before she finishes explaining")
		_next_day()
	_at_mic(&"open_song")
	_tick(135)
	_keys("L")
	if _say(&"open_yes_rule"):
		_tick(295)
		_keys("R")
		_check(_say(&"open_no") and not t.jokes.has(&"open_yes") and g.profile.listening_date.is_empty(),"steering alone does not make a promise")
		test.wait_radio()
		t.private_channel(g.eclipse.ROLL+39.4)
		_check(not t.heard.has(&"open_dawn"),"no promise in the credits without a yes")

	for point in [
		[&"open_name",&"open_parking",212,"R",&"open_sir"],
		[&"open_spy",&"open_promise",261,"L",&"open_hide"],
		[&"open_spy",&"open_end",155,"R",&"open_tape"]]:
		_at_mic(point[0])
		if _say(point[1],28.):
			_tick(point[2])
			_keys(point[3])
			_check(_say(point[4]),"caught at "+str(point[1]))

func _open_mic() -> void:
	_more_catches()
	_begin()
	_tick(60*72)
	_tick(60*60)
	_check(not t.heard.has(&"open_name"),"music before the second check-in")
	_tick(60*658)
	_check(t.heard.has(&"open_choice") and t.heard.has(&"open_end"),"no-input stop reaches the private invitation and last aside")
	_check(not t.heard.has(&"open_gruff"),"does not invent a prior call")
	for early in [&"open_like",&"open_seat",&"open_bait"]:
		_check(not Audio.TOWER.has(early) and not Audio.sounds.has(early),"confession saved for the sunrise "+str(early))
	_check(game.phase==game.CLOSED and not t.heard.has(&"wait_ten") and not t.heard.has(&"open_yes"),"no minigame or invented response on a passive stop")
	var calls:int=Audio.plays
	_tick(60*150)
	_check(Audio.plays==calls,"no loops after the final aside")
	_keys("R")

	_at_mic(&"open_name")
	if _say(&"open_polite"):
		_tick(76)
		_keys("L")
		_check(Audio.radio_left==0. and not t.heard.has(&"open_practice"),"catches herself before making an excuse")
		if _say(&"open_practice"):
			_tick(159)
			_keys("R")
			_check(_say(&"open_teacher") and not t.heard.has(&"open_parking"),"interrupt the rehearsal and mark it")

	for side in ["L","R","early","S"]:
		_at_mic(&"open_swap")
		if not _say(&"open_turn"): continue
		_tick(65)
		_check(not "右" in Audio.radio_text,"the caption does not reveal the second turn")
		if side=="R": _tick(70)
		_keys("R" if side=="early" else side)
		var result:StringName={"L":&"open_turn_l","R":&"open_turn_r","early":&"open_swap_caught","S":&"open_keys"}[side]
		_check(_say(result),"reverse navigation "+side)


	_at_mic(&"open_song")
	if _say(&"open_choice"):
		_tick(69)
		_keys("L")
		if _say(&"open_yes_rule"):
			_tick(322)
			_keys("X")
			_check(_say(&"open_yes") and game.phase==game.CLOSED,"one boost accepts the invitation")
			test.wait_radio()
			t.private_channel(g.eclipse.ROLL+39.4)
			_check(t.heard.has(&"open_dawn"),"promise answered over the credits")
	_at_mic(&"open_spy")
	if _say(&"open_promise"):
		_tick(280)
		_keys("R")
		_check(_say(&"open_oops") and t.heard.has(&"open_since") and not t.heard.has(&"open_safe"),"breaks her own promise")

	_at_mic(&"open_swap")
	_tick(44)
	_keys("XX")
	_tick(220)
	_at_mic(&"open_swap")
	_tick(48)
	_keys("L")
	t.say(&"hit",true)
	_tick(180)
	_check(not t.heard.has(&"open_swap_caught") and Audio.radio_key==&"hit","navigation can preempt a delayed reply")

	g.begin_story(0,false,0.,431)
	game=t.games
	full=true
	test._wait_park(60*26)
	t.parked.mic.away=134.
	if _say(&"open_polite",19.):
		_tick(92)
		Input.action_press("gas")
		_tick(117)
		Input.action_release("gas")
		_check(g.speed>50. and t.heard.has(&"open_roll") and t.heard.has(&"open_gruff"),"real launch during the first chapter rehearsal")
	full=false

func run(owner) -> void:
	test=owner
	g=test.g
	t=test.t
	full=OS.get_cmdline_user_args().has("--park-long")
	Audio.cue.connect(_log)
	_long_stop()
	trace=false
	full=false
	Audio.cue.disconnect(_log)
	_variations()
	_open_mic()
	_free()
	_tick(120)
	_keys("XXXX",5)
	_check(_say(&"knock_rush"),"impatient knock")
	if _until(game.GUESS):
		_tick(60*33)
		_check(game.phase==game.REST and t.heard.has(&"tune_hush"),"leaving during hide-and-seek lets the song breathe")
		_keys("X")
		_check(_until(game.GUESS) and t.heard.has(&"hide_l"),"continue with a new clue")
	g.begin_story(4)
	g._launch()
	game=t.games
	test._wait_park(192)
	for i in 2:
		test._space(true)
		test._space(false)
		test._wait_park(12)
	test._wait_park(670)
