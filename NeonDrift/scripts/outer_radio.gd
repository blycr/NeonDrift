extends RefCounted
## A side challenge belongs to a single race attempt. The HUD and the radio
## read the same result, even when the player turns the radio off mid-race.
enum { SOUND, CHIMES, LANDINGS, BRIDGES, BEAT, STREAK, SPEED, PHOTO }
# Index by road, not by mission. Only the harbour has three flyovers;
# only the canyon has the rain which Yan talks about on the radio.
const POOLS:=[
	[SOUND,CHIMES,LANDINGS],
	[CHIMES,LANDINGS,PHOTO],
	[LANDINGS,CHIMES,SOUND],
	[BRIDGES,CHIMES,LANDINGS,PHOTO],
	[BEAT,STREAK,SOUND],
	[STREAK,BEAT,PHOTO],
	[SPEED,CHIMES,LANDINGS],
	[PHOTO,STREAK,CHIMES,LANDINGS]
]
const START:=9850.
const BONUS:=1500
const TARGET:=[2,5,3,2,4,3,1000,3]
const GOAL:=["加速带录音","空中蓝钻","飞跃落地","登上金桥","贴地穿门","连续穿门","雨城测速","抓拍前三"]
const LINE:=[20300.,23100.,22750.,22700.,22800.,24450.,22950.,23400.]
# Local metres, independent of the original city's address. A call expires
# at the next beat. Shorter windows keep lane advice ahead of the turn.
# Keep the existing clip keys so saved take histories still work.
const CALLS:=[
	[[9900,&"miles_sound"],[12950,&"miles_hum"],[14400,&"miles_mic",15000],
	 [17800,&"miles_next",18550],[20300,&"miles_both"],[22200,&"miles_bell"],[24200,&"miles_home"]],
	[[6520,&"miles_wind"],[9900,&"miles_chime"],[12850,&"miles_note"],
	 [15200,&"miles_high",15700],[17400,&"miles_wrote"],[19300,&"miles_drums"],
	 [21300,&"miles_lastnote",21750],[23100,&"miles_track"]],
	[[9880,&"ling_miles_box"],[11900,&"miles_waybill"],[15300,&"miles_signed"],
	 [16900,&"ling_miles_rule"],[19000,&"miles_stamp",19650],[22750,&"miles_full"],[24100,&"ling_miles_paid"]],
	[[5590,&"ling_miles_dock"],[9900,&"ling_miles_bet"],[13600,&"miles_firstdeck"],
	 [16500,&"miles_thrusters",17400],[19200,&"miles_wonbet"],[22700,&"miles_decks"],[23600,&"miles_port"]],
	[[9900,&"miles_beat"],[11750,&"miles_beat_a"],[13700,&"miles_beat_c",14300],
	 [17100,&"miles_beat_four"],[18800,&"miles_beat_d"],[19550,&"miles_beat_e",19850],
	 [22800,&"miles_beat_end"]],
	[[5840,&"miles_glass"],[9880,&"miles_glass_run"],[12200,&"miles_glass_two",12900],
	 [14400,&"miles_glass_got"],[17550,&"miles_glass_pause"],[19750,&"miles_glass_gaps",20250],
	 [24450,&"miles_glass_end"]],
	[[9860,&"yan_miles_speed"],[11900,&"miles_radar"],[14400,&"yan_miles_fast"],
	 [16000,&"miles_rain_tide",16650],[19000,&"miles_rain_got"],[22950,&"yan_miles_proof"]],
	[[9890,&"miles_photo"],[23400,&"miles_lens_first"]]
]

