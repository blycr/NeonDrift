extends Node
## Exercise real cues through the same player pool used by a race.
var mode: String
var tick := 0
var empty := 0
var voices := 0
var propulsion: Array[WeakRef] = []
var skid_playback: WeakRef
var skid_db := -80.
@onready var game = get_parent()

func _ready() -> void:
	game.set_physics_process(false)
	voices = Audio.get_child_count()
	Audio.cue.connect(_observe)
	_observe(&"menu")

func _observe(id: StringName) -> void:
	for p: AudioStreamPlayer in Audio.get_children():
		if p.get_meta("sound",&"")==id and p.playing and p.stream and p.stream.get_length()>0.: return
	empty += 1

func _demand(ok: bool, msg: String) -> void:
	if not ok:
		push_error(msg+" at tick "+str(tick))
		set_physics_process(false)
		get_tree().quit(1)

func _physics_process(dt: float) -> void:
	tick += 1
	if mode=="meters":
		_meter()
		return
	var a = game.arcade
	if tick>=502 and tick<502+Audio.RADIO.size(): Audio.transmit(tick-501)
	if tick>=534 and tick<534+Audio.ACTION.size(): Audio.play_once(Audio.ACTION[tick-534])
	match tick:
		1:
			for id in Audio.FILES:
				var stream: AudioStream = Audio.sounds.get(id)
				_demand(ResourceLoader.exists(Audio.files[id]) or FileAccess.file_exists(Audio.files[id]),"missing "+id)
				_demand(stream!=null and stream.get_length()>0.,"duration "+id)
				if id in Audio.EFFECTS:
					_demand(Audio.files[id]=="res://assets/audio/%s.wav"%id,"sample "+id)
					_demand(stream is AudioStreamWAV and stream.loop_mode==AudioStreamWAV.LOOP_DISABLED,"one-shot "+id)
				print("ASSET ",id," ",Audio.files[id]," ",stream.get_length())
			for id in Audio.LOOP:
				var loop: AudioStreamWAV = Audio.sounds[String(id)+"_loop"]
				_demand(loop.loop_mode==AudioStreamWAV.LOOP_FORWARD and loop.loop_begin==0 and loop.loop_end==loop.data.size()/4,"full loop "+id)
			_shake()
			Audio.play_once(&"ui_move")
		2: Audio.music(&"midnight",.03)
		4: Audio.music(&"rain",.03)
		6: Audio.music(&"boss",.03)
		9: Audio.music(&"ending",.03)
		14: Audio.music(&"violet",.03)
		18: Audio.music(&"drive",.03)
		10: Audio.play_once(&"finish_burst")
		11: Audio.play_once(&"chapter_clear")
		12:
			Audio.weather = 1.
			Audio.play_once(&"thunder")
		8: Audio.play_once(&"ui_back")
		15: Audio.play_once(&"ui_select")
		24: game.start_run()
		84,144: Audio.play_once(&"countdown")
		204: game._launch()
		232:
			for p in Audio.decks: _demand(p.playing and p.volume_db>-14.,"crossfade")
			print("CROSSFADE dB ",Audio.decks[0].volume_db," / ",Audio.decks[1].volume_db)
		265: game.pause_run()
		340:
			_demand(Audio.loops[0].stream_paused and absf(Audio.bed-.35)<.01,"pause")
			print("PAUSE bed ",Audio.bed)
			game.resume_run()
		360,366,372,378,384: a.reward(&"cell",0.,0.)
		387:
			_demand(Audio.heard.get(&"combo")==1,"tier")
			a.reward(&"near",0.,0.)
		396: a.reward(&"repair",0.,0.)
		400: a.reward(&"gate",0.,0.)
		404:
			for p in Audio.loops.slice(0,3):
				var clip := p.stream as AudioStreamWAV
				_demand(clip.loop_mode==AudioStreamWAV.LOOP_FORWARD and clip.loop_end>clip.loop_begin,"loop")
				propulsion.append(weakref(p.get_stream_playback()))
		410: game._sound(&"approach",&"racer",0.,0.,0.)
		416: Audio.play_once(&"edge_left")
		422: Audio.play_once(&"edge_right")
		428: Audio.play_once(&"wash")
		434: Audio.play_once(&"landing")
		440: Audio.play_once(&"sonic_boom")
		446: Audio.play_once(&"slingshot")
		419: skid_playback=weakref(Audio.loops[5].get_stream_playback())
		420,437,460:
			var skid := Audio.loops[5]
			_demand(skid.playing and skid.get_stream_playback()==skid_playback.get_ref(),"continuous drift")
			_demand(skid.pitch_scale==1. and skid.volume_db>skid_db,"rising drift volume")
			skid_db=skid.volume_db
			print("SKID tier ",game.pilot.bank_level," dB ",skid_db)
		482:
			_demand(game.pilot.release==3 and Audio.heard.get(&"drift_charge")==1,"one skid through three tiers")
		497: _demand(not Audio.loops[5].playing,"drift fade out")
		615: Audio.play_once(&"knock_low")
		640: Audio.play_once(&"knock_high")
		665: Audio.play_once(&"knock_good")
		690: Audio.play_once(&"knock_bad")
		415: game._sound(&"warning",&"patrol",0.,0.,0.)
		475: game._sound(&"turn",&"patrol",0.,0.,0.)
		490: game._sound(&"warning",&"laser",0.,0.,0.)
		586:
			_demand(Audio.loops[3].playing,"warning")
			game._sound(&"sweep",&"laser",0.,0.,0.)
		594:
			_demand(not Audio.loops[3].playing,"warning end")
			for i in 3:
				var p := Audio.loops[i]
				_demand(p.playing and p.get_stream_playback()==propulsion[i].get_ref(),"duplicated loop")
				print("NATIVE LOOP ",p.name," pitch ",p.pitch_scale," dB ",p.volume_db," id ",p.get_instance_id())
			game._sound(&"boost_end",&"gate",0.,0.,0.)
			game._sound(&"depleted",&"manual",0.,0.,0.)
		610:
			_demand(not Audio.loops[2].playing,"boost release")
			a.damage(&"wall",0.,0.,0.)
			a.reward(&"repair",0.,0.)
		720,830,940,1050:
			a.damage(&"hauler",0.,0.,0.)
			if a.destroyed:
				Audio.stop_motors()
				Audio.bed_goal = .06
		1145: game._results()
		1230:
			for id in Audio.FILES: _demand(Audio.heard.has(id),"not played "+id)
			for p in Audio.loops: _demand(not p.playing,"stuck "+p.name)
			_demand(a.destroyed and Audio.misses==0 and empty==0 and Audio.get_child_count()==voices,"bank")
			print("PASS AUDIO logical=",Audio.heard.size()," plays=",Audio.plays," missing=",Audio.misses," empty=",empty," pool=",voices," heard=",Audio.heard)
			get_tree().quit()
	if tick>204 and tick<1050 and not Audio.frozen:
		if tick>=409 and tick<=481:
			game.pilot.update_bank(tick<481,1.,.6,110.,dt)
		Audio.dynamics(minf(142.,(tick-204)*.45),float(tick>=400 and tick<594),dt,0.,0.,0.,game.pilot.drift_charge())
		if tick>610: a.tick(dt,false,0.,0.)
		if tick>404 and tick<594:
			Audio.start_motors()
			Audio.play_loop(&"boost")

