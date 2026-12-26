extends Node3D
## The bronze orrery stands over the shared exit, with a separate suspended
## sign over each bridge. All pieces remain above the highest jump.
const Geo=preload("res://scripts/geometry.gd")
const Track=preload("res://scripts/track.gd")
const Lathe=preload("res://scripts/induction.gd")
const GOLD:=Color("ffb341")
const ICE:=Color("2ceafa")
const STEEL:=Color("87899f")
const INK:=Color("201831")
const FOCUS:=Track.SPLIT+22.
var dials:Array[MeshInstance3D]=[]
var wings:Array[MeshInstance3D]=[]
var core:MeshInstance3D
var alloy:=Lathe.material()

func _ready() -> void:
	var skin:=Geo.paint(preload("res://shaders/meridian.gdshader"))
	skin.set_shader_parameter("metal",preload("res://assets/fleet/binder.png"))
	var planet:=SphereMesh.new()
	planet.radius=12.7
	planet.height=25.4
	planet.radial_segments=96
	planet.rings=48
	planet.material=skin
	core=Geo.place(self,"BlackSun",planet)
	core.position.y=42.
	for i in 3:
		var ring:=Geo.new()
		var r:=16.+4.*i
		for k in 8:
			var a:=k*PI/4.
			Lathe.arc(ring,Vector3.ZERO,r,a+.008,a+PI/4.-.008,24,.72+i*.17,GOLD if i!=1 else ICE)
			var axis:=Vector3(cos(a),sin(a),0.)
			ring.casing(axis*r,Vector3(2.87,1.1,1.9),STEEL,Basis(Vector3.BACK,a))
			for j in 8:
				var b:=a+PI*j/32.
				var spoke:=Vector3(cos(b),sin(b),0.)
				var p:=spoke*(r+1.18)
				ring.beam(p,p+spoke*(1.78 if j==0 else .56),.16,GOLD,1)
		var dial:=Geo.place(self,"Epicycle%d"%i,ring.mesh(alloy))
		dial.position=core.position
		dials.append(dial)
	for side:float in [-1.,1.]:
		var ink:=GOLD if side<0. else ICE
		var arch:=Geo.new()
		var c:=Vector3(side*Track.WING,1.,0.)
		for k in 5:
			var a:=.34+k*(PI-.68)/5.
			var b:=a+(PI-.68)/5.-.018
			Lathe.arc(arch,c,13.85,a,b,19,.93,ink)
			Lathe.arc(arch,c+Vector3.FORWARD*3.,14.46,a,b,19,.44,ink)
			for j in 8:
				var t:=lerpf(a,b,j/8.)
				var radial:=Vector3(cos(t),sin(t),0.)
				var p:=c+radial*14.1
				arch.beam(p,p+Vector3.FORWARD*3.+radial*.36,.19,STEEL,0)
				arch.beam(p+Vector3.BACK*.81,p+Vector3.BACK*.81+radial*(2.1 if j==0 else .9),.27,ink,1)
		var hub:=c+Vector3.UP*10.2
		arch.casing(hub,Vector3(17.,4.8,1.24),INK)
		for h:float in [-1.,1.]:
			var a:=hub+Vector3(0.,h*2.12,.68)
			arch.beam(a-Vector3.RIGHT*7.6,a+Vector3.RIGHT*7.6,.14,ink,1)
		var icon:=hub+Vector3(-5.4,0.,.81)
		if side<0.:
			for j in 2:
				for d:float in [-1.,1.]:
					var a:=icon+Vector3.UP*(.1+j*1.32)
					arch.beam(a+Vector3(d*1.41,-.98,0),a,.47,ink,1)
		else:
			for axis:Vector3 in [Vector3.UP,Vector3.RIGHT]:
				arch.beam(icon-axis*1.32,icon+axis*1.32,.76,ink,1)
		Geo.place(self,"Exit",arch.mesh(alloy))
		var blade:=Geo.new()
		# A curved airfoil with a machined leading edge, repeated as a fan.
		for j in 32:
			var a:=_fin(j/32.,side)
			var b:=_fin((j+1)/32.,side)
			for k in 4:
				var l:=(k+1)%4
				blade.quad(a[k],b[k],b[l],a[l],STEEL if k==0 else INK)
			blade.beam(a[0],b[0],.26,ink,1)
			blade.beam(a[1],b[1],.53,STEEL,0)
		var shape:=blade.mesh(alloy)
		for k in 12:
			var fin:=Geo.place(self,"Sail%d"%wings.size(),shape)
			var t:=k/11.
			fin.position=Vector3(side*(58.+12.*sin(PI*t)),0.,FOCUS-7550.-k*48.)
			fin.scale=Vector3(1.,.68+.49*sin(t*PI),1.)
			wings.append(fin)
	hide()

func _fin(t:float,side:float) -> PackedVector3Array:
	var p:=Vector3(side*(29.*t*t-3.*t),t*81.-15.,-23.*t*t)
	var w:=.21+sin(PI*pow(t,.72))*6.
	return PackedVector3Array([p+Vector3.BACK*w,p+Vector3(side*w*.72,0.,0.),p-Vector3.BACK*w,p-Vector3.RIGHT*side*w*.25])

func advance(course:Track,s:float,time:float) -> void:
	visible=not course.atrium and s>FOCUS-1030. and s<FOCUS+45.
	if not visible: return
	# The plaza is tangent throughout. Anchor the whole sculpture from the
	# nearest valid point after its absolute origin leaves the sliding cache.
	var at:=maxf(s,FOCUS)
	transform=course.frame(at).translated_local(Vector3.BACK*(at-FOCUS))
	core.rotation.y=time*.18
	for i in dials.size():
		dials[i].rotation=Vector3(.31+i*.39,sin(time*.39+i*2.)*.95,time*(.26 if i%2==0 else -.17)+i)
	for i in wings.size():
		var side:float=-1. if i<12 else 1.
		var d:=FOCUS-wings[i].position.z-s
		wings[i].rotation.z=side*(.11+.48*smoothstep(25.,340.,d))
