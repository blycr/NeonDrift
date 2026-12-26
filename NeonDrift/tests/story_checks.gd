extends Node
var mode: String
@onready var game = get_parent()
const Book = preload("res://scripts/story.gd")
const Track = preload("res://scripts/track.gd")
var tick := 0
var clock := 0
var last := 0
var transition := false
var worst := 0.
var edge_peak := 0.
var previous := -1
var shot := ""
var saved := {}
var minimum := 5
var spacing := 1e6
var warning := 1e6
var hits := 0
var samples := PackedFloat64Array()
var edges := PackedFloat64Array()
var draws := 0
var edge_maxima: Array[float] = []
var pre_draw := 0
var post_draw := 0
var pipeline_count := 0
var first_nodes := 0
var peak_detail := ""
var retry_count := 0
var last_page := &""
var entered := 0
var chapter_starts := {}
var count := 0
var max_racers := 0
var shot_id := 0
var previous_s := 0.
var last_gate := false
var last_pts := 0

func _ready() -> void:
	if DisplayServer.get_name()!="headless": RenderingServer.frame_post_draw.connect(capture)
	game.arcade.event.connect(event)
	if mode=="story_score":
		set_physics_process(false)
		call_deferred("_score")
		return
	if mode=="story_music_routes":
		set_physics_process(false)
		call_deferred("_music_routes")
		return
	if mode=="story_first_drive":
		set_physics_process(false)
		call_deferred("_first_drive")
		return
	if mode=="story_slots":
		set_physics_process(false)
		call_deferred("_slots")
		return
	if mode=="story_perf":
		RenderingServer.frame_pre_draw.connect(func(): pre_draw = Time.get_ticks_usec())
		RenderingServer.frame_post_draw.connect(func(): post_draw = Time.get_ticks_usec())
		first_nodes = get_tree().get_node_count()
	if mode=="story_fair":
		stress()
		return
	if mode in ["story_play","story_read"]:
		game.profile.path = "user://earned.json"
		if mode=="story_play":
			for suffix in ["",".bak",".tmp"]:
				var file: String = game.profile.path+suffix
				if FileAccess.file_exists(file): DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
		game.profile.load_data()
	if mode=="story_retry": game.begin_story(0,true)
	if mode=="story_storage": storage()
	if mode=="story_menu":
		# New test profile only. Exercise a populated selector in a separate test.
		press(KEY_DOWN)
		press(KEY_UP)

func require(ok: bool, why: String) -> void:
	if not ok:
		push_error("FAIL "+why+" frame="+str(clock)+" s="+str(game.distance))
		get_tree().quit(1)
		set_physics_process(false)
		set_process(false)

func event(kind: StringName, source: StringName, s: float, x: float, value: float) -> void:
	if not game.story.active or mode=="story_fair": return
	if kind==&"damage": hits += 1
	if kind in [&"damage",&"crash",&"sweep",&"warning",&"boost_start"] or (kind==&"pass" and source==&"laser"):
		print("EVENT ",clock," ",kind," ",source," s=",snappedf(s,.1)," x=",snappedf(x,.1)," value=",snappedf(value,.01))

