extends RefCounted
## One private channel per trip. The clock is driven by a stopped ship, even
## on the sea wall where the battle clock hasn't started. Never run in pause.
const ROUNDS := [
	[&"hide_r","R"],[&"hide_l","L"],[&"hide_stay","L"],[&"hide_lie","R"],
	[&"hide_run","L"],[&"hide_zero","X"],
	[&"says_left","L"],[&"says_right",""],[&"says_twice","RR"],
	[&"says_me",""],[&"says_chain","LRX"],[&"says_brake","S"],[&"says_done",""]
]
enum { CLOSED, NEXT, GUESS, RECORD, PLAY, GRADE, MORE, SAVE, PREP, LISTEN, REST, QUESTION, SECRET, FIST, HUSH, BREAK }
var phase:=CLOSED
var round_no:=0
var right_ear:=0
var strikes:=0
var good_rules:=0
var traps:=0
var directions:=""
var signature:=""
var spacing:Array[float]=[]
var second:=false
var difficulty:=3
var wins:=0
var misses:=0
var backwards:=false
var melody:=""
var pace:=.46
var song:=false
var resume_phrase:=false

# Local to this stop
var delay:=0.
var age:=0.
var answer:=""
var intervals:Array[float]=[]
var last_key:=-10.
var taps:=0
var notes:=""
var times:Array[float]=[]
var note_index:=0
var after_play:=0
var brake_held:=false
var too_soon:=false
var streak:=0

func leave() -> void:
	phase=CLOSED
	resume_phrase=false
	delay=0.
	taps=0
	notes=""
	age=0.
	last_key=-10.
	_reset()

func _reset() -> void:
	answer=""
	intervals.clear()
	too_soon=false
	age=0.

func _say(t,id:StringName) -> bool:
	if id==&"" or t.jokes.has(id): return false
	return t.parked._speak(t,id)

func _tone(ch:String,soft:=false) -> void:
	var db:=-4. if soft else .5
	if ch=="L" or ch=="B": Audio.play_once(&"knock_low",db)
	if ch=="R" or ch=="B": Audio.play_once(&"knock_high",db)

func _result(t,correct:bool,id:StringName) -> void:
	if not _say(t,id):
		Audio.play_once(&"knock_good" if correct else &"knock_bad",-3.)

func _invert(text:String) -> String:
	return text.replace("L","_").replace("R","L").replace("_","R")

func _read(edge:int) -> String:
	match edge&3:
		1: return "L"
		2: return "R"
		3: return "B"
	if edge&4: return "X"
	if edge&8: return "S"
	return ""

func _open(t,how:StringName) -> void:
	t.parked.line=&"done"
	_say(t,how)
	taps=0
	_reset()
	phase=NEXT
	delay=.74

func _door(t,key:String) -> bool:
	var p=t.parked
	if p.still<1.2: return false
	var now:float=p.still
	# A saved knock works before the first "where are you?" at a new stop.
	if not signature.is_empty() and key in ["L","R"]:
		if now-last_key>2.2: answer=""
		_tone(key,true)
		answer=(answer+key).right(signature.length())
		last_key=now
		taps=0
	if key=="X":
		if now-last_key>1.05: taps=0
		taps+=1
		last_key=now
		answer=""
	var gap:float=now-last_key
	if Audio.radio_left>0. or t.quiet>0.: return false
	if signature!="" and answer.length()==signature.length() and gap>.57 and gap<2.:
		if answer==signature or answer==_invert(signature):
			var id:=&"echo_mirror" if answer!=signature else (&"echo_name_again" if t.jokes.has(&"echo_name") else &"echo_name")
			_open(t,id)
			return true
		answer=""
	if taps>=2 and gap>.46 and gap<2.:
		var told:bool=t.jokes.has(&"knock_offer") or t.jokes.has(&"knock_idle")
		_open(t,&"knock_rush" if taps>=4 else (&"" if told else &"knock_secret"))
		return true
	if taps==1 and gap>1.65 and p.line in [&"knock_offer",&"knock_idle"]:
		taps=0
		return _say(t,&"knock_single")
	if taps>0 and gap<1.65: return true
	if t.jokes.has(&"knock_offer") or t.jokes.has(&"knock_idle") or round_no>0: return false
	if p.line==&"idle_quiet":
		if p.silence>33.: return _say(t,&"knock_idle")
	elif p.line in [&"idle_left",&"idle_right",&"idle_both",&"idle_wiggle",&"idle_fix",&"idle_tap",&"idle_taps",&"idle_brake",&"idle_late",&"idle_same",&"idle_opposite",&"idle_wrong_pedal",&"idle_inch"]:
		if p.silence>5.3: return _say(t,&"knock_offer")
	elif p.line==&"" and p.still>18. and p.silence>5.: return _say(t,&"knock_offer")
	return false