var race:=-1
var mission:=-1
var cues:Array=[]
var finish_at:=0.
var remembered:=false
var cursor:=0
var started:=false
var settled:=false
var won:=false
var value:=0
var baseline:=0
var airborne:=false
var launch_arc:=-INF
var launched_at:=-INF
var landed_at:=-INF
var last_stream:=-INF
var cleared_at:=-INF
var streak:=0
var result_until:=-1.
var silence:=0.
var take_rng:=RandomNumberGenerator.new()
var pending_base:StringName
var pending_take:StringName
var briefing:StringName
var on_air:StringName
var on_air_cue:StringName
var on_air_branch:StringName
var completed:={}
# A callback belongs to a spoken take, not just its event or subtitle key.
var finished_takes:={}
var progress_at:=-INF
var previous_value:=0
var replies:Array=[]
# Separate from the scored challenge. These conversations use the
# quieter stretch after the intercity entrance, before the first cue.
const CREW:={1:&"chi_crew_watch",3:&"ling_crew_port",5:&"zi_crew_corner",7:&"bai_crew_night"}
var crew_rng:=RandomNumberGenerator.new()
var crew_at:=INF
var rival_alt:=false
var crew_attempted:=false
var crew_take:StringName
var crew_end:StringName
var crew_live:=false
var turn_start:=-1.
var lifted:=false
var turn_exit:=-INF
var pedal_reply:StringName
const REPLIES:={
	&"ling_crew_start":[&"chi_start_teach",&"ling_teach_now",&"chi_teach_after"],
	&"chi_crew_watch_early":[&"crew_watch_early",&"chi_early_again"],
	&"yan_crew_medal":[&"chi_medal",&"yan_medal"],
	&"ling_crew_port":[&"yan_port",&"ling_port"],
	&"crew_port_tired":[&"ling_heat",&"crew_port_cold",&"ling_cold"],
	&"ling_crew_port_lane":[&"crew_port_kind",&"ling_kind"],
	&"yan_crew_port":[&"ling_port_price"],
	&"zi_crew_corner_brake":[&"crew_brake",&"zi_brake"],
	&"yan_crew_turn":[&"zi_turn",&"yan_turn"],
	&"zi_crew_corner_follow":[&"crew_follow",&"zi_follow"],
	&"bai_crew_night_first":[&"yan_first"],
	&"bai_crew_night_photo":[&"crew_photo",&"bai_photo"],
	&"yan_crew_night_slow":[&"bai_slow",&"yan_slow"],
	&"bai_crew_night_back":[&"yan_back",&"bai_back"],
	&"zi_crew_corner_v2":[&"crew_secret"],
	&"crew_spray":[&"zi_wall"],
	&"chi_crew_watch":[&"crew_start",&"chi_start"],
	&"chi_crew_watch_v3":[&"ling_also"],
	&"bai_crew_night":[&"yan_pardon"],
	&"bai_crew_night_again":[&"yan_keep",&"bai_draft"],
	&"bai_crew_night_v3":[&"crew_seats"],

	&"ling_miles_box":[&"miles_stake",&"ling_miles_dad"],
	&"miles_full_count":[&"ling_miles_paid_wow",&"miles_collect",&"ling_miles_pay",&"miles_dad_yes",&"ling_miles_not_you"],
	&"miles_less_two":[&"ling_miles_tip_two",&"miles_you_won",&"ling_miles_forgot"],
	&"miles_port":[&"ling_miles_light"],
	&"miles_port_v2":[&"ling_miles_sleep"],
	&"miles_port_v3":[&"ling_miles_breakfast"],
	&"yan_miles_fast_v2":[&"miles_saw",&"yan_miles_quiet"],
	&"miles_rain_got":[&"yan_miles_breath"],
	&"yan_miles_ready_v2":[&"miles_landscape"],
	&"miles_lens_first_v2":[&"yan_miles_print"],
	&"miles_lens_far_v2":[&"yan_miles_frame"]
}

func begin(g) -> void:
	if not g.story.active or g.story.chapter>=4 or g.distance-g.story.offset>=START: return
	race=g.story.chapter*2+int(g.story.link)
	# A route code fixes the geometry, not the radio. Only automated checks
	# seed this local generator so recordings can be reproduced in isolation.
	var rng:=RandomNumberGenerator.new()
	if not g.check_id.is_empty(): rng.seed=g.events.seed_id+race*7717
	var drawn:Array=g.profile.outer_draws.get(str(race),[])
	_plan(_draw(rng,drawn,g.tower.outer_trip),rng)

func _draw(rng:RandomNumberGenerator,drawn:Array,trip:Array) -> int:
	var eligible:Array=POOLS[race].duplicate()
	if not drawn.is_empty(): eligible.erase(drawn.back())
	if not trip.is_empty(): eligible.erase(trip.back())
	if eligible.size()>1 and PHOTO in trip: eligible.erase(PHOTO)
	# At least three compatible options per map. Never replay the last one
	# on this track or the mission the player just finished on another road.
	var unused:=eligible.filter(func(id): return not id in trip)
	if not unused.is_empty(): eligible=unused
	elif eligible.size()>1 and trip.size()>1: eligible.erase(trip[-2])
	var fresh:=eligible.filter(func(id): return not id in drawn)
	if not fresh.is_empty(): eligible=fresh
	return eligible[rng.randi_range(0,eligible.size()-1)]

func _remember(t) -> void:
	if remembered: return
	remembered=true
	var profile=t.g.profile
	var key:=str(race)
	var drawn:Array=profile.outer_draws.get(key,[])
	if drawn.size()==POOLS[race].size(): drawn.clear()
	drawn.erase(mission)
	drawn.append(mission)
	profile.outer_draws[key]=drawn
	t.outer_trip.erase(mission)
	t.outer_trip.append(mission)
	profile.save()

