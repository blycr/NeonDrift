extends Node
# Art audit: captures stills from a normal autopilot run of one track.
# Usage: -- --spotlight N --demo --full --check=art_tour --art-out=DIR [--art-every=3] [--art-from=0]
var mode:String
var g
var out:=""
var every:=3.
var from:=0.
var clock:=0.
var next:=0.
var shots:=0
var index:=PackedStringArray()
var ended:=-1.
var tail:=1.

func _ready() -> void:
	g=get_parent()
	process_physics_priority=64
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--art-out="): out=a.trim_prefix("--art-out=")
		if a.begins_with("--art-every="): every=float(a.trim_prefix("--art-every="))
		if a.begins_with("--art-from="): from=float(a.trim_prefix("--art-from="))
		if a.begins_with("--art-tail="): tail=float(a.trim_prefix("--art-tail="))
	DirAccess.make_dir_recursive_absolute(out)
	next=from
	if OS.get_cmdline_user_args().has("--art-clean"):
		g.get_node("Instruments").visible=false

func _physics_process(dt:float) -> void:
	var P=g.Phase
	if g.phase in [P.RUNNING,P.CROSS,P.CRASH,P.ENDING]: clock+=dt
	if ended<0. and g.phase in [P.STANDINGS,P.RESULTS,P.ENDING]: ended=clock
	if clock>=next and g.phase in [P.RUNNING,P.CROSS,P.CRASH,P.ENDING]:
		next+=every
		_shot.call_deferred("t%04d"%int(round(clock)))
	if (ended>=0. and clock>ended+tail) or clock>420. or (ended>=0. and g.phase==P.RESULTS):
		_finish()

func _shot(label:String) -> void:
	await RenderingServer.frame_post_draw
	var img:=get_viewport().get_texture().get_image()
	img.save_jpg(out.path_join(label+".jpg"),.86)
	shots+=1
	index.append("%s\t%.0f\t%.1f\t%s"%[label,g.distance,g.speed*3.6,g.road.course.scenery(g.distance) if g.road.course.has_method("scenery") else ""])

func _finish() -> void:
	set_physics_process(false)
	var f:=FileAccess.open(out.path_join("index.tsv"),FileAccess.WRITE)
	if f: f.store_string("\n".join(index)+"\n")
	print("ART shots=",shots," clock=",clock)
	get_tree().quit(0)
