extends Node
## Launch with --chapter 5 --demo -- --check=solar_solo or --story --demo -- --check=solar_film.
var mode: String
@onready var g=get_parent()
@onready var b=g.eclipse
var tick:=0
var pool:=0
var showed:=false
var contacts:=0
var n:=0
var moments:={}
var retry:=0
var stage:=0
var escapes:=0
var paused:=0
var previous:=""
var end_page:=0
var kills:=0
var peak_camera:=0.
var tracking_frames:=0
var last_chapter:=-1
var fly_frames:=0
var phase_frames:=[0,0]
var seen_intro:=false

func require(ok:bool,why:String) -> void:
	if ok:return
	push_error("FAIL %s at %d"%[why,tick])
	get_tree().quit(1)
	set_physics_process(false)
	set_process(false)

func _ready() -> void:
	pool=get_tree().get_node_count()
	g.arcade.event.connect(_event)
	Audio.cue.connect(_hear)
	if mode=="solar_fair": fair()
	if mode=="solar_retry":
		g.begin_story(4)
		g.story.checkpoint.score=32450
		g.story.checkpoint.time=295.
		g.start_run()

func _hear(key:StringName) -> void:
	if String(key).begins_with("radio_"): print("DIALOGUE ",key," frame=",tick)
func _event(k:StringName,id:StringName,_s:float,_x:float,_v:float) -> void:
	if k==&"damage":contacts+=1
	if k==&"lance":
		kills+=1
		print("HIT ",kills," ",id," frame=",tick)

func fair() -> void:
	g.set_physics_process(false)
	var least:=5
	var window:=99.
	var scans:=0
	var waves:=0
	var rng:=RandomNumberGenerator.new()
	rng.seed=32587
	for i in 1200:
		b.take=(i/60)%6
		b.phase=i%3
		b.round_in_phase=(i/3)%5
		g.pilot.lateral=rng.randf_range(-8.57,8.57)
		b._next_wave()
		waves+=1
		var safe_clock:bool=b.ring_time-b.CONTACT>2.7 and b.period>b.ring_time+b.FLIGHT+0.7 and absf(b.gate_x)<=8.41
		require(safe_clock,"cadence")
		if not safe_clock:return
		var t:=0.
		var before:=0.
		var lock_at:=0.
		var dt:float=1./[30.,60.,120.,144.][(i/15)%4]
		var clock:float=b.CONTACT
		var missile:bool=b.attack in [b.Attack.LOCK_ON,b.Attack.HELIX]
		while t<=clock+.11:
			if missile and before<b.LOCK and t>=b.LOCK:
				b.victim=rng.randi_range(-2,2)*4.2
				lock_at=t
			b._targets(t)
			var free:=0
			for j in 5:
				if b.gap((j-2)*4.2)>0.:free+=1
			least=mini(least,free)
			scans+=1
			if before<clock and t>=clock: window=minf(window,t-lock_at)
			before=t
			t+=dt
	require(least>=2 and window>=1.5-.0001,"insufficient lanes or warning")
	if least<2 or window<1.5-.0001:return
	print("PASS SOLAR FAIR waves=",waves," frames=",scans," lanes=",least," min seconds=",window)
	get_tree().quit()

func _key(key:Key) -> void:
	var ev:=InputEventKey.new()
	ev.set_meta("replay",true)
	ev.physical_keycode=key
	ev.pressed=true
	g._input(ev)
	ev.pressed=false
	g._input(ev)

func _retry() -> void:
	if stage==0:
		if tick==4:
			_key(KEY_ENTER)
			require(b.age>=7.,"intro skip")
		if tick==15:
			_key(KEY_ESCAPE)
			paused=int(b.beat*1000.)
		if tick==49:
			require(g.phase==g.Phase.PAUSED and paused==int(b.beat*1000.),"pause freeze")
			_key(KEY_ENTER)
		if b.missed>=1 and g.phase==g.Phase.RUNNING:
			if tick%103==0:g.arcade.damage(&"eclipse",g.distance,0.,0.)
		if g.ui.page==&"retry":
			require(Audio.heard.has(&"radio_13"),"crash radio")
			retry+=1
			_key(KEY_R)
			require(b.replay_intro and b.hp==15 and g.arcade.shields==3 and g.arcade.energy==0. and g.story.total==32450 and g.story.seconds==295. and g.distance==40000. and not g.arcade.destroyed,"retry snapshot")
			_key(KEY_SPACE)
			if retry==10: stage=1
	elif stage==1:
		b.death=b.DRIFT+.17
		g._enter(g.Phase.ENDING)
		g.ui.open(&"ending")
		b.can_skip=false
		_key(KEY_SPACE)
		require(g.phase==g.Phase.ENDING,"first play skip")
		b.can_skip=true
		_key(KEY_SPACE)
		require(g.ui.page==&"summary","replay skip")
		_key(KEY_ESCAPE)
		require(g.ui.page==&"menu","summary exit")
		require(get_tree().get_node_count()==pool and Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)==0,"pool")
		print("PASS ECLIPSE RETRY x",retry," contacts=",contacts," missed gates, snapshot, pause, skip, nodes=",pool)
		get_tree().quit()

