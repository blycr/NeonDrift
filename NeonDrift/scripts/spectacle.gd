extends Node3D
# Non-colliding choreography. All set pieces share the rebased highway coordinates.
const Geo=preload("res://scripts/geometry.gd")
const Flypast=preload("res://scripts/flypast.gd")
const AZURE:=Color("46daff")
const SUN:=Color("ffb453")
const VIOLET:=Color("b873ff")
var game
var flight:=Flypast.new()
var groups:Array[Node3D]=[]
var paint:Array[ShaderMaterial]=[]
var last_cue:=-1
var chapter:=-1
var strength:=0.
var phase:=0.

func _arc(mesh,rad:float,start:float,end:float,width:float,ink:Color,n:int) -> void:
	for i in n:
		var a:=lerpf(start,end,float(i)/n)
		var b:=lerpf(start,end,float(i+1)/n)
		mesh.beam(Vector3(cos(a),sin(a),0)*rad,Vector3(cos(b),sin(b),0)*rad,width,ink)

func _clone(index:int,geo,count:int) -> void:
	var mesh=geo.mesh(paint[index])
	for i in count:Geo.place(groups[index],"Span%d"%i,mesh)

func _bolt(mesh,rng:RandomNumberGenerator,p:Vector3,q:Vector3,w:float,branches:bool) -> void:
	var last:=p
	var n:=19 if branches else 8
	for i in n:
		var t:=float(i+1)/n
		var tip:=p.lerp(q,t)+Vector3(rng.randf_range(-1.7,1.7),rng.randf_range(-.8,.8),rng.randf_range(-1.,1.))*sin(t*PI)
		mesh.beam(last,tip,w*(1.-t*.6),Color("bbeaff") if branches else VIOLET)
		if branches and i%4==2:
			_bolt(mesh,rng,tip,tip+Vector3(rng.randf_range(-9.,9.),-8.,-3.),w*.41,false)
		last=tip

func setup(root) -> void:
	game=root
	for i in 5:
		var group:=flight if i==0 else Node3D.new()
		add_child(group)
		groups.append(group)
		var mat:=ShaderMaterial.new()
		mat.shader=preload("res://shaders/stage_light.gdshader")
		paint.append(mat)
	flight.setup(game.traffic.art)
	var helix:=Geo.new()
	const Induction=preload("res://scripts/induction.gd")
	Induction.rotor(helix,Vector3.ZERO,20.,9,.94)
	paint[1]=Induction.material()
	_clone(1,helix,9)
	var scan:=Geo.new()
	for side in [-1.,1.]:
		var corner:=Vector3(side*10.96,4.63,0.)
		scan.beam(Vector3(side*10.96,.6,0),corner,.12,VIOLET)
		scan.beam(corner,Vector3(side*7.74,8.21,0),.136,AZURE)
		scan.beam(Vector3(side*7.74,8.21,0),Vector3(side*2.44,8.21,0),.073,VIOLET)
	_clone(2,scan,22)
	var rng:=RandomNumberGenerator.new()
	rng.seed=25317
	for i in 5:
		var bolt:=Geo.new()
		_bolt(bolt,rng,Vector3(-11,52,0),Vector3(0,0,0),.57,true)
		Geo.place(groups[3],"Fork%d"%i,bolt.mesh(paint[3]))
	var corona:=Geo.new()
	for j in 10:
		var a:=TAU*j/10.
		_arc(corona,27.,a,a+.48,.33,SUN,20)
		_arc(corona,28.4,a+.14,a+.5,.128,Color("ff3852"),14)
		for k in 8:
			var v:=Vector3(cos(a+.06*k),sin(a+.06*k),0)
			corona.beam(v*28.,v*(30.+3.*sin(k*.42)),.14,SUN)
	_clone(4,corona,3)
	for g in groups:g.hide()