func _plan(id:int,rng:RandomNumberGenerator) -> void:
	mission=id
	cursor=0
	take_rng=rng
	pending_base=&""
	pending_take=&""
	on_air=&""
	# One roll per leg, independent of the challenge and its replies.
	# Waiting for a clear channel must never turn a quiet leg into a sure thing.
	crew_rng.seed=rng.state ^ (race*9587+371)
	rival_alt=crew_rng.randf()<.5
	crew_at=INF
	if CREW.has(race) and crew_rng.randf()<.80:
		crew_at=crew_rng.randf_range(960. if race==7 else 1500.,2450.)
	crew_attempted=false
	crew_take=&""
	crew_end=&""
	crew_live=false
	turn_start=-1.
	turn_exit=-INF
	pedal_reply=&""
	completed.clear()
	finished_takes.clear()
	progress_at=-INF
	previous_value=0
	replies.clear()
	finish_at=LINE[mission]
	cues=CALLS[mission].duplicate(true)
	# Only move a conversation together with its goal. The route-specific
	# windows below precede the actual ramps, lights and moving currents.
	match mission:
		SOUND:
			if race!=0:
				finish_at=22150.
				cues=[[9900,&"miles_sound"],[12200,&"miles_bell"],[14900,&"miles_hum"],
					[19500,&"miles_next",20300],[22150,&"miles_both"],[24200,&"miles_home"]]
				if race==4: cues.insert(3,[16250,&"miles_mic",16800])
		CHIMES:
			if race!=1:
				cues=[[9900,&"miles_chime"],[12900,&"miles_note"],[15300,&"miles_wind"],
					[17400,&"miles_wrote"],[19000,&"miles_lastnote",19600],[23100,&"miles_track"]]
				match race:
					3:
						cues[1]=[13700,&"miles_note"]
						cues[2]=[16600,&"miles_high",17400]
						cues[3]=[19100,&"miles_wrote"]
						cues[4]=[20900,&"miles_drums"]
					0:
						# Let the live visibility check catch the 13,160 m ramp
						# even when dialogue jitter puts the cue behind it.
						cues[1][0]=12400
						cues[3]=[16000,&"miles_wrote"]
					6: cues[4]=[21000,&"miles_drums"]
					7: cues[4]=[20300,&"miles_high",21000]
		LANDINGS:
			if rng.randi_range(0,1):
				cues[1][1]=&"ling_miles_rule"
				cues[3][1]=&"miles_waybill"
			if race!=2: cues.remove_at(4)
			if race==0:
				cues[2][0]=16300
				cues[3][0]=19600
				cues.insert(2,[14300,&"miles_mic",15000])
			elif race==1:
				cues[2][0]=14100
				cues[3][0]=19700
				finish_at=23000.
				cues[4][0]=23000
				cues.insert(3,[15300,&"miles_high",15800])
			elif race!=2: cues[3][0]=18200
		BEAT:
			if race==5:
				cues=[[9900,&"miles_beat"],[11950,&"miles_beat_a"],[14200,&"miles_beat_c",14900],
					[16600,&"miles_beat_four"],[18300,&"miles_beat_d"],[19900,&"miles_beat_e",20350],
					[22800,&"miles_beat_end"]]
		STREAK:
			if race==4:
				finish_at=22800.
				cues=[[9880,&"miles_glass_run"],[13550,&"miles_glass_two",14400],
					[15500,&"miles_glass_got"],[17800,&"miles_glass_pause"],
					[19300,&"miles_beat_e",19850],[22800,&"miles_glass_end"]]
			elif race==7:
				cues=[[9880,&"miles_glass_run"],[12600,&"miles_glass_pause"],
					[15800,&"miles_glass_two",16400],[17200,&"miles_glass_got"],
					[20300,&"miles_high",21000],[24450,&"miles_glass_end"]]
		PHOTO:
			if race==1:
				finish_at=23000.
				cues.back()[0]=23000
			# The photo challenge is HUD-only.
			crew_at=INF
			cursor=cues.size()
	# The first line after the HUD comes up explains the challenge.
	# Earlier introductions on some roads are optional.
	briefing=cues[1][1] if cues[0][0]<START else cues[0][1]
	# Give reactions a little breathing room, never move a lane hint, a
	# short-lived count or the scoring line.
	for cue in cues:
		if cue.size()==2 and cue[0]>11000 and cue[0]<finish_at:
			cue[0]+=rng.randi_range(0,320)

func gate(s:float) -> void:
	# Only the swept clearance check pays 'upper' in these two districts.
	if not started or settled: return
	if mission==BEAT: value+=1
	elif mission==STREAK:
		cleared_at=s
		streak+=1
		value=maxi(value,streak)

func _measure(g,old:float) -> void:
	match mission:
		SOUND:
			var e=g.events.active
			if e and e.kind==g.events.TIDE and e.start!=last_stream and g.events.ride>=.55:
				value+=1
				last_stream=e.start
		CHIMES: value=g.flight.collected-baseline
		LANDINGS:
			# flight.landings counts only bonus landings. A clean return
			# to the road counts here even without a landing boost.
			if g.pilot.air>1. and g.flight.arc>=g.story.offset+START: airborne=true
			if airborne and g.pilot.air<=0.:
				value+=1
				airborne=false
				landed_at=g.elapsed
				# The third landing settles the bet. The score still posts at
				# its normal checkpoint, even if the radio is switched off.
				if value==3 and finished_takes.has(&"ling_miles_dad") and cursor<=cues.size()-2:
					cursor=cues.size()-2
					cues[cursor][0]=minf(cues[cursor][0],g.distance-g.story.offset)
				# If the previous instruction has played, react to the landing
				# itself instead of waiting for the progress checkpoint.
				if cursor<cues.size() and cues[cursor][1]==&"miles_signed":
					cues[cursor][0]=minf(cues[cursor][0],g.distance-g.story.offset)
		BRIDGES: value=g.flight.fast_lanes-baseline
		STREAK:
			if streak==0 or g.distance==cleared_at: return
			for e in g.traffic.actors:
				if e.active and e.portal and e.anchor>old and e.anchor<=g.distance:
					streak=0
					break
		SPEED: value=maxi(value,roundi(g.speed*3.6))
		PHOTO: value=g.traffic.rank