func press(k: Key) -> void:
	for state in [true,false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		ev.set_meta("replay",true)
		ev.pressed = state
		Input.parse_input_event(ev)

func analog(axis: JoyAxis, v: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = v
	ev.set_meta("replay",true)
	Input.parse_input_event(ev)

func capture() -> void:
	if shot.is_empty(): return
	var base := OS.get_environment("NEON_PROOF")
	if base.is_empty(): base = ProjectSettings.globalize_path("user://")
	var file := base.path_join("r6_"+shot+".png")
	require(get_viewport().get_texture().get_image().save_png(file)==OK,"capture")
	print("SCREEN ",clock," ",shot," ",game.distance)
	saved[shot] = true
	shot = ""

func storage() -> void:
	var p = game.Profile.new()
	p.path = "user://chapters_fixture.json"
	for suffix in ["",".bak",".tmp"]:
		if FileAccess.file_exists(p.path+suffix): DirAccess.remove_absolute(ProjectSettings.globalize_path(p.path+suffix))
	p.load_data()
	require(p.unlocked==1,"first unlock")
	p.complete(2,700,85.)
	require(p.unlocked==1,"sequence")
	for i in Book.COUNT:
		p.complete(i,500+i,90.+i)
		p.complete(i,400,84.+i)
		p.load_data()
		require(p.unlocked==mini(i+2,Book.COUNT) and p.records[i].points==500+i and p.records[i].time==84.+i,"records")
	p.finish_story(5100,400.)
	p.finish_story(4500,380.)
	p.load_data()
	require(p.cleared and p.story_best==5100 and p.story_fastest==380. and p.high==0,"separate records")
	var old := FileAccess.open(p.path,FileAccess.WRITE)
	old.store_string(JSON.stringify({"version":1,"story_best":6000,"story_time":318.,
		"chapters":p.records.slice(0,4),"settings":{"master":39},"runs":9}))
	old.close()
	p.load_data()
	require(p.unlocked==5 and not p.cleared and p.sprint_records[3].time==87. and p.records[3].is_empty() and p.story_best==0 and p.story_fastest==0.,"four chapter upgrade")
	p.complete(4,890,122.)
	p.finish_story(5010,431.)
	p.load_data()
	require(p.cleared and p.story_best==5010 and p.story_fastest==431. and p.four_chapter_best==6000 and p.four_chapter_time==318. and p.settings.master==39 and p.runs==9,"archive")
	old=FileAccess.open(p.path,FileAccess.WRITE)
	old.store_string(JSON.stringify({"version":1,"cleared":true,"express_best":5300,"express_time":490.,
		"chapters":p.sprint_records.slice(0,4)+[p.records[4]]}))
	old.close()
	p.load_data()
	require(p.unlocked==5 and p.cleared and p.sprint_records[4].time==122. and p.records[4].is_empty() and p.records[0].is_empty() and p.story_fastest==0.,"short races keep unlocks, old boss time stays archived")
	old=FileAccess.open(p.path,FileAccess.WRITE)
	old.store_string(JSON.stringify({"version":1,"cleared":true,"express_best":5300,"express_time":490.,
		"chapters":p.sprint_records,"long_chapters":[{"points":6320,"time":116.},{},{},{},{"points":6000,"time":86.}],
		"long_links":[{"points":4230,"time":111.}],"long_time":1070.,"long_best":51500}))
	old.close()
	p.load_data()
	require(p.cleared and p.unlocked==5 and p.records[4].is_empty() and p.records[0].is_empty() and p.story_fastest==0. and p.link_records[0].is_empty(),"separate times for 35 km races and the longer eclipse")
	p.complete(0,850,144.)
	p.finish_story(8000,1240.)
	p.load_data()
	require(p.unlocked==5 and p.cleared and p.sprint_records[0].time==84. and p.sprint_time==490. and p.records[0].time==144. and p.story_fastest==1240.,"independent course records")
	require(p.long_records[0].time==116. and p.long_links[0].time==111. and p.long_records[4].time==86. and p.long_time==1070. and p.long_best==51500,"26 km races round-trip without overwriting")
	require(not p.records[0].has("peak_kmh") and p.link_records[0].is_empty(),"old records without speed remain valid")
	p.complete(0,900,135.,1050,3)
	p.complete(0,890,140.,1080,2)
	p.complete(0,950,142.,970,5,true)
	p.load_data()
	require(p.records[0]=={"time":135.,"points":900,"peak_kmh":1080,"rank":2},"best of each measure")
	require(p.link_records[0]=={"time":142.,"points":950,"peak_kmh":970,"rank":5},"link record survives reload")
	require(p._read_record({"time":123.,"points":100,"peak_kmh":-2,"rank":7})=={"time":123.,"points":100},"invalid speed and rank ignored")
	print("PASS STORAGE ",p.records," unlocked=",p.unlocked," archive=",p.four_chapter_time," full=",p.story_fastest)
	get_tree().quit()

func _mask(e) -> int:
	var left: float = e.left
	var right: float = e.right
	if e.kind in [&"laser",&"racer"]:
		left = e.x-e.half
		right = e.x+e.half
	var m := 0
	for l in 5:
		if Track.lane_x(l)>=left-1.23 and Track.lane_x(l)<=right+1.23: m |= 1<<l
	return m

func check_road() -> void:
	var d = game.traffic
	var racers := 0
	var front = d.nearest(game.distance)
	if front and front.serial!=previous:
		if previous>=0: spacing = minf(spacing,(front.anchor-previous_s)/142.)
		previous = front.serial
		previous_s = front.anchor
		require(game.road.course.visible_approach(front.anchor,front.from_x),"visibility")
		require(front.anchor-game.distance>165. and spacing>=1.479,"reaction")
		if front.kind!=&"laser":
			require(front.line<front.left-1.23 or front.line>front.right+1.23,"reserved cell route")
		if mode!="story_fair": print("ANCHOR ",game.story.chapter+1," ",front.serial," ",front.kind," ",front.anchor," target ",front.line)
	for a in d.actors:
		if not a.active or not a.live: continue
		if a.kind==&"racer": racers += 1
		if a.kind==&"laser" and a.sweep_time>0.:
			warning = minf(warning,a.alarm_time-a.sweep_time)
			require(warning>=1.5,"warning")
		var free := 31 & ~_mask(a)
		for b in d.actors:
			if b!=a and b.active and b.live and absf(a.s-b.s)<=a.depth+b.depth+12.:
				free &= ~_mask(b)
		var n := 0
		for j in 5:
			if free&(1<<j): n += 1
		minimum = mini(minimum,n)
		require(n>=2 and (free&14)!=0,"lanes")
		count += 1
	max_racers = maxi(max_racers,racers)

func stress() -> void:
	# Run the real scheduler and swept volumes on each route, including
	# sustained braking and repeated acceleration from 23 to 142 m/s.
	game.set_physics_process(false)
	var d = game.traffic
	var road = game.road
	var a = game.arcade
	var rng := RandomNumberGenerator.new()
	rng.seed = 480621
	var frames := 0
	var peak := 0
	const DT := 1./60.
	road.course.story = true
	for chapter in Book.BOOK.size():
		var start := Book.LENGTH*chapter
		for trial in 12:
			var s := start
			road.course.set_city(chapter)
			road.reset(1234,start)
			a.reset()
			d.reset(a,Book.SEEDS[chapter],chapter)
			previous = -1
			var k := 0
			var v := 142. if trial==0 else 23.
			var target := v
			var pace := rng.randf_range(.41,1.6)
			while s-start<Book.FINISH:
				if trial>=2 and k%160==0: target = 142. if k%320==0 else rng.randf_range(23.,97.)
				v = move_toward(v,target,(112. if target>v else 55.)*DT)
				s += v*DT
				var x := 8.5*sin(float(k)*DT*pace)
				road.course.advance(s)
				a.tick(DT,false,s,x)
				d.advance(s,x,v,k*DT,DT,false)
				game.distance = s
				check_road()
				if not is_physics_processing(): return
				frames += 1
				k += 1
			peak = maxi(peak,d.pool_peak)
			require(d.next_id==Book.BOOK[chapter].size(),"all cues")
			if chapter==1: require(d.queued==Book.BOOK[chapter].size()+5,"convoys")
		print("STRESS ",chapter+1," frames ",frames)
	print("PASS ROUTES 48 | frames ",frames," | sections ",count," | lanes ",minimum," | reaction ",spacing," | warning ",warning," | max live ",peak)
	get_tree().quit()

func story_cycles() -> void:
	if clock==1:
		first_nodes = get_tree().get_node_count()
		game.begin_story(3)
	if clock<=1: return
	if retry_count==11:
		require(game.ui.page==&"chapters" and not game.story.active and Audio.weather==0. and not game.vistas.visible,"retry back")
		require(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)==0,"orphans")
		print("PASS 10 rain retries and back to chapters | nodes ",first_nodes," orphans 0 | contacts ",hits)
		get_tree().quit()
		return
	require(get_tree().get_node_count()==first_nodes,"retry pool")
	if game.phase==game.Phase.RUNNING:
		if game.elapsed<.026:
			require(game.arcade.shields==3 and game.arcade.energy==0. and game.distance<30002.0 and game.road.course.story and game.vistas.visible,"rain checkpoint")
		if tick%102==0: game.arcade.damage(&"patrol",game.distance,0.,0.)
	if game.ui.page==&"retry" and clock-entered==10:
		if retry_count<10: press(KEY_R)
		else: press(KEY_ESCAPE)
		retry_count += 1
	if tick>10000: require(false,"cycle timeout")

func profile_run() -> void:
	# Use only controller steering, with neutral throttle and no manual boost.
	# Records, chapter cards, checkpoint saves and unlocks use the player path.
	var p = game.profile
	if clock==2: press(KEY_ENTER)
	if mode=="story_read":
		match clock:
			10:
				require(p.unlocked==5 and p.cleared and p.story_best>0 and p.story_fastest>0. and p.high==0 and p.runs==0,"record migration")
				require(game.ui.page==&"chapters","selector")
				press(KEY_LEFT)
			13: press(KEY_LEFT)
			16: require(game.profile.cleared,"completion flag")
			20:
				require(game.ui.page==&"chapters" and game.ui.index==8,"ninth available")
				press(KEY_LEFT)
			23: press(KEY_UP)
			42: shot = "earned"
			47: press(KEY_ENTER)
			60:
				require(game.story.active and game.story.first==2 and game.story.total==0 and game.distance>20000. and game.distance<20050.,"mid chapter start")
				press(KEY_ESCAPE)
			70:
				require(game.phase==game.Phase.PAUSED,"story pause")
				press(KEY_DOWN)
			73: press(KEY_ENTER)
			85:
				require(game.phase==game.Phase.RUNNING and game.distance>20000. and game.distance<20020.,"pause restart")
				press(KEY_ESCAPE)
			89: press(KEY_UP)
			93: press(KEY_ENTER)
			101:
				require(not game.story.active and game.ui.page==&"menu" and not game.vistas.visible and game.morning,"clean home")
				press(KEY_DOWN)
			104: press(KEY_ENTER)
			108:
				require(game.phase==game.Phase.COUNTDOWN and not game.story.active,"endless")
				print("PASS CHAPTER READBACK ",p.unlocked," cleared 5 | select 3 | pause retry home endless | ",p.records)
				get_tree().quit()
		return
	if clock==7: press(KEY_ENTER)
	if clock>30 and game.phase==game.Phase.RUNNING:
		require(not game.demo and not game.story.auto,"player inputs")
		# Manual throttle: hold W like a player does.
		Input.action_press("gas")
		# Eclipse is beaten with boost: tap it on the white rings and the armed lance.
		if game.boss() and clock%20==0 and (game.night.lit or game.eclipse.armed): press(KEY_SPACE)
		var steer: float = game._story_line()
		analog(JOY_AXIS_LEFT_X,steer*.86+signf(steer)*.14)
	# The standings page waits for 下一关.
	if game.ui.page==&"standings" and clock%90==0: press(KEY_ENTER)
	if game.phase==game.Phase.CRASH: require(false,"player crash")
	if game.ui.page==&"summary":
		p.load_data()
		require(p.unlocked==5 and p.cleared and p.story_best==game.story.total and absf(p.story_fastest-game.story.seconds)<.01,"full record")
		for row in game.story.rows:
			require(absf(p.records[row.chapter].time-row.time)<.01 and p.records[row.chapter].points==row.points,"per chapter records")
		print("PASS NEUTRAL ",p.records," total ",p.story_best," time ",p.story_fastest," hits ",hits)
		get_tree().quit()
	if clock>145000: require(false,"player timeout")

func _physics_process(_dt: float) -> void:
	tick += 1
	if game.ui.page!=last_page:
		last_page = game.ui.page
		entered = clock
		print("PAGE ",clock," ",last_page," s=",game.distance)
	if mode=="story_cycles":
		story_cycles()
		return
	if mode in ["story_play","story_read"]:
		profile_run()
		return
	if mode=="story_menu":
		menu()
		return
	if mode in ["story_storage","story_fair"]: return
	var st = game.story
	var c: int = st.chapter
	var s: float = game.distance-st.offset
	if not chapter_starts.has(c):
		chapter_starts[c] = clock
		previous = -1
		print("START ",clock," ch=",c+1," total=",st.total," shield=",game.arcade.shields)
	if mode=="story_retry" and c==1:
		if retry_count==0:
			last_pts = st.total
			game.demo = false
			st.auto = false
			retry_count = 1
		if game.phase==game.Phase.RUNNING and retry_count==1:
			if tick%105==0: game.arcade.damage(&"hauler",game.distance,0.,0.)
		if game.ui.page==&"retry":
			press(KEY_ENTER)
			retry_count = 2
			return
		if retry_count==2 and game.phase==game.Phase.RUNNING:
			require(st.total==last_pts and last_pts>0 and game.arcade.shields==3 and game.arcade.energy==0. and game.arcade.score<12 and s<3. and st.rows.size()==1,"snapshot")
			print("PASS RETRY ",st.total," charge=",game.arcade.energy," shields=",game.arcade.shields)
			get_tree().quit()
			return
	if game.phase==game.Phase.RUNNING:
		if mode in ["story","story_retry"]: check_road()
		if c<4 and mode in ["story_movie","story_preview","rain"]:
			var marks := [[1760,9650,9770],[2060,6610,9770],[905,6918,9770],[690,6640,9760]]
			if mode=="story_preview": marks[c] = [132,300,445,690,905,1200,1760,2200,3500,4660,5500,6000,6450,6640,6900,7100,7750,8470,8930,9300,9580,9680,9760,9800,9830]
			for i in marks[c].size():
				var key := "ch%d_%d"%[c+1,i]
				if s>=marks[c][i] and not saved.has(key): shot = key

	if game.phase==game.Phase.CRASH and mode!="story_retry": require(false,"crash")
	if game.ui.page==&"summary":
		if clock-entered==85 and mode in ["story_movie","story_preview"]: shot = "summary"
		if clock-entered>=270:
			require(st.rows.size()==5-st.first and game.eclipse.shots==15 and game.eclipse.min_free>=2,"chapters")
			require(Audio.misses==0 and Audio.heard.get(&"chapter_clear",0)==st.rows.size()-1 and Audio.heard.get(&"finish_burst",0)==st.rows.size()-1,"gate cues")
			require(st.first==4 or Audio.heard.get(&"rain",0)==1 and Audio.heard.get(&"downpour",0)==1 and Audio.heard.get(&"thunder",0)>6,"weather cues")
			require(Audio.heard.get(&"midnight",0)==int(st.first<=1) and Audio.heard.get(&"violet",0)==int(st.first<=2),"distinct midnight and ultraviolet crossfades")
			print("AUDIO decks midnight=",Audio.heard.get(&"midnight",0)," rain=",Audio.heard.get(&"rain",0)," downpour=",Audio.heard.get(&"downpour",0)," thunder=",Audio.heard.get(&"thunder",0)," cleared=",Audio.heard.get(&"chapter_clear",0)," missing=",Audio.misses)
			if count>0: print("SECTIONS ",count," racers ",max_racers," lanes ",minimum," reaction ",spacing," warning ",warning if warning<1000. else -1.)
			print("PASS STORY ",chapter_starts," rows ",st.rows.size()," hits ",hits," score ",st.total," time ",st.seconds)
			quit_capture()
	if clock>145000: require(false,"timeout")

func menu() -> void:
	match clock:
		90: press(KEY_ENTER)
		154: shot = "selector"
		177: press(KEY_RIGHT)
		205: press(KEY_ENTER)
		223: press(KEY_LEFT)
		263: press(KEY_ENTER)
	if clock==212: require(game.ui.page==&"chapters" and game.ui.index==1,"locked")
	if game.phase==game.Phase.RUNNING:
		if retry_count>0:
			if game.elapsed>2.8:
				require(game.arcade.hits==0 and game.story.total==0,"retry")
				print("PASS MENU retry")
				quit_capture()
			return
		var s: float = game.distance
		var e = game.traffic.nearest(s)
		var aim := 0.
		if e: aim = e.x
		if s>1663 and s<1845: aim = 4.2
		var steer := clampf((aim-game.pilot.lateral)*.5-game.pilot.velocity*.024,-1.,1.)
		analog(JOY_AXIS_LEFT_X,steer*.86+signf(steer)*.14)
		analog(JOY_AXIS_TRIGGER_RIGHT,1.)
	if game.ui.page==&"retry":
		if clock-entered==65: shot = "retry"
		if clock-entered==222:
			retry_count = 1
			analog(JOY_AXIS_LEFT_X,0.)
			analog(JOY_AXIS_TRIGGER_RIGHT,0.)
			press(KEY_ENTER)
	if tick>4800: require(false,"menu timeout")

func quit_capture() -> void:
	set_physics_process(false)
	set_process(false)
	if mode=="story_perf":
		var duration := 0.
		for t in samples: duration += t
		samples.sort()
		edges.sort()
		require(get_tree().get_node_count()==first_nodes and edge_maxima.size()==4,"live stability")
		print("EDGE PEAKS ",edge_maxima," nodes ",first_nodes," slowest ",peak_detail)
		print("LIVE fps ",1000.*samples.size()/duration," frames ",samples.size()," p99 ",samples[floori(samples.size()*.99)]," edge count ",edges.size()," p99 ",edges[floori(edges.size()*.99)]," draw peak ",draws," orphans ",Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	print("TIMING frames ",clock," worst_ms ",worst," transition_ms ",edge_peak)
	Audio.finish_capture()

func _process(_dt: float) -> void:
	clock += 1
	var now := Time.get_ticks_usec()
	var t := (now-last)*.001
	if clock>60: worst = maxf(worst,t)
	var st = game.story
	var local: float = game.distance-st.offset
	var edge: bool = st.active and ((st.chapter<4 and local>Book.FINISH-250.) or (st.chapter>st.first and local<200.))
	if clock>60 and mode=="story_perf":
		samples.push_back(t)
		if edge and game.ui.page!=&"summary": edges.push_back(t)
		draws = maxi(draws,int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		var pipelines := 0
		for k in range(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS,RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION+1):
			pipelines += RenderingServer.get_rendering_info(k)
		if t>24. or t==worst or pipeline_count!=pipelines:
			var detail := "frame %d at %.2f wall %.3f ms prepare %.3f draw %.3f interval %.3f pipelines +%d"%[clock,game.distance,t,(pre_draw-last)*.001,(post_draw-pre_draw)*.001,(now-post_draw)*.001,pipelines-pipeline_count]
			if t==worst: peak_detail = detail
			if t>24. or pipeline_count!=pipelines: print(detail)
		pipeline_count = pipelines
		if edge and not transition: edge_maxima.append(0.)
		if edge and game.ui.page!=&"summary": edge_maxima[-1] = maxf(edge_maxima[-1],t)
	if edge and not transition: print("EDGE IN ",clock," ",game.distance)
	if transition and not edge: print("EDGE OUT ",clock," ",game.distance)
	if edge and clock>60 and game.ui.page!=&"summary":
		edge_peak = maxf(edge_peak,t)
		if t>24. and mode=="story_perf": print("LONG EDGE ",clock," ",game.distance," ",t)
	transition = edge
	last = now

func _slots() -> void:
	var ui=game.ui
	var p=game.Profile.new()
	p.path="user://nine_slots.json"
	game.profile=p
	ui.open(&"chapters")
	ui._navigate(0,1)
	require(ui.index==3,"move down one row")
	ui._accept()
	require(not game.story.active and ui.page==&"chapters","locked race blocked")
	ui._navigate(0,-1)
	for i in 9:
		require(p.unlocked_races==i+1,"unlock in order "+str(i))
		var click:=InputEventMouseButton.new()
		click.position=ui._region(i).get_center()*ui.size/ui.SCREEN
		click.pressed=true
		click.button_index=MOUSE_BUTTON_LEFT
		ui.handle(click)
		require(game.story.active and game.story.preview==0. and game.night.race==i,"scored race "+str(i))
		require(game.story.link==(i%2==1) and game.story.chapter==i/2,"route "+str(i))
		p.complete(i/2,15000+i,121.+i,1080,2,i%2==1)
		game.chapter_select()
		require(ui.index==i and ui.page==&"chapters","restore focus "+str(i))
		var loaded=game.Profile.new()
		loaded.path=p.path
		loaded.load_data()
		require(loaded.unlocked_races==mini(9,i+2),"save unlock "+str(i))
		require((loaded.link_records if i%2 else loaded.records)[i/2].points==15000+i,"record "+str(i))
		print("SLOT PASS ",i+1)
	var legacy=game.Profile.new()
	legacy.path="user://legacy_slots.json"
	var file:=FileAccess.open(legacy.path,FileAccess.WRITE)
	file.store_string(JSON.stringify({"version":1,"night_chapters":p.records.slice(0,3)}))
	file.close()
	legacy.load_data()
	require(legacy.unlocked_races==7,"old save retains fourth city")
	ui.open(&"chapters",3)
	if DisplayServer.get_name()!="headless":
		for frame in 25: await get_tree().process_frame
		shot="nine"
		await RenderingServer.frame_post_draw
	print("PASS NINE SLOTS")
	get_tree().quit()

func _first_drive() -> void:
	game.begin_story(0,false,0.,431)
	game._launch()
	game.ui.open(&"")
	var t=game.tower
	var n=game.night
	var visual:=DisplayServer.get_name()!="headless"
	var calls:Array[StringName]=[]
	Audio.cue.connect(func(id): calls.append(id))
	Input.action_press("gas")
	for i in 1100:
		await get_tree().physics_frame
		if game.distance>=4540. and not saved.has("diamond") and visual: shot="diamond"
		if game.distance>=4920. and not saved.has("nitro") and visual: shot="nitro"
		if game.distance>5500.: break
	Input.action_release("gas")
	require(calls.has(&"check_in") and calls.has(&"last_race"),"opening "+str(calls))
	require(calls.has(&"mic_key") or calls.has(&"mic_pad"),"nitro tutorial "+str(calls))
	game.set_physics_process(false)
	game.throttle=true
	game.speed=140.
	game.elapsed=60.
	game.events.schedule.clear()
	t.outer.cues.clear()
	t.banter.last_comment=-INF
	t.damage_age=99.
	Audio.silence()
	t.quiet=0.
	game.distance=10015.
	n.u=game.distance-n.origin
	n.art.clock=1.
	n.radio()
	require(Audio.radio_key in n.voice.DISPLAYS,"spectator fireworks "+str(Audio.radio_key))
	for i in 7:
		Audio.silence()
		t.quiet=0.
		game.elapsed+=7.
		n.cursor=i
		n.u=n.BEATS[0][i].x
		game.distance=n.origin+n.u
		n._award(i)
		n.voice.beat(n,true,false)
		n.radio()
		if i==0: require(Audio.radio_key in n.voice.FIRST,"first fuse")
		if i==1: require(Audio.radio_key in n.voice.CHAIN,"two consecutive")
		if i==6: require(Audio.radio_key==&"fuse_all","all fuses")
	Audio.silence()
	t.quiet=0.
	game.elapsed+=7.
	n.voice.reset(0)
	n.hits=0
	n.feats=0
	n.cursor=0
	n.u=n.BEATS[0][0].x
	game.distance=n.origin+n.u
	n.voice.beat(n,false,false)
	require(n.voice.pending==&"","missed fuse cannot receive praise")
	n.cursor=1
	n.u=n.BEATS[0][1].x
	game.distance=n.origin+n.u
	n._award(1)
	n.voice.beat(n,true,false)
	n.radio()
	require(Audio.radio_key==&"fuse_back","recovered after a miss")
	if visual:
		game.set_physics_process(true)
		game.begin_express(0,false,n.Route.START+2750.)
		Input.action_press("gas")
		for i in 70:
			await get_tree().process_frame
			if i==20: shot="wind_a"
			if i==52: shot="wind_b"
		Input.action_release("gas")
		require(game.halo.live,"music map on wind route")
		game.set_physics_process(false)
		for sec in [15.,33.]:
			Audio.decks[Audio.current].seek(sec)
			for frame in 5: await get_tree().process_frame
			game.halo.listen(0)
			print("MUSIC ",game.halo.last_time," ",game.halo.response)
			shot="beat%d"%int(sec)
			await RenderingServer.frame_post_draw
		game.set_physics_process(true)
		game.begin_express(0,false,0.)
		game._launch()
		game.ui.open(&"")
		Input.action_press("gas")
		for i in 1200:
			await get_tree().physics_frame
			if "跳台" in game.flight.message:
				for frame in 14: await get_tree().process_frame
				shot="ramp"
				await RenderingServer.frame_post_draw
				break
		Input.action_release("gas")
	print("FIRST DRIVE DONE ",calls)
	get_tree().quit()

func _music_routes() -> void:
	var visual:=DisplayServer.get_name()!="headless"
	var expected:=[&"drive",&"coast",&"midnight",&"cloudline",&"violet",&"mirror_error",&"rain",&"before_sun",&"boss"]
	for race in 9:
		var city:int=race/2
		if race%2==1: game.begin_express(city,false,0.)
		else: game.begin_story(city,false,0.,431)
		game._launch()
		game.ui.open(&"")
		for frame in 4: await get_tree().process_frame
		game.halo.listen(city)
		var song:StringName=game.story.music()
		require(song==expected[race],"race music "+str(race+1))
		var deck:AudioStreamPlayer=Audio.decks[Audio.current]
		require(deck.stream==Audio.sounds[song] and deck.stream.loop,"playback "+str(song))
		require(absf(deck.stream.get_length()-game.halo.height/40.)<.03,"spectrum duration "+str(song))
		require(game.halo.live and game.halo.active_song==song,"song "+str(race))
		require(game.sky.dusk.get_shader_parameter("halo_route")==race,"sky "+str(race))
		require(game.road.asphalt.get_shader_parameter("halo_route")==race,"road "+str(race))
		print("SCORE ",race+1," ",song," ",game.halo.last_time)
		if visual:
			shot="music_%02d"%(race+1)
			await RenderingServer.frame_post_draw
			if race%2==1:
				game.begin_express(city,false,game.night.Route.START+2750.)
				for frame in 5: await get_tree().process_frame
				shot="sky_%02d"%(race+1)
				await RenderingServer.frame_post_draw
		game.home()
	print("MUSIC ROUTES DONE")
	get_tree().quit()

# Real audio driver time. Exercise both decks without spending minutes
# driving to every transition. Use --max-fps 60, not --fixed-fps.
func _score() -> void:
	game.set_physics_process(false)
	for i in 9:
		var city:=int(i/2)
		if i%2: game.begin_express(city,false,0.)
		else: game.begin_story(city,false,0.,431)
		game._launch()
		game.ui.open(&"")
		var score=game.score
		var track:StringName=game.story.music()
		require(score.race==i and score.changes==0 and score.song==track,"fresh score")
		var at:float=score.bars[10]
		var target:float=score.CUES[i][-1][0] if i<8 else 0.
		game.speed=150.
		game.distance=game.story.offset+target-485.
		game.throttle=true
		game.braking=false
		if i==8:
			game.eclipse.phase=2
			game.eclipse.salvage=21.8
		# A brake or a missed marker must not cause a delayed jump.
		if i<8:
			score.plan(at-.01,.016,target-350.,150.,false,null,true)
			require(score.plan(at+.01,.016,target-350.,150.,false,null,true)==Vector2.ZERO,"brake")
			score.plan(at-.01,.016,target+2.,150.,true,null,true)
			require(score.plan(at+.01,.016,target+3.,150.,true,null,true)==Vector2.ZERO,"missed cue")
			score.reset(i,track,Audio.sounds[track].get_length())
		Audio.music(track,.1,1.,at-.55)
		var outgoing:=Audio.current
		var deadline:=Time.get_ticks_msec()+3200
		while score.changes==0 and Time.get_ticks_msec()<deadline:
			await get_tree().process_frame
			game._score_step(1./60.)
		require(score.changes==1 and Audio.current!=outgoing and Audio.rephrasing,"transition "+str(i))
		if score.changes==0: return
		var voice=Audio.decks[Audio.current]
		require(voice.stream==Audio.decks[outgoing].stream and voice.playing and Audio.decks[outgoing].playing,"same master overlap")
		if i==4:
			await get_tree().create_timer(.25).timeout
			var pos:=Audio.dominant_deck().get_playback_position()
			game.pause_run()
			await get_tree().create_timer(.45).timeout
			game.resume_run()
			await get_tree().create_timer(.54).timeout
			require(absf(Audio.decks[Audio.current].get_playback_position()-pos-.54)<.25 and not Audio.rephrasing,"resume dominant deck")
		else:
			while Audio.rephrasing and Time.get_ticks_msec()<deadline+2600:
				await get_tree().process_frame
				require(absf(Audio.deck_gain.length_squared()-1.)<.005,"equal power")
			require(not Audio.rephrasing and not Audio.decks[outgoing].playing,"fade ended")
		require(Audio.decks[Audio.current].stream==Audio.sounds[track],"retained master")
		print("SCORE PASS ",i+1," ",track)
		game.home()
	print("SCORE COMPLETE")
	get_tree().quit()
