extends RefCounted
## The promise belongs to the driver's local calendar, not the race clock.
const Book = preload("res://scripts/story.gd")
const LEAD := 8.
var active := false
var greeting: StringName
var elapsed := 0.
var deck: AudioStreamPlayer
var position := 0.
var remaining := 0.
var follow: StringName

static func local_stamp() -> int:
	# Encode local date fields together. Crossing midnight can take one second.
	return Time.get_unix_time_from_datetime_dict(Time.get_datetime_dict_from_system(false))

static func snapshot() -> Dictionary:
	var deck: AudioStreamPlayer = Audio.decks[Audio.current]
	var song: StringName = deck.get_meta("sound",&"")
	if song not in Book.MUSIC or not deck.playing or not deck.stream: return {}
	var at := deck.get_playback_position()+AudioServer.get_time_since_last_mix()-AudioServer.get_output_latency()
	return {"song":String(song),"cue":fposmod(at,deck.stream.get_length()),"agreed":local_stamp()}

static func read(value:Variant) -> Dictionary:
	if not value is Dictionary: return {}
	var song = value.get("song")
	if not song is String or StringName(song) not in Book.MUSIC: return {}
	var cue = value.get("cue")
	var agreed = value.get("agreed")
	if not (cue is float or cue is int) or not is_finite(cue) or cue<0. or cue>=86400.: return {}
	if not (agreed is float or agreed is int) or not is_finite(agreed) or agreed<1. or agreed>253402300799.: return {}
	return {"song":song,"cue":float(cue),"agreed":int(agreed)}

static func line_for(agreed:int,now:int) -> StringName:
	var days:=floori(now/86400.)-floori(agreed/86400.)
	if days<=0: return &""
	if days>1: return &"encore_late"
	if now-agreed<3600: return &"encore_midnight"
	return &"encore_today"

func start(profile) -> bool:
	var date:Dictionary=profile.listening_date
	if date.is_empty() or not profile.settings.voice or profile.settings.master==0 or profile.settings.music==0: return false
	greeting=line_for(date.agreed,local_stamp())
	if greeting==&"": return false
	var song:=StringName(date.song)
	if not Audio.sounds.has(song) or not Audio.sounds.has(greeting): return false
	var duration:float=Audio.sounds[song].get_length()
	var seek:=fposmod(date.cue-LEAD,duration)
	Audio.music(song,.48,1.,seek)
	deck=Audio.decks[Audio.current]
	position=seek
	remaining=duration+1.6
	follow=&"encore_full"
	elapsed=0.
	active=true
	print("ENCORE song=",song," seek=",snappedf(seek,.001)," cue=",snappedf(date.cue,.001)," greeting=",greeting)
	return true

func step(game,dt:float) -> void:
	if follow!=&"": _listen(game)
	if greeting==&"": return
	elapsed+=dt
	if game.ui.page not in [&"intro",&"menu",&"chapters",&"help",&"demo"]:
		greeting=&""
		return
	if elapsed<1.05: return
	Audio.menu_speak(greeting)
	if Audio.menu_key!=greeting or not Audio.menu_voice.playing: return
	# One hello. Keep the deck active through the menu and let the song play.
	print("ENCORE answered ",greeting)
	greeting=&""
	game.profile.listening_date={}
	if not game.profile.save(): push_warning("Could not save the listening date")

func interrupt() -> void:
	# Leave the song and the original hello alone.
	follow=&""

func _listen(game) -> void:
	if game.ui.page not in [&"intro",&"menu",&"demo"] or not Audio.voice_enabled or game.profile.settings.music==0 or game.profile.settings.master==0:
		interrupt()
		return
	if deck!=Audio.decks[Audio.current] or not deck.playing:
		interrupt()
		return
	if deck.stream_paused: return
	_advance(deck.get_playback_position(),deck.stream.get_length())
	if remaining>0.: return
	if greeting!=&"" or Audio.menu_left>0. or Audio.radio_left>0.:
		interrupt()
		return
	Audio.menu_speak(follow)
	print("ENCORE listened ",follow," position=",snappedf(position,.01))
	if follow==&"encore_full" and Audio.menu_key==follow:
		follow=&"encore_stay"
		remaining=Audio.menu_left+3.65
	else: interrupt()

func _advance(now:float,duration:float) -> void:
	# Starting in the last bar can put the first wrap only seconds from boot.
	# Count playback across that seam and ignore seek jumps or a stalled deck.
	var delta:=now-position
	position=now
	if delta < -duration*.5: delta+=duration
	if delta>0. and delta<1.5: remaining-=delta

func stop() -> void:
	interrupt()
	deck=null
	if Audio.menu_key.begins_with("encore_"): Audio.stop_menu_voice()
	active=false