# Record one continuous bend, not the throttle position when Lan replies.
func _corner(s:float,curvature:float,down:bool,valid:bool) -> void:
	if not valid:
		turn_start=-1.
		turn_exit=-INF
		return
	if curvature>=.20:
		if turn_start<0.:
			turn_start=s
			lifted=false
			turn_exit=-INF
		if not down: lifted=true
	elif turn_start>=0. and curvature<.13:
		if s-turn_start>=55.:
			turn_exit=s
			pedal_reply=&"crew_lift" if lifted else &"crew_flat"
		turn_start=-1.

func step(t,old:float,dt:float) -> void:
	if mission<0: return
	var g=t.g
	var s:float=g.distance-g.story.offset
	if race==5 and crew_at<=4200. and not crew_attempted and s<=4200.:
		var curve:float=absf(g.road.course.turn_at(g.distance,g.pilot.lateral))/g.Track.MAX_CURVATURE
		var valid:bool=g.speed>=42. and g.pilot.air<.2 and g.arcade.strip_time<=0. and t.damage_age>1.4
		_corner(s,curve,g.throttle and not g.braking,valid)
	if mission==CHIMES and launch_arc!=g.flight.arc:
		launch_arc=g.flight.arc
		# The arc remains set for the rest of the race. Only stamp a new launch.
		if absf(g.distance-launch_arc)<60.: launched_at=g.elapsed
	if s>=START and not settled:
		if not started:
			started=true
			_remember(t)
			match mission:
				CHIMES: baseline=g.flight.collected
				BRIDGES: baseline=g.flight.fast_lanes
		_measure(g,old)
		if value>previous_value: progress_at=g.elapsed
		previous_value=value
		if s>=finish_at:
			settled=true
			won=value>=1 and value<=3 if mission==PHOTO else value>=TARGET[mission]
			result_until=g.elapsed+3.2
			if won:
				g.arcade.bonus_points+=BONUS
				Audio.play_once(&"knock_good",-4.)
			if not g.check_id.is_empty():
				print("OUTER race=",race," mission=",mission," value=",value," won=",won," at=",roundi(s))
	_broadcast(t,s,dt)

func caption(g) -> String:
	if not started or (settled and g.elapsed>=result_until): return ""
	var title:String=GOAL[mission]
	if settled:
		if mission==PHOTO: title="抓拍  第 %d 名"%value
		return title+("   +%d"%BONUS if won else "   ·   未达成")
	if mission==PHOTO: return "抓拍前三   %.1f km"%((finish_at-(g.distance-g.story.offset))/1000.)
	if mission==SPEED: return "雨城测速   %d / 1000"%value
	var count:=streak if mission==STREAK and value<TARGET[mission] else value
	return "%s   %d / %d"%[title,mini(count,TARGET[mission]),TARGET[mission]]

func _branch(id:StringName,g) -> StringName:
	match id:
		&"miles_hum": return id if value>0 else &"miles_hiss"
		&"miles_both": return id if won else (&"miles_one" if value==1 else &"miles_none")
		&"miles_home": return id if value>0 else &"miles_finish"
		&"miles_note": return id if value>0 else &"miles_ground"
		&"miles_wrote": return id if value>=5 else &"miles_short"
		&"miles_track":
			if completed.get(&"miles_wrote")==&"miles_wrote": return &"miles_finish"
			return id if won else &"miles_solo"
		&"miles_signed": return id if value>0 else &"miles_noink"
		&"miles_full": return id if won or value>=3 else &"miles_less"
		&"ling_miles_paid": return id if won or value>=3 else &"ling_miles_tip"
		&"miles_firstdeck": return id if value>0 else &"miles_missdeck"
		&"miles_wonbet": return id if value>=2 else (&"miles_decide" if value==1 else &"miles_below")
		&"miles_decks": return id if won else &"miles_lowdeck"
		&"miles_beat_a": return id if value>0 else &"miles_beat_b"
		&"miles_beat_four": return id if value>=4 else (&"miles_beat_more" if race==4 else &"miles_glass_try")
		&"miles_beat_end":
			if completed.get(&"miles_beat_four")==&"miles_beat_four": return &"miles_finish"
			return id if won else &"miles_beat_off"
		&"miles_glass_two":
			if streak==2: return id
			if streak==1: return &"miles_glass_one"
			return &"miles_glass_reset" if value>0 else &"miles_beat_b"
		&"miles_glass_got": return id if value>=3 else &"miles_glass_try"
		&"miles_glass_end":
			if completed.get(&"miles_glass_got")==&"miles_glass_got": return &"miles_finish"
			return id if won else &"miles_glass_drop"
		&"yan_miles_fast": return id if value>=1000 else &"yan_miles_wait"
		&"miles_rain_got": return id if value>=1000 else &"miles_rain_less"
		&"yan_miles_proof":
			if completed.get(&"yan_miles_fast")==&"yan_miles_fast" or completed.get(&"miles_rain_got")==&"miles_rain_got":
				return &"miles_finish"
			return id if won else &"yan_miles_slow"
		&"miles_lens_in": return id if g.traffic.rank<=3 else &"miles_lens_out"
		&"miles_lens_first": return id if value==1 else (&"miles_lens_three" if won else &"miles_lens_far")
	return id