func _next(t,held:int) -> void:
	# Rejoining after a launch skips previously transmitted questions.
	while round_no<ROUNDS.size() and t.jokes.has(ROUNDS[round_no][0]): round_no+=1
	if round_no>=ROUNDS.size():
		if not t.jokes.has(&"echo_teach") or signature=="" or (not t.jokes.has(&"echo_save") and not t.jokes.has(&"echo_cheat")):
			second=signature!=""
			_say(t,&"echo_retry" if second else &"echo_teach")
			phase=RECORD
			_reset()
		else:
			phase=PREP
		return
	if round_no==0 and _say(t,&"hide_rules"): return
	if round_no==5 and _say(t,&"hide_mid"): return
	if round_no==6:
		if right_ear<=1 and _say(t,&"hide_none"): return
		if _say(t,&"says_rules"): return
	var prompt:StringName=ROUNDS[round_no][0]
	if _say(t,prompt):
		_reset()
		phase=GUESS
		brake_held=prompt==&"says_brake" and (held&8)!=0

func _hide_reply(t,id:StringName,correct:bool) -> StringName:
	if correct: right_ear+=1
	if answer=="B": return &"hide_double"
	if too_soon: return &"hide_early"
	if id==&"hide_lie": return &"hide_clever" if correct else &"hide_fooled"
	if id==&"hide_zero" and correct: return &"hide_center"
	if directions.ends_with("LLL") or directions.ends_with("RRR"): return &"hide_camp"
	if not correct and not t.jokes.has(&"hide_other"): return &"hide_other"
	if correct and not t.jokes.has(&"hide_found"): return &"hide_found"
	return &""

func _rule_reply(id:StringName,target:String,correct:bool) -> StringName:
	if not correct: strikes+=1
	if target=="" and not correct: traps+=1
	if target!="" and correct: good_rules+=1
	match id:
		&"says_right": return &"says_wait" if correct else &"says_hook"
		&"says_twice":
			if answer=="R": return &"says_two_bad"
		&"says_me":
			if not correct: return &"says_me_bad"
		&"says_chain":
			if answer=="LR": return &"says_close"
			if correct: return &"says_fast"
		&"says_brake":
			if brake_held and answer=="": return &"says_hold"
		&"says_done":
			if strikes==0: return &"says_perfect"
			if traps==3 and good_rules==0: return &"says_mutiny"
			return &"says_safe" if correct else &"says_tricked"
	if target in ["L","RR"] and _invert(target)==answer: return &"says_back"
	return &""

func _guess(t,key:String,dt:float) -> void:
	var prompt:StringName=ROUNDS[round_no][0]
	var target:String=ROUNDS[round_no][1]
	var hide:=round_no<6
	var now:float=t.parked.still
	if Audio.radio_left>(.48 if hide else 1.15):
		if key!="" and prompt==&"hide_run":
			too_soon=true
			answer=key
			last_key=now
		return
	if key!="" and answer.length()<5:
		answer+=key
		last_key=now
	if Audio.radio_left>0. or t.quiet>0.: return
	age+=dt
	if hide and answer=="":
		if age>25.: _rest(t)
		return
	if answer!="" and now-last_key<(.72 if answer.length()>=target.length() else 1.52): return
	if answer=="" and age<(3. if target=="" else 5.): return
	if hide:
		answer=answer[-1]
		directions+=answer
	var correct:=answer==target or (brake_held and answer=="")
	var reply:=_hide_reply(t,prompt,correct) if hide else _rule_reply(prompt,target,correct)
	_result(t,correct,reply)
	round_no+=1
	phase=NEXT
	delay=1.65 if round_no in [3,6,9,13] else .76
	_reset()

func _play(pattern:String,offsets:Array[float],then:int) -> void:
	notes=pattern
	times=offsets.duplicate()
	note_index=0
	age=-.44
	after_play=then
	phase=PLAY
	answer=""

func _playback(dt:float) -> void:
	age+=dt
	if note_index<notes.length():
		if age>=times[note_index]:
			_tone(notes[note_index])
			note_index+=1
		return
	if age<times[-1]+(.18 if after_play==LISTEN else .7): return
	phase=after_play
	_reset()

