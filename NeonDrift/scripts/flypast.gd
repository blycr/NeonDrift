extends Node3D
## Dusk Grid display team. One inertial frame for the whole pass, even on bends.
const Geo=preload("res://scripts/geometry.gd")
const PINION=preload("res://assets/fleet/pinion.res")
const SCALE:=2.22
const COLORS:=[Color("ffab42"),Color("52ddff"),Color("52ddff")]
const NOZZLE:=Vector3(.595,-.053,2.053)
const SAMPLES:=10
const DURATION:=4.6
var squad:Array[MeshInstance3D]=[]
var wakes:=ImmediateMesh.new()
var plume:=Geo.paint(preload("res://shaders/flypast.gdshader"))
var start:=Vector3.ZERO
var entry:=0.
var pace:=0.
var hand:=1.
var rise:=0.
var sweep:=false

func setup(art) -> void:
	var finish:=Geo.paint(preload("res://shaders/airframe.gdshader"))
	for key in ["enamel","orm","emit"]:
		finish.set_shader_parameter(key,art.fleet.get_shader_parameter(key))
	for i in COLORS.size():
		var jet:=Geo.place(self,"Flight%d"%i,art.designs[&"racer"])
		jet.material_override=finish
		jet.set_instance_shader_parameter("livery",COLORS[i])
		# Reuse the segmented outer foils with the fleet finish, clear of both turbines.
		for side:float in [-1.,1.]:
			var foil:=Geo.place(jet,"Foil",PINION)
			foil.material_override=finish
			foil.set_instance_shader_parameter("foil",true)
			foil.set_instance_shader_parameter("livery",COLORS[i])
			foil.transform=Transform3D(Basis(Vector3(.057*side,0,.033),Vector3(0,.018,0),Vector3(0,0,.083)),Vector3(.35*side,-.03,-.23))
		squad.append(jet)
	Geo.place(self,"Exhaust",wakes)

func _anchor(course) -> Vector3:
	return Vector3(course.anchor_x,course.anchor_y,course.anchor_z)

func launch(course,s:float,speed:float,phase:float,cycle:int) -> void:
	entry=phase
	var gate:Transform3D=course.frame(s)
	start=gate.origin+_anchor(course)
	basis=Basis.looking_at(-gate.basis.z.slide(Vector3.UP),Vector3.UP)
	sweep=cycle%2==1
	# Leave room for the acceleration pad immediately after the second tunnel.
	pace=maxf(speed+8.,minf(154.,speed*1.35)) if sweep else speed+49.
	var ahead:Vector3=basis.inverse()*(course.frame(s+pace*1.35).origin-gate.origin)
	hand=signf(ahead.x) if absf(ahead.x)>12. else (-1. if sweep else 1.)
	rise=clampf(ahead.y/1.35,0.,12.)

func _path(i:int,t:float) -> Vector3:
	if sweep:
		# Cross ahead in echelon, banking away from the bridge.
		var turn:=t-.4*i-1.5
		return Vector3(hand*(108.*turn+6.*turn*turn),21.+2.*i+rise*t+4.*turn*turn,
			-113.+8.*i-pace*t+9.*turn*turn)
	# Lead pulls up while the two wingmen break left and right.
	var age:=t-i*.35
	var peel:=maxf(0.,age-1.27)
	var x:=-21.+15.*t-2.7*t*t
	if i>0: x=(1. if i==1 else -1.)*(38.-15.*age+17.*peel*peel)
	var y:=16.+.4*i+rise*t+1.9*(age-1.1)*(age-1.1)
	y+=(13. if i==0 else 5.)*peel*peel
	return Vector3(hand*x,y,13.+17.*i-pace*t)

func _pose(i:int,t:float) -> Transform3D:
	var p:=_path(i,t)
	var dir:=(_path(i,t+.02)-_path(i,t-.02)).normalized()
	var frame:=Basis.looking_at(dir,Vector3.UP)
	# Average the upcoming lateral acceleration so the roll leads the turn.
	const SPAN:=.36
	var look:=t+.12
	var accel:=(_path(i,look+SPAN)+_path(i,look-SPAN)-2.*_path(i,look))/(SPAN*SPAN)
	var bank:=atan2(accel.dot(frame.x),45.)
	var size:=2.68 if sweep else SCALE
	return Transform3D(frame.rotated(dir,bank).scaled(Vector3.ONE*size),p)

func fly(course,phase:float,eye:Vector3) -> void:
	var t:=phase-entry
	position=start-_anchor(course)
	var camera:=to_local(eye)
	wakes.clear_surfaces()
	for i in squad.size():
		var jet:=squad[i]
		if sweep and i==2:
			jet.hide()
			continue
		var pose:=_pose(i,t)
		jet.transform=pose
		var fade:=smoothstep(215.,365.,camera.distance_to(pose.origin))
		fade=maxf(fade,smoothstep(DURATION-1.,DURATION,t))
		jet.visible=fade<1.
		if not jet.visible: continue
		jet.transparency=fade
		for foil in jet.get_children(): foil.transparency=fade
		# Sample the same flight curve backwards, including the rolling nozzle offsets.
		var history:Array[Transform3D]=[pose]
		var lifetime:=32./maxf(1.,_path(i,t+.5).distance_to(_path(i,t-.5)))
		for k in range(1,SAMPLES+1):
			history.append(_pose(i,t-lifetime*k/SAMPLES))
		for side:float in [-1.,1.]:
			var socket:=Vector3(NOZZLE.x*side,NOZZLE.y,NOZZLE.z)
			wakes.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP,plume)
			var tint:Color=COLORS[i]
			tint.a=1.-fade
			wakes.surface_set_color(tint)
			for k in SAMPLES+1:
				var u:=float(k)/SAMPLES
				var past:=history[k]
				var point:=past*socket
				var edge:=past.basis.z.cross(camera-point).normalized()*(.54+.14*u)
				wakes.surface_set_uv(Vector2(0.,u))
				wakes.surface_add_vertex(point-edge)
				wakes.surface_set_uv(Vector2(1.,u))
				wakes.surface_add_vertex(point+edge)
			wakes.surface_end()