func _take(base:StringName,history:Dictionary) -> StringName:
	# A busy radio can defer the same cue for several frames. Keep its take
	# stable unless a landing, a pass or a missed gate changes the branch.
	if base==pending_base: return pending_take
	var stem:=String(base)
	var here: String=history.get(str(race)+"/"+stem,"")
	var last: String=history.get(stem,"")
	var local:=stem+"_r"+str(race)
	var variants: Array[String]=[stem,stem+"_v2",stem+"_v3"]
	if base==&"miles_solo":
		# Don't repeat "一颗都没捞着" in the reaction and the result.
		if value==0 and not finished_takes.has(&"miles_ground"): variants.append("miles_empty_hands")
		if value==4: variants.append("miles_four_only")
	# Lan can only tease Yan for studying the line if Yan actually said so.
	if base==&"miles_radar" and not (finished_takes.has(&"yan_miles_speed") or finished_takes.has(&"yan_miles_speed_v3")):
		variants.erase(stem+"_v2")
	# The first ramp offer introduces the full exchange.
	if base==&"ling_miles_box" and here.is_empty() and last.is_empty():
		variants.assign([stem])
	# The original intro explicitly names Windring.
	if base==&"miles_chime" and race!=1: variants.erase(stem)
	if base==&"miles_photo": variants.assign(["live_flash","live_shot"])
	if Audio.sounds.has(StringName(local)):
		variants.append(local)
		# Introduce a place on its first visit. Later visits can bring the
		# local story back, independently of the other lines of the mission.
		if here.is_empty() and last!=local: variants.assign([local])
	# Retired takes leave gaps in a set. Only pick what was recorded.
	var recorded:=variants.filter(func(v): return Audio.sounds.has(StringName(v)))
	if not recorded.is_empty(): variants.assign(recorded)
	if variants.size()>1: variants.erase(here)
	if variants.size()>1: variants.erase(last)
	pending_base=base
	pending_take=StringName(variants[take_rng.randi_range(0,variants.size()-1)])
	return pending_take

func _has_context(cue:Array) -> bool:
	var key:StringName=cue[1]
	if mission==PHOTO: return true
	if cue[0]<START or key==briefing: return true
	# A finish reply needs the actual result call, including its failure branch.
	if key==&"ling_miles_paid": return completed.has(&"miles_full")
	if completed.has(briefing): return true
	# Keep self-contained driving directions even if the opener was missed.
	return key in [&"miles_mic",&"miles_high",
		&"miles_stamp",&"miles_thrusters",&"miles_beat_c",&"miles_beat_e",
		&"miles_glass_gaps",&"miles_rain_tide"]

# Cue stations choose the conversation. Only the live course can say
# whether a direction is useful: bends can move or remove a truck.
func _in_view(t,base:StringName,id:StringName) -> bool:
	match base:
		&"miles_chime",&"miles_ground",&"miles_short":
			return t.traffic_ready(&"gems",id)
		&"miles_high",&"miles_thrusters":
			return t.traffic_ready(&"deck",id,1)
		&"miles_decide",&"miles_below":
			return t.traffic_ready(&"deck",id,-1)
		&"miles_drums":
			return t.traffic_ready(&"truck",id)
		&"miles_lastnote",&"miles_stamp":
			return t.traffic_ready(&"ramp",id,0)
		&"ling_miles_box",&"miles_waybill",&"miles_noink":
			return t.traffic_ready(&"ramp",id)
		&"miles_beat_c",&"miles_beat_e",&"miles_glass_gaps":
			return t.traffic_ready(&"gate",id,1)
		&"miles_next",&"miles_rain_tide":
			var e=t.g.events.active
			return e!=null and e.kind==t.g.events.TIDE and t.preview(e.start-t.g.distance,0.,id)
	return true

# Resolve these against the scene at transmission, even if the original
# take was picked before a pass, landing or interruption.
func _context_take(t,base:StringName,id:StringName) -> StringName:
	var g=t.g
	if mission==PHOTO and settled and base in [&"miles_lens_first",&"miles_lens_three",&"miles_lens_far"]:
		# The bonus is frozen at the camera. The car may have moved since.
		if value!=g.traffic.rank or id in [&"miles_lens_first_v2",&"miles_lens_far_v2",&"miles_lens_three"]:
			return &"live_snap" if won else &"live_miss"
	if id==&"miles_photo" and g.traffic.rank<=3: id=&"miles_photo_v2"
	if id==&"miles_lens_bridge" and not t.traffic_ready(&"truck",id,-1): id=&"miles_lens_soon"
	if id==&"miles_solo" and value==0 and launch_arc<g.story.offset+START: id=&"miles_solo_v2"
	# Fixed checkpoints can be seconds after the last pickup. Give the
	# current tally there, not a belated reaction to crossing a gate.
	if g.elapsed-progress_at>t.REACTION_WINDOW:
		match base:
			&"miles_note": return &"miles_note_count" if value<5 else &""
			&"miles_wrote": return &"miles_target_met"
			&"miles_track": return &"miles_track_v3"
			&"miles_beat_a": return &"miles_gate_count" if value<4 else &""
			&"miles_firstdeck": return &"miles_deck_count"
	if base==&"miles_finish" and (t.jokes.has(id) or (id==&"miles_finish_v3" and g.story.places.is_empty())):
		for take in [&"miles_finish",&"miles_finish_v2",&"miles_finish_v3"]:
			if take==&"miles_finish_v3" and g.story.places.is_empty(): continue
			if not t.jokes.has(take): return take
		return &""
	return id

