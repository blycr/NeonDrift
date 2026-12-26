extends Node
var mode:String
@onready var g=get_parent()
@onready var t=g.tower
var failures:=0
var checks:=0

func check(ok:bool,label:String) -> void:
	checks+=1
	if not ok:
		print("FAIL ",label)
		failures+=1

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	g.begin_story(0,false,0.,431)
	g._enter(g.Phase.RUNNING)
	g.set_physics_process(false)
	g.speed=132.
	g.elapsed=42.
	g.distance=12500.
	g.story.preview=0.
	g.arcade.shields=3
	t.quiet=0.
	t.damage_age=99.
	Audio.silence()
	Audio.voice_enabled=true
	g.events.schedule.clear()
	t.outer.cues.clear()
	t.jokes.clear()
	for id in Audio.TOWER:
		if String(id).begins_with("play_"):
			check(Audio.sounds.has(id) and Audio.call_length(id)>.45,str(id))
	for before in range(1,7):
		for after in range(1,7):
			if before==after: continue
			t.live=t.RaceRadio.new()
			t.live.rank=before
			g.traffic.rank=after
			t.live._change(t,g.distance,after)
			check(t.live.pending!=&"" and t.live.expected==after and t.live._valid(t),"%d -> %d"%[before,after])
			var line=t.RaceRadio.rank_line(before,after)
			check(t._position_matches(line),"current "+str(line))
			g.traffic.rank=before
			check(not t.live._valid(t),"stale "+str(after))
			check(not t._position_matches(line),"stale at microphone "+str(line))
	t.live=t.RaceRadio.new()
	t.live.rank=2
	g.traffic.rank=3
	t.live.step(t,g.distance,.01)
	g.elapsed+=.7
	t.live.step(t,g.distance,.7)
	check(Audio.radio_key==&"play_down3","rank broadcast "+str(Audio.radio_key))
	var r=t.scene_calls
	g.arcade.reward(&"air",g.distance,0.)
	check(r.candidate==&"","shared cooldown")
	Audio.silence()
	g.elapsed+=15.
	t.quiet=0.
	for i in 5: g.arcade.reward(&"air",g.distance,0.)
	check(r.candidate==&"play_air","gem "+str(r.candidate))
	g.elapsed+=.55
	r.step(t,g.distance)
	check(Audio.radio_key==&"play_air","pickup playback "+str(Audio.radio_key))
	g.elapsed+=15.
	Audio.silence()
	t.quiet=0.
	r.event(t,&"reward",&"cell",5.)
	check(r.candidate==&"","common pickup cooldown")
	r.event(t,&"launch",&"hauler",0.)
	r.event(t,&"reward",&"cell",5.)
	check(r.candidate==&"play_jump","launch beats pickup")
	g.elapsed+=2.
	r.step(t,g.distance)
	check(r.candidate==&"","expired")
	var e=g.traffic.rivals[0]
	e.live=true
	e.active=true
	e.s=g.distance+35.
	e.x=g.pilot.lateral
	e.block_x=e.x
	e.block_left=1.
	r.step(t,g.distance)
	check(r.candidate==&"play_block","blocking")
	e.block_left=0.
	g.elapsed+=.2
	r.step(t,g.distance)
	check(r.candidate==&"","block cleared")
	g.elapsed+=3.
	r.step(t,g.distance)
	Audio.voice_enabled=false
	r.event(t,&"reward",&"kill",0.)
	check(r.candidate==&"","mute")
	Audio.voice_enabled=true
	t.jokes.clear()
	r=t.SceneRadio.new()
	g.pilot.upper=false
	r.event(t,&"reward",&"upper",14.)
	check(r.candidate==&"","gate reward cannot announce a high road")
	for source in [&"air",&"cargo",&"cell",&"gate",&"near",&"kill",&"slam",&"apex",&"upper",&"tide",&"armed",&"repair",&"surplus",&"shift_near"]:
		g.pilot.upper=source==&"upper"
		r=t.SceneRadio.new()
		r.event(t,&"reward",source,5.)
		check(r.candidate!=&"","reward "+str(source))
	for action in [&"push",&"breaktruck",&"breakwall",&"breaklaser",&"portal",&"bar",&"pulse",&"fly",&"tight",&"over",&"turn",&"sky",&"side",&"low",&"hull",&"catapult",&"loaded",&"echo"]:
		r=t.SceneRadio.new()
		r.event(t,&"scene",action,0.)
		check(r.candidate==StringName("play_"+String(action)),"scene "+str(action))
	for i in 10:
		g.night.mode=i
		g.night.cursor=0
		g.night.early=false
		t.scene_calls=t.SceneRadio.new()
		g.night._miss()
		check(t.scene_calls.candidate==StringName("play_lose"+str(i)),"night miss "+str(i))
		t.scene_calls=t.SceneRadio.new()
		g.night._award(0)
		check(t.scene_calls.candidate==StringName("play_win"+str(i)),"night win "+str(i))
	_combinations()
	print("SCENE TEST checks=",checks," failures=",failures)
	get_tree().quit(int(failures>0))

func _combinations() -> void:
	var n=g.night
	n.race=0
	n.u=870.
	n.cursor=0
	n.hits=1
	n.missed=false
	var seen:={}
	for i in 64:
		n.voice.reset(0)
		n.voice.rng.seed=i+1
		t.scene_calls=t.SceneRadio.new()
		t.scene_calls.offer(t,&"win0",4)
		n.voice.beat(n,true,false)
		seen[n.voice.pending]=true
		check(n.voice.pending in n.voice.FIRST and t.scene_calls.candidate==&"","single fuse reply")
	check(seen.size()==n.voice.FIRST.size(),"every first fuse variant")
	for i in 10:
		n.mode=i
		n.voice.reset(i)
		n.u=-1.
		for hit in [false,true]:
			n.missed=not hit
			g.eclipse.salvage=1. if i>=8 else -1.
			for seed_id in 12:
				n.voice.reset(i)
				n.voice.rng.seed=seed_id+7
				t.scene_calls=t.SceneRadio.new()
				var r=t.scene_calls
				r.offer(t,StringName(("win" if hit else "lose")+str(i)),4)
				check(r._valid(t),"current result")
				n.missed=hit
				check(not r._valid(t),"opposite result")
				n.missed=not hit
				n.voice.beat(n,hit,false)
				check(r.candidate==&"" or n.voice.pending==&"","no double answer")
	var r=t.SceneRadio.new()
	g.eclipse.salvage=-1.
	g.eclipse.armed=true
	g.eclipse.fired=false
	g.eclipse.charge=0.
	g.eclipse.period=3.
	g.eclipse.beat=0.
	g.throttle=true
	r.offer(t,&"armed")
	check(r._valid(t),"prompt in time")
	g.eclipse.charge=.1
	check(not r._valid(t),"no prompt during counterattack")
	g.eclipse.charge=0.
	g.eclipse.beat=2.9
	check(not r._valid(t),"no late prompt")
	r.offer(t,&"cargo",2)
	Audio.speak(&"gold")
	check(not r._valid(t),"no stale pickup after fork instructions")