func present(enabled:bool) -> void:
	var id:int=game.story.chapter if enabled else -1
	if id!=chapter or game.elapsed<.1:
		last_cue=-1
		chapter=id
	var t:float=game.elapsed
	# The first formation clears the crest before the right-hander and tunnel.
	var cue_time:=t-(3.7 if id==0 else 5.)
	var cycle:=floori(cue_time/16.)
	phase=fposmod(cue_time,16.)
	strength=smoothstep(0.,.6,phase)*(1.-smoothstep(4.2,5.4,phase)) if cycle>=0 else 0.
	var boss=game.eclipse
	if id==4:
		if boss.finish:strength=1.
		elif boss.raid>=0.:strength=maxf(strength,sin(PI*boss.raid/boss.PASS_DURATION))
		if boss.death>=0.:strength=0.
	var beat:float=1.-fposmod(game.traffic.beat,1.)
	var dark:=strength*(.88-.32*beat) if id==2 else 0.
	var works=game.events.works
	var course=game.road.course
	var s:float=game.distance
	if id==0 and cycle>=0:
		# An interrupted pass stays off until the next cue. A cue that starts
		# inside the tunnel can still launch into clear sky at the exit.
		if cycle==last_cue:
			strength=1. if flight.visible and phase-flight.entry<Flypast.DURATION else 0.
		elif course.kind(s+minf(160.,game.speed*1.25))==course.TUNNEL:
			strength=0.
		if course.kind(s)==course.TUNNEL or course.fan(s)>0.:
			strength=0.
	if works.active_grid or works.titan.visible or works.wave.visible or course.moving(s) or game.events.horizons.visible:
		strength=0.
		dark=works.fade*.79
	game.hud.lens.set_shader_parameter("blackout",dark)
	game.road.asphalt.set_shader_parameter("blackout",dark)
	game.road.props.paint.set_shader_parameter("blackout",dark)
	game.road.props.glass.set_shader_parameter("blackout",dark)
	for i in 5:groups[i].visible=i==id and strength>.002
	if id<0 or strength<=.002:return
	if cycle!=last_cue:
		last_cue=cycle
		if id==0: flight.launch(course,s,game.speed,phase,cycle)
		if id==0 or id==1: Audio.play_once(&"overflight",-8.)
		elif id==3:Audio.play_once(&"thunder",-6.)
	if id==0:
		flight.fly(course,phase,game.camera.global_position)
		return
	var strength_now:=strength
	if id==2:strength_now*=.37+beat*.68
	if id==3:strength_now*=.58+exp(-fposmod(phase,.42)*7.)
	paint[id].set_shader_parameter("level",strength_now)
	var travel:=fposmod(s,32.)
	for i in groups[id].get_child_count():
		var part:MeshInstance3D=groups[id].get_child(i)
		var side:=1. if i%2==0 else -1.
		match id:
			1:
				var z:=i*32.-travel
				part.transparency=1.-strength*smoothstep(-18.,-8.,z)*(1.-smoothstep(142.,219.,z))
				part.visible=part.transparency<.999
				part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED if i<4 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				if not part.visible: continue
				var f:Transform3D=course.frame(s+z)
				part.transform=f.translated_local(Vector3.UP*5.).rotated_local(Vector3.BACK,(t*1.43+z*.021)*cos(cycle*PI))
			2:
				part.transform=course.frame(s+i*9.-fposmod(s,9.))
				part.transparency=clampf(.51-.49*cos(i*.78-game.traffic.beat*TAU),0.,.94)
			3:
				var age:=fposmod(phase-i*.42,2.1)
				part.visible=age<.79
				part.transparency=smoothstep(.19,.79,age)
				part.transform=course.frame(s+78.+i*32.-age*54.,side*(9.+i)).translated_local(Vector3.UP*9.)
			4:
				var ship:Transform3D=boss.art.ship.global_transform
				var scale_factor:=1.+i*.18
				if boss.finish:scale_factor*=1.-.17*boss.streak
				part.global_transform=ship.translated_local(Vector3.FORWARD*(9.+i*3.)).rotated_local(Vector3.BACK,side*t*.44+i).scaled_local(Vector3.ONE*scale_factor)
