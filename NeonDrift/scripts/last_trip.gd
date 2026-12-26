extends RefCounted
## The directions she actually gave and the routes the pilot committed to.
## A chapter retry discards only that attempt. The old card stays in the
## profile until the entire new story reaches its ending.
var last := {}
var current := {}
var advised := false

static func read(raw) -> Dictionary:
	if not raw is Dictionary: return {}
	var card := {}
	for key in ["fork","order","river","guide"]:
		var value = raw.get(key)
		if (value is float or value is int) and is_finite(value) and absf(value)<=1. and value==int(value):
			if key!="order" or value!=0: card[key]=int(value)
	for key in ["high","waited"]:
		if raw.get(key) is bool: card[key]=raw[key]
	if raw.get("said") is Array:
		card.said=[]
		for id in raw.said:
			if id is String and id.begins_with("lap_") and id not in card.said and Audio.TOWER.has(StringName(id)):
				card.said.append(id)
	return card

func begin(g) -> void:
	advised=false
	last={}
	if g.story.active and not g.demo and not g.story.auto and g.story.first==0 and not g.story.preview_link and g.story.preview==0.:
		last=g.profile.previous_run

func audible() -> bool:
	return Audio.voice_enabled and not Audio.showcase and not AudioServer.is_bus_mute(0)

func cue(id:StringName) -> void:
	# Muted calls still advance the radio clock. They aren't instructions
	# the player could have followed. Exclude bluffs and free choice too.
	if id in [&"gold",&"blue",&"quick_gold",&"quick_blue",&"atrium_l",&"atrium_r",
			&"upper_call",&"retake",&"radio_03",&"count_in",
			&"guide_mid",&"guide_safe",&"guide_left",&"guide_right"]:
		advised=audible()

func complete(t) -> void:
	match t.chapter:
		0:
			if t.clean and t.chosen!=t.NONE:
				current.fork=t.chosen
				if advised and t.plan!=t.NONE: current.order=t.plan
		1:
			if advised and (t.passed_ramp or (t.upper and t.upper_exit_at>=0.)):
				current.high=t.upper
		2:
			if not advised: return
			if t.heard.has(&"count_good") or t.heard.has(&"count_heard") or t.heard.has(&"count_echo"):
				current.waited=true
			elif t.heard.has(&"count_jump") or t.heard.has(&"count_before"):
				current.waited=false
		3:
			if t.chosen!=t.NONE:
				current.river=t.chosen
				if advised and t.plan!=t.NONE: current.guide=t.plan

func finished() -> Dictionary:
	var result:=current.duplicate()
	if last.has("said"): result.said=last.said.duplicate()
	return result

func followed() -> bool:
	return last.has("order") and last.order==last.get("fork") and last.get("high",false) \
		and last.get("waited",false) and last.has("guide") and last.guide==last.get("river")

func changed_course() -> bool:
	return last.has("order") and last.order==last.get("fork") and last.order==current.get("order") \
		and current.has("fork") and current.fork!=last.fork

func fork(t) -> StringName:
	if not last.has("fork") or not last.has("order"): return &""
	if t.chosen==t.plan:
		if last.order!=t.plan or last.fork==last.order: return &""
		if last.fork==0: return &"lap_listen_m"
		return &"lap_listen_l" if t.plan<0 else &"lap_listen_r"
	if last.fork==t.chosen:
		if t.chosen==0: return &"lap_same_middle"
		if last.order!=last.fork: return &""
		return &"lap_stuck_l" if t.chosen<0 else &"lap_stuck_r"
	if last.fork!=last.order or t.plan!=last.order: return &""
	if t.chosen==0: return &"lap_middle_l" if last.fork<0 else &"lap_middle_r"
	if t.chosen<0: return &"lap_left"
	return &"lap_turn" if followed() else &"lap_right"

func upper() -> StringName:
	if not last.has("high"): return &""
	if not last.high: return &"lap_return"
	return &"lap_above" if changed_course() else &""

func river(t) -> StringName:
	if t.chosen==t.plan or t.chosen!=last.get("river") or not last.has("guide"): return &""
	if t.chosen!=0: return &"lap_swap"
	return &"lap_straight" if last.guide!=0 else &""

# Use the existing reply slot. Keep the original consequence for later
# chapters, but only mark the new line used after it gets airtime.
func play(t,id:StringName,reply:StringName=&"") -> bool:
	if id==&"" or last.is_empty() or (not advised and t.chapter!=4) or not audible(): return false
	if String(id) in last.get("said",[]) or not t._banter(id): return false
	if not last.has("said"): last.said=[]
	last.said.append(String(id))
	# A player can quit before the next checkpoint. Only save the receipt,
	# never the in-progress choices, against the previous completed run.
	t.g.profile.save()
	if reply!=&"": t.heard[reply]=true
	return true