func _record(t,key:String) -> void:
	var now:float=t.parked.still
	if key in ["L","R"]:
		if answer.length()>=8:
			_say(t,&"echo_limit")
			return
		_tone(key,true)
		intervals.append(0. if answer=="" else intervals[-1]+clampf(now-last_key,.10,1.5))
		answer+=key
		last_key=now
	elif key=="X":
		if answer.length()<2:
			_result(t,false,&"echo_more")
			return
		if not second:
			signature=answer
			spacing=intervals.duplicate()
		else:
			var i:=floori(answer.length()*.5)
			answer=answer.left(i)+_invert(answer[i])+answer.substr(i+1)
		_play(answer,intervals,GRADE)

func _grade(t,key:String,dt:float) -> void:
	if age==0.:
		_say(t,&"echo_cheat" if second else &"echo_ask")
		age=dt
		return
	if key in ["L","R","B"]:
		answer=key
		last_key=t.parked.still
	if answer=="" or t.parked.still-last_key<.72: return
	if second:
		_say(t,&"echo_caught" if answer=="R" else &"echo_forgiven")
		phase=SAVE
	elif answer=="R":
		_say(t,&"echo_no")
		_play(signature,spacing,MORE)
	else:
		var hesitation:=false
		for j in range(1,spacing.size()):
			if spacing[j]-spacing[j-1]>.85: hesitation=true
		_say(t,&"echo_yes" if hesitation else &"echo_ok")
		phase=MORE
	delay=.84

func _rest(t) -> void:
	resume_phrase=phase==LISTEN
	_say(t,&"tune_hush")
	phase=REST
	_reset()

func _prepare(t) -> void:
	if not t.jokes.has(&"echo_save") and _say(t,&"echo_save"): return
	if _say(t,&"tune_teach"): return
	if t.parked.still>=600. and not t.jokes.has(&"wait_ten") and signature!="":
		_say(t,&"wait_ten")
		phase=SECRET
		_reset()
		return
	if streak>=4 and t.parked.still>=175. and _say(t,&"wait_ask"):
		phase=QUESTION
		_reset()
		return
	if song and t.parked.still>385. and _say(t,&"wait_later"): return
	if streak>=13 and _say(t,&"fist_rules"):
		phase=FIST
		_reset()
		return
	if streak>=26 and _say(t,&"hush_bet"):
		phase=HUSH
		_reset()
		return
	# Local, deterministic sequence. No consumption of the road generator's RNG.
	streak+=1
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash(signature)+streak*7919
	var next:=""
	while next=="" or next==melody or next.count("L") in [0,difficulty]:
		next=""
		for i in difficulty: next+="L" if rng.randi()&1 else "R"
	melody=next
	intervals.clear()
	for i in difficulty:
		intervals.append(0. if i==0 else intervals[-1]+pace*(1.48 if i%3==0 else rng.randf_range(.89,1.15)))
	_play(melody,intervals,LISTEN)

func _listen(t,key:String,dt:float) -> void:
	age+=dt
	if key=="X":
		_say(t,&"tune_again")
		_play(melody,times,LISTEN)
		return
	if key in ["L","R"] and answer.length()<melody.length():
		answer+=key
		last_key=t.parked.still
		age=0.
		_tone(key,true)
	if age>26.:
		_rest(t)
		return
	if answer.length()<melody.length() or age<.7: return
	var reverse:=answer==_invert(melody)
	var correct:=answer==melody or reverse
	var line:StringName
	if correct:
		misses=0
		wins+=1
		if reverse:
			line=&"tune_rev_win" if backwards else &"tune_rev"
			backwards=true
		elif difficulty==8: line=&"tune_long"
		elif wins==1: line=&"tune_right"
		elif difficulty==3 and wins==2: line=&"tune_next"
		if wins%2==0:
			difficulty=mini(8,difficulty+1)
			pace=maxf(.29,pace-.026)
	else:
		misses+=1
		wins=0
		var undo:=""
		for ch in melody: undo=ch+undo
		if answer==undo: line=&"tune_backwards"
		elif answer.count("L") in [0,answer.length()]: line=&"tune_guess"
		if misses>=2:
			misses=0
			difficulty=maxi(3,difficulty-1)
			pace=minf(.62,pace+.12)
			line=&"tune_slow"
	_result(t,correct,line)
	delay=1.24 if streak%4 else 2.68
	phase=PREP
	answer=""