func _performance(base:StringName,id:StringName) -> StringName:
	# The stakes are never implied by an opener that got cut off.
	if finished_takes.has(&"ling_miles_dad"):
		if base==&"miles_full": return &"miles_full_count"
		if base==&"miles_less" and value==2: return &"miles_less_two"
	return id

func _exchange(base:StringName,id:StringName) -> Array:
	if base==&"miles_less" and value!=2 and finished_takes.has(&"ling_miles_dad"):
		return [&"ling_miles_tip_mic"]
	if base==&"ling_miles_box": return REPLIES[base].duplicate()
	return REPLIES.get(id,[]).duplicate()

# These clips already include the radio key-up and release. Lan answers
# "爹" immediately. Reserve exactly the same gaps we use on the air.
func _reply_gap(id:StringName) -> float:
	match id:
		&"ling_miles_paid_wow",&"miles_collect",&"ling_miles_pay": return .07
		&"miles_dad_yes": return 0.
		&"ling_miles_not_you": return .04
	return .21

func _duration(id:StringName,tail:Array) -> float:
	var duration:=Audio.call_length(id)
	for reply in tail: duration+=_reply_gap(reply)+Audio.call_length(reply)
	return duration

func _fits(t,s:float,id:StringName,tail:Array) -> bool:
	var duration:=_duration(id,tail)
	return (t.g.Book.FINISH-s)>=(duration+.55)*t.g.arcade.STRIP_BOOST_SPEED and not t._approaching_event(duration+.35)

func _start(t,cue:StringName,branch:StringName,id:StringName,crew:=false) -> void:
	crew_live=crew
	if crew: t.priority=0
	on_air=id
	on_air_cue=cue
	on_air_branch=branch
	silence=0.
	if not replies.is_empty(): t.quiet=Audio.radio_left+_reply_gap(replies.front())

func _listen(t,s:float) -> void:
	if on_air==&"": return
	if Audio.radio_key!=on_air or not t.trip.audible() or Audio.radio_text.is_empty():
		replies.clear()
		on_air=&""
		return
	if Audio.radio_left>0.: return
	completed[on_air_cue]=on_air_branch
	finished_takes[on_air]=true
	# A later "不让" requires the complete first exchange, not a cut-off
	# request. Only save a crew opener after the final answer has aired.
	if on_air==crew_end:
		var key:=String(CREW[race])
		var history:Dictionary=t.g.profile.outer_takes
		if history.has(key): history[str(race)+"/"+key]=history[key]
		history[key]=String(crew_take)
		t.g.profile.save()
	if not replies.is_empty():
		if t.quiet>0.: return
		if crew_live and (t.banter.pending!=&"" or t.impacts.pending):
			replies.clear()
			on_air=&""
			return
		var id:StringName=replies.pop_front()
		if not _reply_valid(t.g,id):
			replies.clear()
			on_air=&""
			return
		# Never revive a punchline after another transmission or a stalled car.
		if t.g.speed>=36. and t.choices.pending==&"" and _fits(t,s,id,replies) and t.once(id):
			_start(t,id,id,id,crew_live)
			return
		replies.clear()
	on_air=&""

func _reply_valid(g,id:StringName) -> bool:
	var cars=g.traffic.rivals
	match id:
		&"bai_draft",&"yan_keep",&"yan_pardon",&"bai_slow",&"yan_slow": return _behind(cars[4],cars[3])
		&"yan_back",&"bai_back": return _behind(cars[3],cars[4])
		&"zi_brake",&"crew_brake": return _racing(cars[1]) and cars[1].s<g.distance and g.traffic.rank<6
		&"crew_follow",&"zi_follow": return _racing(cars[1]) and cars[1].s>g.distance and g.traffic.rank>1
	return true

func _racing(car) -> bool:
	return car.active and car.live and car.recovery<=0. and car.finish_time==INF

func _behind(white,yan) -> bool:
	var gap:float=yan.s-white.s
	return gap>0. and gap<110. and _racing(white) and _racing(yan) and absf(white.deck-yan.deck)<1.5

