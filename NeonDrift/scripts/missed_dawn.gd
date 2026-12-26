extends RefCounted
## A single undelivered line from the ending. Only the driver's switch can start it.
const Calendar = preload("res://scripts/encore.gd")
const CUT := &"unmute_dawn_cut"
const AGAIN := &"unmute_dawn_again"
const KEPT := &"unmute_dawn_kept"
var finished := 0
var take: StringName = &""
var progress := 0
var queue: Array[StringName] = []
var delay := 0.
var active: bool:
	get: return not queue.is_empty()

func remember(heard: Dictionary) -> void:
	if finished!=0: return
	finished = Calendar.local_stamp()
	if heard.has(&"seat_dawn"): take = &"seat_dawn"
	elif heard.has(&"radio_12"): take = &"radio_12"
	else: take = CUT

func data() -> Dictionary:
	if finished<0: return {"delivered":true}
	if finished==0: return {}
	return {"finished":finished,"take":String(take),"progress":progress}

func read(value: Variant) -> void:
	queue.clear()
	finished = 0
	take = &""
	progress = 0
	if not value is Dictionary: return
	if value.get("delivered") is bool and value.delivered:
		finished = -1
		return
	var stamp = value.get("finished")
	var key = value.get("take")
	var part = value.get("progress",0)
	if not (stamp is int or stamp is float) or not is_finite(stamp) or stamp<1 or stamp>253402300799: return
	if not key is String or StringName(key) not in [&"seat_dawn",&"radio_12",CUT]: return
	# Godot JSON reads the saved integer as a float.
	if not (part is int or part is float) or (part!=0 and part!=1 and part!=2): return
	finished = int(stamp)
	take = StringName(key)
	progress = int(part)

func reopen(now: int = Calendar.local_stamp()) -> bool:
	if finished<=0: return false
	var when := Calendar.line_for(finished,now)
	if when==&"":
		# An actual same-day return gets the normal driving report.
		if now>=finished: finished = 0
		return false
	queue.clear()
	if take!=CUT:
		if progress==0:
			match when:
				&"encore_today": queue.append(&"unmute_dawn_next")
				&"encore_midnight": queue.append(&"unmute_dawn_midnight")
				&"encore_late": queue.append(&"unmute_dawn_late")
			queue.append(KEPT)
		elif progress==1:
			queue.append(AGAIN)
	# Use the exact mono or passenger-side take selected by the real ending.
	queue.append(take)
	delay = .82
	return true

func step(g,dt: float) -> void:
	if not Audio.voice_enabled or (not Audio.frozen and Audio.radio_active()):
		queue.clear()
		return
	if Audio.menu_left>0. or g.profile.settings.master==0: return
	delay -= dt
	if delay>0.: return
	var id := queue[0]
	Audio.menu_speak(id)
	if Audio.menu_key!=id or not Audio.menu_voice.playing:
		queue.clear()
		return
	queue.pop_front()
	delay = 1.15 if id==KEPT else .68
	if id==take: finished = -1
	elif id==AGAIN: progress = 2
	else: progress = 1
	if not g.profile.save(): push_warning("Could not save the ending callback")