func _personal(t,key:String) -> void:
	if phase==QUESTION:
		if key!="":
			if answer+key in ["LR","RL"]: answer="B"
			elif answer!="B": answer=key
			last_key=t.parked.still
		if answer=="" or t.parked.still-last_key<.8: return
		song=answer=="L"
		_say(t,{"L":&"wait_song","B":&"wait_both","R":&"wait_me"}.get(answer,&"wait_neither"))
		phase=REST if song else PREP
		delay=1.35
		_reset()
		return
	if _say(t,&"wait_code"): return
	if key in ["L","R"] and answer.length()<signature.length():
		_tone(key,true)
		answer+=key
		last_key=t.parked.still
	if key=="X" or (answer!="" and t.parked.still-last_key>(.85 if answer.length()==signature.length() else 3.)):
		_say(t,&"wait_match" if answer==signature else &"wait_miss")
		_play(signature,spacing,PREP)

# Her hand is fixed before the prompt. The middle throw is a deliberate lie.
const THROWS:=[
	[&"fist_rock",&"fist_cut",&"fist_draw",&"fist_truth"],
	[&"fist_cheat",&"fist_read",&"fist_foul",&"fist_paper"],
	[&"fist_last",&"fist_tie",&"fist_win",&"fist_loss"]
]
var hands:=""
var bait:=0
var breath:=false

func _fist(t,key:String) -> void:
	if hands.length()==3:
		if hands[0]==hands[1] and hands[1]==hands[2] and _say(t,&"fist_stuck"): return
		_say(t,&"fist_again")
		phase=PREP
		return
	var row:Array=THROWS[hands.length()]
	if _say(t,row[0]):
		_reset()
		return
	if key!="" and answer=="":
		answer=key
		last_key=t.parked.still
	if answer=="" or t.parked.still-last_key<.71: return
	if answer in ["B","S"]:
		_result(t,false,&"fist_both" if answer=="B" else &"fist_brake")
	else:
		_say(t,row["LRX".find(answer)+1])
		hands+=answer
		delay=.85
	_reset()

func _hush(t,key:String,dt:float) -> void:
	age+=dt
	# Two familiar knocks aren't technically speaking. Give the player the
	# win if Lan has already started talking, even during the opening breath.
	if bait<2 and age>=5.8+spacing[bait]:
		_tone(signature[bait])
		bait+=1
	if key!="":
		last_key=t.parked.still
		answer=key
		phase=BREAK
	elif age>=11. and not breath:
		breath=true
		Audio.play_once(&"knock_breath",2.)
	elif age>15.4:
		_say(t,&"hush_give")
		phase=BREAK

func _break_silence(t,key:String) -> void:
	if t.jokes.has(&"hush_give"):
		if answer=="" and key!="":
			answer=key
			last_key=t.parked.still
		if answer=="" or t.parked.still-last_key<.83: return
		if _say(t,&"hush_back"): return
		if _say(t,&"hush_story"): return
	elif t.parked.still-last_key<.73: return
	elif _say(t,&"hush_soon" if bait==0 else (&"hush_try" if breath else &"hush_trap")): return
	_say(t,&"hush_continue")
	phase=REST
	_reset()

func step(t,dt:float,held:int,edge:int) -> bool:
	var key:=_read(edge)
	if phase==CLOSED: return _door(t,key)
	if phase==GUESS:
		_guess(t,key,dt)
		return true
	if phase==PLAY and after_play==LISTEN and note_index==notes.length() and key!="":
		phase=LISTEN
		_reset()
	if Audio.radio_left>0. or t.quiet>0.:
		# Steering just before the end of an invitation still counts.
		if Audio.radio_left<.42:
			if phase==RECORD and key in ["L","R"]: _record(t,key)
			elif phase in [QUESTION,GRADE,FIST,BREAK] and key!="":
				answer=key
				last_key=t.parked.still
			elif phase==SECRET and t.jokes.has(&"wait_code") and key in ["L","R"] and answer.length()<signature.length():
				answer+=key
				last_key=t.parked.still
				_tone(key,true)
		return true
	if delay>0.:
		delay-=dt
		return true
	match phase:
		NEXT: _next(t,held)
		RECORD: _record(t,key)
		PLAY: _playback(dt)
		GRADE: _grade(t,key,dt)
		MORE:
			_say(t,&"echo_retry")
			second=true
			_reset()
			phase=RECORD
		SAVE:
			_say(t,&"echo_save")
			delay=1.5
			phase=PREP
		PREP: _prepare(t)
		LISTEN: _listen(t,key,dt)
		REST:
			if key=="X":
				if resume_phrase:
					resume_phrase=false
					_say(t,&"tune_resume")
					_play(melody,times,LISTEN)
				else: phase=NEXT if round_no<ROUNDS.size() else PREP
		QUESTION,SECRET: _personal(t,key)
		FIST: _fist(t,key)
		HUSH: _hush(t,key,dt)
		BREAK: _break_silence(t,key)
	return true