func _crew_choices(g) -> Array:
	var base:=String(CREW[race])
	var last:String=g.profile.outer_takes.get(base,"")
	var previous:String=g.profile.outer_takes.get(str(race)+"/"+base,"")
	var choices:Array=[]
	match race:
		1:
			choices=[&"chi_crew_watch",&"chi_crew_watch_v2",&"chi_crew_watch_v3",
				&"ling_crew_start",&"chi_crew_watch_early",&"yan_crew_medal"]
			if not g.story.rows.is_empty():
				var result:Dictionary=g.story.rows.back()
				var board:Array=result.get("standings",[])
				if result.chapter==0 and board.size()>1 and board[0].driver==-1 and board[1].driver==2:
					choices.append(&"chi_crew_watch_close")
		3:
			choices=[&"ling_crew_port",&"crew_port_tired",&"ling_crew_port_lane",&"yan_crew_port"]
		5:
			choices=[&"zi_crew_corner_v2",&"crew_spray",&"yan_crew_turn"]
			if g.distance>=turn_exit and g.distance-turn_exit<460. and pedal_reply!=&"":
				choices.append(&"zi_crew_corner")
			var zi=g.traffic.rivals[1]
			var lead:float=zi.s-g.distance
			if _racing(zi) and absf(lead)>8. and absf(lead)<160. and (g.traffic.rank>1 if lead>0. else g.traffic.rank<6):
				choices.append(&"zi_crew_corner_follow" if lead>0. else &"zi_crew_corner_brake")
		7:
			choices=[&"bai_crew_night_v3",&"bai_crew_night_first"]
			var white=g.traffic.rivals[4]
			var yan=g.traffic.rivals[3]
			var gap:float=g.distance-white.s
			if g.traffic.rank<6 and _racing(white) and gap>g.traffic.WAKE_MIN and gap<g.traffic.WAKE_RANGE and absf(white.x-g.pilot.lateral)<2.25 and absf(white.deck+white.air-g.pilot.deck-g.pilot.air)<1.:
				choices.append(&"bai_crew_night_v2")
			if _behind(white,yan):
				if last==base: choices.append(&"bai_crew_night_again")
				elif last!=base+"_again": choices.append(&"bai_crew_night")
				choices.append(&"yan_crew_night_slow")
			elif _behind(yan,white):
				choices.append(&"bai_crew_night_back")
	choices.erase(StringName(last))
	if choices.size()>1: choices.erase(StringName(previous))
	return choices

func _crew_pick(g) -> StringName:
	var choices:=_crew_choices(g)
	return choices[crew_rng.randi_range(0,choices.size()-1)] if not choices.is_empty() else &""

func _crew_replies(g,id:StringName) -> Array:
	if id==&"zi_crew_corner": return [pedal_reply]
	if id==&"chi_crew_watch_early" and crew_rng.randf()<.5: return [&"crew_watch_guess",&"chi_guess"]
	if id==&"zi_crew_corner_v2" and crew_rng.randf()<.5: return [&"crew_fuel_swap",&"zi_fuel_swap"]
	if id==&"chi_crew_watch_close":
		# The finish snapshot can still contain unfinished racers. Never
		# convert remaining distance into a made-up time gap.
		var board:Array=g.story.rows.back().standings
		var delta:float=board[1].get("time",INF)-board[0].get("time",INF)
		if delta>0. and delta<.0995: return [&"chi_gap",&"crew_tenth"]
	return REPLIES.get(id,[])

func _crew(t,s:float) -> void:
	if crew_attempted or not CREW.has(race) or s>4200. or silence<1.25: return
	if s<crew_at: return
	if t.banter.pending!=&"" or t.banter.waiting_for_driver() or t.impacts.pending or t.banter.full_due or t.live.pending!=&"": return
	if race==5 and turn_start>=0. and s<2800.: return
	var g=t.g
	if g.speed<42. or g.arcade.shields==0 or t.damage_age<1.4 or t.choices.pending!=&"" or not t.trip.audible(): return
	# If the player passed the first ramp on the ground, the second
	# truck decides Lan's response. Let that decision resolve first.
	if race==7 and t.choices.dodge_first:
		for truck in g.traffic.actors:
			if truck.active and truck.ramp_truck and truck.serial==1 and truck.anchor>g.distance: return
	var id:=_crew_pick(g)
	if id==&"": return
	crew_attempted=true
	var tail:=_crew_replies(g,id)
	# Reserve the entire exchange even at strip speed. Never squeeze a
	# question in at the expense of a jump call or the challenge setup.
	var slot:=_duration(id,tail)+1.
	if cues[0][0]-s<slot*g.arcade.STRIP_BOOST_SPEED or t._approaching_event(slot): return
	if t.once(id):
		crew_take=id
		crew_end=id if tail.is_empty() else tail.back()
		# Save after Yan actually answers even when White has since passed.
		if id==&"bai_crew_night_again": crew_end=&"yan_keep"
		replies=tail.duplicate()
		_start(t,id,id,id,true)

func aside(key:StringName) -> bool:
	return key in [&"miles_glass_pause",&"miles_beat_d",&"miles_bell",&"miles_home",&"miles_mic",&"miles_radar"]

