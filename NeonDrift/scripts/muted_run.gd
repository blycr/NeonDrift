extends RefCounted
## One real mute interval, never a difference of lifetime stats. The instant
## replay, menu fly-through and cinematic road between races don't count.
const VEHICLES := [&"racer",&"hauler",&"patrol"]
var meters := 0.
var seconds := 0.
var last_hit := -100.
var source: StringName = &""
var hits := 0
var collisions := 0
var repairs := 0
var near := 0
var scrapes := 0
var rails := 0
var gates := 0
var kills := 0
var shots := 0
var wreck := false
var retry := false
var engine_only := true
var start_rank := 0
var rank := 0
var worst := 0
var finish := 0
var segment := 0.
var start_shields := -1

func begin(g) -> void:
	if g.phase!=g.Phase.PAUSED: return
	start_shields = g.arcade.shields
	if g.story.active and not g.boss() and g.elapsed>.2:
		start_rank = g.traffic.rank
		rank = start_rank
		worst = rank

func drive(g, delta_m: float, dt: float) -> void:
	seconds += dt
	meters += maxf(delta_m,0.)
	segment += maxf(delta_m,0.)
	if start_shields<0: start_shields = g.arcade.shields
	if g.profile.settings.music>0 or g.profile.settings.sfx==0 or g.profile.settings.master==0:
		engine_only = false
	if not g.story.active or g.boss() or g.elapsed<.2: return
	rank = g.traffic.rank
	if start_rank==0: start_rank = rank
	worst = maxi(worst,rank)

func crossed(place: int) -> void:
	finish = place
	segment = 0.
	start_rank = 0
	worst = 0
	rank = 0
	start_shields = -1
	source = &""
	last_hit = -100.
	repairs = 0

func event(kind: StringName, what: StringName) -> void:
	match kind:
		&"damage":
			hits += 1
			source = what
			last_hit = seconds
			repairs = 0
			if what in VEHICLES: collisions += 1
		&"crash": wreck = true
		&"lance": shots += 1
		&"scrape":
			scrapes += 1
			if what==&"rail": rails += 1
		&"reward":
			match what:
				&"repair": repairs += 1
				&"gate": gates += 1
				&"kill": kills += 1
				&"near",&"shift_near": near += 1

func just_crashed() -> bool:
	return source in VEHICLES and seconds-last_hit<=6.

func reply(g, previous: StringName, played: Dictionary) -> StringName:
	var live: bool = g.phase==g.Phase.PAUSED
	var clean := hits==0 and scrapes==0 and kills==0
	var options: Array[StringName] = []
	if wreck or (retry and meters<500.): options.append(&"unmute_wreck")
	if live and source!=&"" and g.arcade.shields==0: options.append(&"unmute_empty")
	if live and repairs>0 and source in VEHICLES and g.arcade.shields==3:
		options.append(&"unmute_repair")
	if just_crashed() and previous==&"bump": options.append(&"unmute_repeat")
	if collisions==2 and hits==2: options.append(&"unmute_twice")
	if just_crashed(): options.append(&"unmute_bump")
	if seconds-last_hit<9.:
		if source==&"wall": options.append(&"unmute_wall")
		if source==&"laser": options.append(&"unmute_laser")
	if shots>1: options.append(&"unmute_boss")
	elif shots==1: options.append(&"unmute_shot")
	if segment<1200.:
		if finish==1: options.append(&"unmute_win")
		elif finish==2: options.append(&"unmute_photo")
	if meters<8. and seconds>=12.: options.append(&"unmute_still")
	if meters>=100. and live and segment>=100. and start_rank>0:
		if rank==1:
			if start_rank==6: options.append(&"unmute_chase")
			if start_rank==1 and worst>1: options.append(&"unmute_back")
			if start_rank>1: options.append(&"unmute_first")
			if worst==1 and segment>=1000.: options.append(&"unmute_hold")
		elif start_rank==1: options.append(&"unmute_drop")
		elif start_rank-rank==2: options.append(&"unmute_two")
		elif start_rank-rank>=3: options.append(&"unmute_gain")
		elif rank==6 and start_rank<6: options.append(&"unmute_last")
	if rails>=3: options.append(&"unmute_rail")
	if kills>0: options.append(&"unmute_kill")
	if clean:
		if previous==&"bump" and meters>=1000.: options.append(&"unmute_better")
		if near>=3: options.append(&"unmute_near")
		if gates>=3: options.append(&"unmute_gate")
		if meters>=2000.: options.append(&"unmute_clean")
	if live and source!=&"" and g.arcade.shields<start_shields:
		options.append(&"unmute_scrape")
	if engine_only and meters>=450.: options.append(&"unmute_music")
	if meters>=3000.: options.append(&"unmute_long")
	if clean and meters>=400.: options.append(&"unmute_steady")
	if meters>=65.: options.append(&"unmute_short")
	if options.is_empty() and seconds<12. and hits==0: options.append(&"dial_back")
	for line in options:
		if not played.has(line): return line
	return &""