func _shake() -> void:
	for v in [Vector3(.04,0,0),Vector3(-1,0,1.46),Vector3(-1,1,0)]:
		var pos := PackedVector3Array()
		for level in 3:
			game.profile.settings.shake = level
			game._apply_settings()
			game.camera.follow(game.road.course,20.,0.,0.,1.,0.,v.x,v.y,v.z)
			pos.append(game.camera.position)
		var full := pos[0].distance_to(pos[2])
		_demand(full>.0001 and absf(pos[0].distance_to(pos[1])/full-.52)<.002,"shake")
		print("SHAKE crash/boost/damage ",v," off/mid/full delta ",0.," ",pos[0].distance_to(pos[1])," ",full)

func _meter() -> void:
	# Compare identical passages, with a settling interval for limiter + bus ramps.
	if tick==1:
		Audio.stop(&"menu")
		Audio.bed = 1.
		Audio.bed_goal = 1.
	if (tick-1)%60==0 and tick<=540:
		var index := (tick-1)/60
		var settings := {"master":100,"music":100,"sfx":100}
		settings[["master","music","sfx"][index/3]] = [100,50,0][index%3]
		Audio.apply_settings(settings)
		Audio.stop(&"menu")
		Audio.stop(&"damage")
		if index<6: Audio.music(&"menu",.01)
		else: Audio.play_once(&"damage")
		print("METERS ",index," ",settings)
	if tick==541:
		Audio.apply_settings({"master":100,"music":0,"sfx":100})
		Audio.start_motors()
		Audio.play_loop(&"boost")
	if tick>=541 and tick<790:
		Audio.dynamics(142.,1.,1./60.)
		if tick%60==0: print("LOOP POS ",tick," ",Audio.loops[0].get_playback_position()," ",Audio.loops[1].get_playback_position()," ",Audio.loops[2].get_playback_position())
	if tick==790:
		Audio.stop_motors()
		print("PASS METERS voices ",voices," ",Audio.heard)
		Audio.finish_capture()