func _broadcast(t,s:float,dt:float) -> void:
	if mission==PHOTO or Audio.showcase:
		replies.clear()
		on_air=&""
		return
	# The last cue can have replies even after the distance cursor is done.
	_listen(t,s)
	if cursor>=cues.size(): return
	if Audio.radio_left>0. or t.quiet>0.: silence=0.
	else: silence+=dt
	_crew(t,s)
	var g=t.g
	while cursor<cues.size() and s>=cues[cursor][0]:
		var cue:Array=cues[cursor]
		if aside(cue[1]) and (t.live.pending!=&"" or t.banter.pending!=&"" or t.impacts.pending or g.elapsed-maxf(t.live.last_call,t.banter.last_comment)<7.):
			cursor+=1
			continue
		if mission==PHOTO and settled and cue[1]==&"miles_lens_first":
			var age:float=g.elapsed-(result_until-3.2)
			if age<.52: return
			if age>t.REACTION_WINDOW or value<1 or value>6:
				cursor+=1
				continue
		var until:float=cues[cursor+1][0] if cursor+1<cues.size() else g.Book.FINISH
		# On Windring and Harbour the first visible ramp may arrive after
		# the optional banter slot. Never let banter displace the setup.
		if cue[1]==&"ling_miles_box": until=cues[2][0]
		# A lane call can move up to the next beat if its target moved.
		var limited:bool=cue.size()>2 and cue[1] not in [&"miles_high",&"miles_lastnote",&"miles_stamp",&"miles_thrusters",&"miles_next",&"miles_rain_tide",&"miles_beat_c",&"miles_beat_e",&"miles_glass_gaps"]
		if (limited and s>cue[2]) or s>=until or not t.trip.audible():
			cursor+=1
			continue
		if cue[1]==&"miles_wind" and (g.elapsed-launched_at>4. or g.distance-g.flight.arc>1100.):
			cursor+=1
			continue
		if cue[1]==&"miles_glass_two" and value>=3:
			cursor+=1
			continue
		if cue[1]==&"miles_rain_got" and completed.get(&"yan_miles_fast")==&"yan_miles_fast":
			cursor+=1
			continue
		if cue[1]==&"miles_bell" and settled and value==0:
			cursor+=1
			continue
		if cue[1]==&"miles_signed" and airborne: return
		if mission==LANDINGS and value>=TARGET[LANDINGS] and cue[1] in [&"ling_miles_rule",&"miles_signed"]:
			cursor+=1
			continue
		# A direct answer follows the navigator, before the finish takes priority.
		var gap:=.55 if mission==PHOTO or cue[1] in [&"ling_miles_box",&"ling_miles_paid",&"miles_full"] else 4.
		if silence<gap or g.speed<36. or t.damage_age<1.1 or t.choices.pending!=&"": return
		if not _has_context(cue):
			cursor+=1
			continue
		var base:=_branch(cue[1],g)
		# Keep the original mission deadline. A finish take belongs to the
		# approach to the actual line, even after a short challenge.
		if base==&"miles_finish" and g.Book.FINISH-s>1550.: return
		# The neutral take acknowledges progress without saying the HUD just
		# changed. Re-evaluate freshness if a warning held the radio.
		var late:bool=base==&"miles_signed" and g.elapsed-landed_at>t.REACTION_WINDOW
		var pick:=_context_take(t,base,base if late else _take(base,g.profile.outer_takes))
		var id:=_performance(base,pick)
		if not Audio.sounds.has(id):
			cursor+=1
			continue
		if base==&"miles_finish" and g.night.voice.reserved(g.night,Audio.call_length(id)+.5): return
		if not _in_view(t,base,id): return
		var tail:=_exchange(base,id)
		# These questions have a specific answer. Wait for the whole
		# exchange to fit or let it expire before starting the question.
		if id==&"miles_lens_far_v2" and not _fits(t,s,id,tail):
			id=&"miles_lens_far"
			pick=id
			tail=[]
		if (base==&"miles_port" or id==&"miles_rain_got") and not _fits(t,s,id,tail): return
		if id==&"miles_less_two" and not _fits(t,s,id,tail):
			tail=[&"ling_miles_tip_mic"]
		if not _fits(t,s,id,tail):
			# A routine cue still makes sense on its own. Do not start a
			# wager at the finish if there is no time to settle it.
			if tail.is_empty(): return
			tail.clear()
			id=pick
			if not _fits(t,s,id,tail): return
		if t.once(id):
			if base==&"miles_finish": t.jokes[id]=true
			replies=tail
			_start(t,cue[1],base,id)
			if aside(cue[1]): t.priority=0
			if cue[1]==&"miles_full":
				# Keep Ling's answer right next to Lan's result. The special
				# exchanges already include that answer.
				if not tail.is_empty(): cursor+=1
				else: cues[cursor+1][0]=s
			if id==pick or mission==PHOTO:
				g.profile.outer_takes[String(base)]=String(id)
				g.profile.outer_takes[str(race)+"/"+String(base)]=String(id)
			if remembered: g.profile.save()
			else: _remember(t)
			# Keep normal speech priority. A genuine warning (e.g. last shield)
			# can still preempt a line, but a routine scrape must not chop it up.
			silence=0.
			cursor+=1
		return