# Drive the same title and chapter menus used by a player. The solo smoke
# requires a previously earned profile, never a synthetic unlock.
func _boot() -> void:
	if g.phase==g.Phase.INTRO:
		if g.video and g.video.stream_position>8.: seen_intro=true
	elif stage==0 and g.ui.page==&"menu" and g.ui.age>=2.52:
		require(seen_intro and g.video==null,"cinematic playback")
		pool=get_tree().get_node_count()
		if mode=="solar_smoke":
			require(g.profile.unlocked==5 and g.profile.cleared and g.profile.save(),"save")
			var loaded=g.Profile.new()
			loaded.path=g.profile.path
			loaded.load_data()
			require(loaded.cleared and loaded.story_best==g.profile.story_best and loaded.unlocked==5,"load")
			print("PROFILE verified ",ProjectSettings.globalize_path(loaded.path)," best=",loaded.story_best)
		stage=1
		_key(KEY_ENTER)
	elif stage==1 and g.ui.page==&"chapters":
		if mode=="solar_smoke" and g.ui.index<8 and g.ui.age>.28+.17*g.ui.index:
			_key(KEY_RIGHT)
		elif g.ui.age>=2.02:
			stage=2
			_key(KEY_ENTER)
			require(g.demo and g.story.active and g.story.first==(4 if mode=="solar_smoke" else 0),"menu start")
	elif mode=="solar_smoke" and g.boss() and b.age>=16.65:
		require(kills>=1 and Audio.misses==0 and contacts==0,"smoke gameplay")
		for cue in [&"menu",&"ui_move",&"ui_select",&"boss",&"engine",&"wind",&"radio_07",&"radio_08",&"overflight"]:
			require(Audio.heard.has(cue),"audio "+cue)
		print("PASS SOLAR smoke frames=",tick," missiles=",b.warnings," contacts=",contacts," hits=",kills," audio=",Audio.heard.size())
		set_process(false)
		Audio.finish_capture()
	elif tick>2200 and mode=="solar_smoke": require(false,"smoke timeout")

func _process(_dt:float) -> void:
	tick+=1
	if mode=="solar_fair": return
	if mode=="solar_loss":
		# The unattended manual chapter must lose naturally. Wait for the entire
		# tower call, including its sign-off, before retiring MovieWriter audio.
		if tick==3012:
			require(g.ui.page==&"retry" and g.arcade.destroyed and contacts==4,"manual loss")
			require(Audio.heard.get(&"radio_13",0)==1 and Audio.radio_left<=0.,"last transmission")
			print("PASS SOLAR LOSS frame=",tick," contacts=",contacts," radio=13")
			set_process(false)
			Audio.finish_capture()
		return
	if mode=="solar_retry":
		_retry()
		return
	require(not g.arcade.destroyed,"crash")
	if g.ui.page!=previous:
		previous=g.ui.page
		print("PAGE ",previous," frame=",tick)
	if g.film_auto and not showed: _boot()
	if g.story.active and g.story.chapter!=last_chapter:
		last_chapter=g.story.chapter
		print("ENTER chapter=",last_chapter+1," frame=",tick)
	if g.boss():
		if b.salvage>=0.:
			require(b.raid<0. and not b.armed and b.phase in [1,2] and g.night.mode==b.phase+7,"separate armour phases")
			phase_frames[b.phase-1]+=1
		if b.raid>=0.:
			fly_frames+=1
			require(b.count==0 and not b.fired and b.change==0.,"overlap")
		require(b.min_free>=2 and b.warning_min>=1.5,"unfair")
		if b.death>=0. and b.death<8.9: require(Audio.decks[Audio.current].playing and Audio.heard.has(&"ending"),"music through impact")
		if b.death>=b.FILM and b.death<b.DAWN:
			tracking_frames+=1
			peak_camera=maxf(peak_camera,absf(g.camera.position.x))
			require(peak_camera<=9.51,"lens beyond causeway rails")
		if b.death>b.DAWN+.5:require(Audio.heard.has(&"ending"),"ending")
		if g.ui.page==&"summary" and not showed:
			showed=true
			end_page=tick
			require(g.story.rows.size()==5-g.story.first and kills==b.HP and b.hp==0 and b.missed==0,"victory")
			require(Audio.misses==0,"bank")
			require(b.passes==2 and fly_frames>=690,"raid schedule")
			require(phase_frames[0]>=1499 and phase_frames[1]>=1499,"two 25 second armour phases")
			require(g.night.hits==10 and g.night.feats==1023,"all ten distinct contacts")
			require(g.elapsed>=120. and g.elapsed<=300.,"full throttle boss duration")
			print("RAIDS ",b.passes," clear frames=",fly_frames)
			require(tracking_frames>=539 and contacts==0,"track or contact")
			print("CAMERA dolly frames=",tracking_frames," peak lateral=",peak_camera)
			for i in range(6 if g.story.first==4 else 0,12):
				if i not in [1,2,5]: require(Audio.heard.get(Audio.RADIO[i],0)==1,"missing line "+str(i+1))
			for id in Audio.COMBAT: require(Audio.heard.has(id),"missing effect "+id)
			print("SUMMARY frame=",tick," score=",g.story.total," time=",g.story.seconds," rows=",g.story.rows.size()," contacts=",contacts," free=",b.min_free," warning=",b.warning_min," frames tested=",b.collision_tests)
	if showed and g.ui.page==&"menu":
		n+=1
		if n==184:
			require(get_tree().get_node_count()==pool and Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)==0,"stability")
			print("PASS SOLAR film frames=",tick," summary=",end_page," contact=",contacts," crash=0 nodes=",pool," orphan=0")
			set_process(false)
			Audio.finish_capture()
	if tick>145000:require(false,"timeout")
