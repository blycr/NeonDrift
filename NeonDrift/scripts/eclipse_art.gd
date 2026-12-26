extends Node3D
const G=preload("res://scripts/geometry.gd")
const RED:=Color(3.8,.002,.022)
const CYAN:=Color(.003,2.5,3.8)
const HOT:=Color(3.9,.82,.27)
const WHITE:=Color(2.8,3.8,4.5)
var game
var b
var ship:=Node3D.new()
var hull:=G.paint(preload("res://shaders/umbra.gdshader"))
var heart:=G.paint(preload("res://shaders/event_horizon.gdshader"))
var flame:=G.paint(preload("res://shaders/furnace.gdshader"))
var wings:Array[MeshInstance3D]=[]
var plates:Array[MeshInstance3D]=[]
var halo:MeshInstance3D
var eye:MeshInstance3D
var reactor:MeshInstance3D
var ring:=Node3D.new()
var cavity:MeshInstance3D
var drop:MeshInstance3D
var rocket:MeshInstance3D
var patrol:Array[MeshInstance3D]=[]
var aims:Array[MeshInstance3D]=[]
var marks:Array[MeshInstance3D]=[]
var rays:Array[Node3D]=[]
var shards:Array[MeshInstance3D]=[]
var flares:Array[MeshInstance3D]=[]
var spear:Node3D
var blast:MeshInstance3D
var shock:MeshInstance3D
var surge:Array[MeshInstance3D]=[]
var spray:=MultiMesh.new()
var drops:=G.paint(preload("res://shaders/spindrift.gdshader"))
var clouds:=MultiMesh.new()
var particles:=MultiMesh.new()
var lamp:=OmniLight3D.new()
var fill:=OmniLight3D.new()
var puffs:=0
var sparks:=0
var was_sea:=false
var dark:=Color(.009,.002,.039)
var metal:=Color(.12,.095,.158)
var point:=Vector3.ZERO

func _mat(c:Color,glow:=true) -> StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	if glow: m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	else:
		m.metallic=.72
		m.roughness=.28
	m.albedo_color=Color(minf(c.r,1.),minf(c.g,1.),minf(c.b,1.))
	if glow:
		m.emission_enabled=true
		m.emission=c
		m.emission_energy_multiplier=1.53
	return m

func _disc(parent:Node,label:String,col:Color,pattern:int,w:float,h:float,ground:=false) -> MeshInstance3D:
	var q:=QuadMesh.new()
	q.size=Vector2(w,h)
	var m:=G.paint(preload("res://shaders/radial.gdshader"))
	m.set_shader_parameter("pattern",pattern)
	m.set_shader_parameter("color",Vector3(col.r,col.g,col.b))
	q.material=m
	var node:=G.place(parent,label,q)
	if ground: node.rotation.x=-PI*.5
	return node

func _place(parent:Node,label:String,m:Mesh) -> MeshInstance3D:
	var n:=G.place(parent,label,m)
	n.material_override=hull
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	return n

func _ray(color:Color,inside:Color) -> Node3D:
	var bundle:=Node3D.new()
	add_child(bundle)
	for i in 2:
		var m:=CylinderMesh.new()
		m.height=1.
		m.top_radius=.47 if i==0 else .186
		m.bottom_radius=m.top_radius
		m.radial_segments=12
		m.material=_mat(color if i==0 else inside)
		if i==0:
			var mat:=m.material as StandardMaterial3D
			mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.albedo_color=Color(mat.albedo_color,.46)
		G.place(bundle,"Ribbon%d"%i,m)
	return bundle

func _link(node:Node3D,a:Vector3,z:Vector3,r:float) -> void:
	var length:=a.distance_to(z)
	node.visible=length>.05 and r>.005
	if not node.visible: return
	var d:=(a-z)/length
	var u:=d.cross(Vector3.RIGHT).normalized()
	node.transform=Transform3D(Basis(u*r,d*length,u.cross(d)*r),(a+z)*.5)

func _pool(m:MultiMesh,mesh:Mesh,n:int,label:String,custom:bool) -> void:
	m.transform_format=MultiMesh.TRANSFORM_3D
	m.use_custom_data=custom
	m.instance_count=n
	m.visible_instance_count=0
	m.mesh=mesh
	var body:=MultiMeshInstance3D.new()
	body.name=label
	body.multimesh=m
	body.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.custom_aabb=AABB(Vector3(-132,-45,-245),Vector3(264,165,296))
	add_child(body)

func setup(root,controller) -> void:
	name="Breakaway"
	game=root
	b=controller
	add_child(ship)
	ship.name="Umbra"
	hull.set_shader_parameter("detail_map",preload("res://assets/fleet/relief.png"))
	hull.set_shader_parameter("plate",preload("res://assets/fleet/orm.png"))
	for i in 2:
		wings.append(_place(ship,"Crescent%d"%i,preload("res://assets/fleet/pinion.res")))
	plates.append(_place(ship,"Shield",preload("res://assets/fleet/carapace.res")))
	plates.append(_place(ship,"Iris",preload("res://assets/fleet/iris.res")))
	halo=_place(ship,"Collar",preload("res://assets/fleet/corona.res"))
	var orb:=SphereMesh.new()
	orb.radial_segments=128
	orb.rings=64
	orb.radius=4.46
	orb.height=8.92
	orb.material=heart
	reactor=G.place(ship,"Fusion",orb)
	reactor.position.z=11.
	eye=_disc(ship,"Sensor",RED,2,29.,2.9)
	eye.position=Vector3(0,2.29,16.59)
	eye.mesh.material.set_shader_parameter("power",.42)
	for i in 2:
		var nozzle:=_disc(ship,"Vector%d"%i,RED,2,10.,6.8)
		nozzle.position=Vector3(10.*(i*2-1),-2.,10.54)
		nozzle.mesh.material.set_shader_parameter("power",.41)
		flares.append(nozzle)
	var sheet:=QuadMesh.new()
	sheet.material=flame
	sheet.size=Vector2.ONE
	_pool(clouds,sheet,188,"Plasma",true)
	var spark:=BoxMesh.new()
	spark.size=Vector3.ONE
	spark.material=_mat(HOT)
	_pool(particles,spark,228,"Shower",false)
	var shard:=G.new()
	shard.casing(Vector3.ZERO,Vector3(1.2,.35,2.1),metal)
	shard.box(Vector3(.44,.18,0),Vector3(.23,.065,1.9),RED)
	var piece:=shard.mesh(G.paint(preload("res://shaders/paint.gdshader")))
	for j in 44: shards.append(G.place(self,"Shard%d"%j,piece))
	add_child(ring)
	ring.name="Resonator"
	var cradle:=G.new()
	var crystal:=G.new()
	for j in 12:
		var a:float=TAU*(j+.08)/12.
		var z:float=TAU*(j+.92)/12.
		var u:=Vector3(cos(a),sin(a),0)
		var v:=Vector3(cos(z),sin(z),0)
		for k in 5:
			var pos := u.lerp(v,.1+.2*k)*3.42+Vector3.BACK*.435
			cradle.casing(pos,Vector3(.33,.179,.134),metal,Basis(Vector3.BACK,a))
		cradle.beam(u*3.34,v*3.34,.58,metal,0,.86)
		crystal.beam(u*3.01+Vector3.BACK*.41,v*3.01+Vector3.BACK*.41,.22,CYAN)
		crystal.beam(u*3.65,v*3.65,.089,CYAN)
		if j%3==0:
			crystal.beam(u*3.57,u*4.18,.16,CYAN)
	for side:float in [-1.,1.]:
		crystal.beam(Vector3(side*.69,0,0),Vector3(0,1.36,0),.108,CYAN)
		crystal.beam(Vector3(side*.69,0,0),Vector3(0,-1.36,0),.108,CYAN)
	G.place(ring,"Seal",cradle.mesh(_mat(metal,false)))
	G.place(ring,"Conductor",crystal.mesh(_mat(CYAN)))
	cavity=_disc(ring,"Flux",CYAN,3,6.,6.)
	for i in 2:
		var next_ring:=ring.duplicate() as Node3D
		add_child(next_ring)
		runway.append(next_ring)
	var barrier:=G.new()
	barrier.casing(Vector3.ZERO,Vector3(3.94,3.56,2.1),metal)
	for side:float in [-1.,1.]:
		barrier.box(Vector3(side*1.84,0,1.14),Vector3(.27,3.62,.21),Color.RED,1)
		for k in 3:
			barrier.beam(Vector3(side*1.45,1.42-.92*k,1.13),Vector3(0,.74-.92*k,1.13),.23,Color("ff4709"))
	drop=G.place(self,"ImpactBlock",barrier.mesh(G.paint(preload("res://shaders/paint.gdshader"))))
	var dart:=CylinderMesh.new()
	dart.top_radius=.23
	dart.bottom_radius=.018
	dart.radial_segments=96
	dart.height=3.36
	dart.material=_mat(HOT)
	rocket=G.place(self,"Comet",dart)
	for j in 2:
		aims.append(_disc(self,"Impact%d"%j,RED,0,6.4,9.2,true))
		marks.append(_disc(self,"Lock%d"%j,RED,1,4.13,61.,true))
		rays.append(_ray(RED,Color(4.4,.24,.09)))
		patrol.append(G.place(self,"Scout%d"%j,game.traffic.art.designs[&"patrol"]))
	spear=_ray(CYAN,WHITE)
	blast=_disc(self,"Contact",CYAN,2,18.,8.)
	shock=_disc(self,"Pressure",HOT,0,1.,1.)
	for light in [lamp,fill]:
		add_child(light)
		light.light_color=Color("ff2540")
		light.light_volumetric_fog_energy=.34
		light.omni_range=18.
		light.light_energy=0.
	fill.omni_range=16.
	# Shared clock and ballistic surface for the two sheets and their airborne spray.
	for i in 2:
		var mesh:=PlaneMesh.new()
		mesh.subdivide_width=290
		mesh.subdivide_depth=36
		var water:=G.paint(preload("res://shaders/surge.gdshader"))
		water.set_shader_parameter("side",float(i*2-1))
		water.render_priority=3
		mesh.material=water
		var n:=G.place(self,"Breaker%d"%i,mesh)
		n.custom_aabb=AABB(Vector3(-86,-12,-122),Vector3(172,82,156))
		n.hide()
		surge.append(n)
	var spray_card:=QuadMesh.new()
	drops.render_priority=4
	spray_card.material=drops
	_pool(spray,spray_card,3584,"Spindrift",true)
	for i in spray.instance_count:
		spray.set_instance_transform(i,Transform3D.IDENTITY)
		spray.set_instance_custom_data(i,Color(fposmod(i*.181913,1.),fposmod(i*.7548776,1.),fposmod(i*.5698402,1.),float(i%2)))

func reset() -> void:
	for n in surge: n.hide()
	spray.visible_instance_count=0
	clouds.visible_instance_count=0
	particles.visible_instance_count=0
	hide()

func _puff(pos:Vector3,w:float,h:float,progress:float,kind:=0.,strength:=1.) -> void:
	if progress<0. or progress>=1. or puffs>=clouds.instance_count: return
	clouds.set_instance_transform(puffs,Transform3D(Basis.from_scale(Vector3(w,h,1.)),pos))
	clouds.set_instance_custom_data(puffs,Color(progress,kind,float(puffs%17)/17.,strength))
	puffs+=1

func _burst(origin:Vector3,t:float,r:float,n:int,foam:=false) -> void:
	if t<0. or t>1.86:return
	for i in n:
		var u:=t-.21*fposmod(i*.677,1.)
		if u<=0.: continue
		var a:=i*2.3999
		var q:=r*(.26+fposmod(i*.31833,.77))
		var vel:=Vector3(cos(a),sin(a)+.44,cos(i*1.421)*.9)*q
		var pos:=origin+vel*u-Vector3.UP*(u*u*11.)
		if i%5==0:
			var k:=r*(.12+.41*sqrt(u))
			_puff(pos,k,k,u*.65,1. if foam else 0.)
		elif sparks<particles.instance_count:
			var breadth:=.014*r*maxf(.025,1.-u*.75)
			var rot:=Basis.looking_at(vel,Vector3.UP).scaled_local(Vector3(breadth,breadth,q*.15))
			particles.set_instance_transform(sparks,Transform3D(rot,pos))
			sparks+=1

var runway:Array[Node3D]=[]

func _position() -> void:
	var a:float=b.age
	var die:float=b.death
	var t:=minf(a,7.)
	var motion:=smoothstep(5.2,9.,a)
	if b.hp<=1: motion*=1.-smoothstep(2.8,5.24,b.beat)
	var distance:=96.+motion*(8.+11.*cos(a*.59)+10.*sin(a*.36))
	var x:=motion*(sin(.463*a)*20.4+sin(.207*a)*7.7)
	var y:=20.+motion*(2.3+sin(a*1.45)*1.42+sin(a*.478)*5.1)
	var bank:=motion*(.203*cos(a*.463)+.125*sin(a*.819))
	var yaw:=motion*(.29*sin(a*.57)-x*.006)
	var pitch:=.14+.089*sin(a*.74)*motion
	if t<7.:
		var away:=smoothstep(3.1,7.,t)
		distance=lerpf(lerpf(285.,-46.,smoothstep(0.,3.72,t)),distance,away)
		y=lerpf(lerpf(73.,16.4,smoothstep(.0,2.91,t)),y,away)
		# The banked return dips the outboard fins below the central keel.
		# Clear the 4.9 m lamp caps all the way across the carriageway.
		y+=5.4*smoothstep(2.78,3.86,t)*(1.-smoothstep(5.54,6.86,t))
		x=lerpf(-9.+sin(t*2.)*4.,x,away)
		bank+=.52*sin(PI*smoothstep(3.12,6.6,t))
		yaw+=TAU*smoothstep(2.93,6.68,t)
	if b.raid>=0.:
		var q:float=b.raid
		var dive:=smoothstep(.22,3.2,q)*(1.-smoothstep(3.23,b.PASS_DURATION,q))
		var recover:=sin(smoothstep(3.12,b.PASS_DURATION,q)*PI)
		var side:float=b.pass_side
		distance=lerpf(distance,-21.,dive)
		x=lerpf(x,side*(2.+b.phase*10.),dive)+side*recover*12.
		y=lerpf(y,18.97+b.phase*2.5,dive)+recover*12.
		bank=lerpf(bank,side*(.074+b.phase*.092),dive)-side*recover*.4
		pitch+=.14*dive-.33*recover
		yaw=yaw*(1.-dive)+side*TAU*smoothstep(2.51,b.PASS_DURATION,q)
	# Each attack has a wind-up and a low pass, with room to see the road.
	if b.salvage>=0.:
		var turn:float=b.salvage
		var fly:float=smoothstep(0.,2.35,turn)*(1.-smoothstep(21.6,25.,turn))
		x=lerpf(x,32.*sin(turn*.49),fly)
		y=lerpf(y,26.+8.*sin(turn*.68),fly)
		distance=lerpf(distance,94.-25.*cos(turn*.5),fly)
		bank=lerpf(bank,.62*sin(turn*.49+1.),fly)
	elif b.wave>=0 and b.raid<0. and not b.finish:
		var pass_in:=smoothstep(.05,1.92,b.beat)*(1.-smoothstep(2.24,3.77,b.beat))
		var side:float=b.spin
		if b.phase==0:
			x=lerpf(x,side*26.,pass_in)
			bank=lerpf(bank,side*.27,pass_in)
		elif b.phase==1:
			x=lerpf(x,side*32.*cos(PI*b.beat/2.54),pass_in)
			bank=lerpf(bank,-side*.25,pass_in)
			yaw=lerpf(yaw,side*.38,pass_in)
		else:
			x=lerpf(x,b.victim*.6,pass_in)
			bank*=1.-pass_in
			yaw*=1.-pass_in
		distance=lerpf(distance,83.-b.phase*13.,pass_in)
		y=lerpf(y,24.-b.phase*4.,pass_in)
	if b.armed or b.fired:
		var chase:float=smoothstep(0.,.56,b.beat-b.ring_time)*(1.-smoothstep(0.,.95,b.hit_age) if b.fired else 1.)
		distance=lerpf(distance,58.,chase)
		x*=1.-chase
		y=lerpf(y,14.,chase)
		bank*=1.-chase
		yaw*=1.-chase
		if b.fired:
			var recoil:=sin(PI*smoothstep(0.,1.04,b.hit_age))
			distance+=recoil*21.
			bank+=b.spin*recoil*.32
			pitch-=recoil*.26
			x+=b.spin*recoil*13.
			y+=recoil*9.
	if b.finish:
		var dive:float=smoothstep(0.,.46,b.pierce)
		var leave:=smoothstep(0.,1.8,die)
		var recover:=smoothstep(0.,1.32,b.hit_age)
		distance=lerpf(58.,174.,recover)-b.closing*42.+leave*95.
		y=lerpf(14.,32.,recover)-b.closing*7.+leave*18.
		distance=lerpf(distance,15.6+leave*95.,dive)
		y=lerpf(y,1.25+leave*18.,dive)
		x=0.
		bank=(.21*sin(a*2.9)+.09*sin(a*5.))*recover*(1.-dive)
		pitch=.14*(1.-recover)
		yaw=0.
	ship.position=Vector3(x,y,-distance)
	ship.rotation=Vector3(pitch,yaw,bank)
	point=ship.transform*Vector3(0,0,15.6)
	ship.visible=die<5.45
	for j in 2:
		var side:=float(j*2-1)
		var n:=wings[j]
		var split:=pow(clampf(die/4.81,0.,1.),1.21)
		n.transform=Transform3D(Basis.from_euler(Vector3(split*.65,side*split*.63,side*split*.94)).scaled_local(Vector3(side,1,1)),Vector3(side*split*46.,-split*50.,split*42.))
		var shell:=plates[j]
		var u:float=1.8-b.change
		shell.visible=(b.phase<=j or (b.phase==j+1 and b.change>0.)) and die<0.
		shell.position=Vector3.ZERO
		shell.rotation=Vector3.ZERO
		if b.phase>j and shell.visible:
			shell.position=Vector3(side*u*14.,u*9.-u*u*13.,u*18.)
			shell.rotation=Vector3(u*2.7,side*u*3.,u*2.)
		flares[j].visible=die<.19
	halo.visible=die<.4
	reactor.visible=die<.56
	eye.visible=b.phase==0 and die<0.
	halo.rotation.z=a*.28
	hull.set_shader_parameter("clock",a)
	hull.set_shader_parameter("impact",to_global(point))
	hull.set_shader_parameter("struck",b.light*(1.-smoothstep(.05,.6,die)))
	heart.set_shader_parameter("clock",a)
	heart.set_shader_parameter("flare",b.light)
	fill.position=point+Vector3(0,-1.,10.)
	fill.light_energy=(3.+sin(a*3.)+b.light*6.)*(1.-smoothstep(1.,3.,die))
	fill.light_color=Color("ff1930").lerp(Color("40dfff"),b.light)

func _combat() -> void:
	var u:float=b.beat
	var live:bool=b.death<0. and b.wave>=0 and b.raid<0. and b.salvage<0.
	var attack:int=b.attack
	var v:float=b.CONTACT-u
	var z:float=-v*56.
	var g:float=u-b.ring_time
	var cx:float=b.gate_x
	var gate_flight:=1. if b.finish else smoothstep(2.47,b.ring_time-1.6,u)
	var ring_target:=Vector3(cx,2.92,g*59.)
	var launched:=point.lerp(ring_target,gate_flight)
	launched.y+=sin(gate_flight*PI)*6.
	ring.position=launched
	ring.visible=live and g<.16 and (u>=2.47 or b.finish) and b.pierce<0.
	ring.scale=Vector3.ONE*(.58+gate_flight*.42)
	ring.rotation.z=sin(u*2.)*.1
	for j in 2:
		var next:=runway[j]
		next.visible=live and b.finish and b.streak+j<2 and b.pierce<0.
		if next.visible:
			next.position=ring_target+Vector3.FORWARD*(j+1)*.86*59.
			next.rotation.z=ring.rotation.z
	cavity.mesh.material.set_shader_parameter("clock",u)
	drop.visible=false
	rocket.visible=false
	lamp.light_energy=0.
	var reflection:=Vector4(100,100,0,0)
	if ring.visible:
		reflection=Vector4(cx,99,-launched.z,0)
		lamp.position=launched
		lamp.light_color=Color("26eaff")
		lamp.light_energy=6.
	for i in 2:
		var active:bool=live and i<b.count and v>-.173
		var x:float=b.targets[i]
		var sign_x:=1. if i else -1.
		var missile:bool=attack==b.Attack.LOCK_ON or (attack==b.Attack.HELIX and i==0)
		var laser:bool=attack in [b.Attack.SCISSOR,b.Attack.SWEEP] or (attack==b.Attack.HELIX and i==1)
		var mark:=marks[i]
		var ground:=aims[i]
		mark.visible=active and v>-.03 and (not missile or u>=b.LOCK)
		ground.visible=mark.visible
		rays[i].visible=active and laser
		patrol[i].visible=active and attack==b.Attack.PATROL
		if not active: continue
		var approach:=maxf(0.,v)
		var site:=Vector3(x,.092,z)
		ground.position=site
		mark.position=Vector3(x,.053,maxf(-26.,z))
		mark.mesh.material.set_shader_parameter("clock",u)
		ground.mesh.material.set_shader_parameter("clock",u)
		if mark.visible:
			reflection=Vector4(b.targets.x,b.targets.y if b.count>1 else 100.,-z,1.)
			lamp.light_color=Color("ff1a32")
			lamp.light_energy=6.
			lamp.position=site+Vector3.UP*2.
		if missile:
			rocket.visible=u>b.LOCK+.37 and v>0.
			rocket.position=Vector3(x,1.64+approach*17.,z)
			for k in 6:
				if rocket.visible: _puff(rocket.position+Vector3.UP*k*1.44,1.55+k*.38,5.3,k*.09)
		elif laser:
			if attack==b.Attack.SCISSOR: sign_x*=b.spin
			var emitter:=ship.transform*Vector3(sign_x*19.,-2.,7.)
			var r:=.42+.84*smoothstep(1.38,1.68,u)
			if attack==b.Attack.HELIX:
				emitter=point+Vector3(cos(u*2.31+b.wave*1.2)*12.,sin(u*2.31+b.wave*1.2)*8.,0.)
			_link(rays[i],emitter,site,r)
			_puff(site,4.4,3.9,.16)
		elif attack==b.Attack.PATROL:
			var blend:=smoothstep(.0,1.57,u)
			var craft:=patrol[i]
			craft.position=(ship.transform*Vector3(sign_x*18.,-2.,6.)).lerp(site+Vector3.UP*1.02,blend)
			craft.rotation.z=sign_x*sin(blend*PI)*.68
		else:
			drop.visible=true
			drop.position=site+Vector3.UP*(1.82+smoothstep(.22,2.49,approach)*31.)
			drop.rotation.y=approach*.63
	var delta:float=u-b.CONTACT
	if live and not b.finish and attack in [b.Attack.DROP,b.Attack.LOCK_ON,b.Attack.HELIX]:
		var delay:=.21 if attack==b.Attack.DROP else 0.
		_burst(Vector3(b.targets.x,.6,minf(6.,z)),delta+delay,7.5,54)
	if b.raid>=0. and b.raid<3.02:
		var z_wing:float=(b.raid-2.88)*54.
		_link(rays[0],Vector3(-game.Track.HALF,1.,z_wing),Vector3(game.Track.HALF,1.,z_wing),.62)
		reflection=Vector4(-4.,4.,-z_wing,1.)
	game.road.asphalt.set_shader_parameter("contact_lights",reflection)
	game.road.asphalt.set_shader_parameter("route_glow",1. if ring.visible else 0.)
	var big:bool=b.hp==0
	var leap:float=u-b.shot_time if not big else b.death+.37
	var start:=Vector3(game.pilot.lateral,1.32,-2.8)
	var reach:=smoothstep(.0,.37,leap)
	var endpoint:=start.lerp(point,reach)
	if big: endpoint+=Vector3(0,8.,-46.)*smoothstep(.36,.62,leap)
	var r:float=(1.-smoothstep(.38,1.48 if big else .84,leap))*smoothstep(.0,.17,leap)
	_link(spear,start,endpoint,r*(2.76 if big else 1.32) if b.fired else 0.)
	if spear.visible:
		lamp.position=start+Vector3.UP
		lamp.light_color=Color("10edff")
		lamp.light_energy=12.*r
		_puff(start,5.,5.,.17,2.)
	blast.visible=b.hit_age<.67
	blast.position=point
	blast.scale=Vector3.ONE*maxf(.01,b.light)
	if b.hit_age<1.6: _burst(point,b.hit_age,23.,95)

func _wreck() -> void:
	var d:float=b.death
	var a:float=b.age+maxf(0.,d)
	var t:float=d if d>=0. else b.hit_age
	for j in shards.size():
		var piece:=shards[j]
		piece.visible=t<2.31 and t>=0. and (j<13 or b.change>0. or d>=0.)
		if not piece.visible: continue
		var v:=Vector3(cos(2.41*j)*24.,sin(j*6.76)*15.+8.,(j%11)*2.74)
		piece.position=point+v*t-Vector3.UP*t*t*12.
		piece.rotation=Vector3(t*4.36,j*3.83,t*1.84)
		piece.scale=Vector3.ONE*(.46+(j%6)*.224)*(1.-smoothstep(1.39,2.34,t))
	shock.visible=(d>=0. and d<2.51) or (d<0. and t<.76)
	if shock.visible:
		shock.position=point+Vector3.BACK*3.
		shock.scale=Vector3.ONE*(6.+t*(66. if d>=0. else 88.))
		var power:=2.*(1.-smoothstep(1.,2.51,d)) if d>=0. else 1.25*(1.-smoothstep(.08,.76,t))
		shock.mesh.material.set_shader_parameter("power",power)
	if b.phase>=1 and d<5.26:
		for j in b.phase:
			var n:=wings[j]
			for i in 22:
				var u:=fposmod(float(i)*.383+a*(.87+.13*j),1.)
				var v:=float(i%3)*4.
				var source:Vector3=ship.transform*n.transform*Vector3(8.+v,3.-v*.36,5.)
				_puff(source+Vector3(sin(17.*u+i),u*8.,u*12.),4.36+u*6.,6.12+u*10.,u)
	var breaking:=d>=4.12 and d<8.65
	for n in surge:
		n.visible=breaking
		if breaking: n.mesh.material.set_shader_parameter("time",d-4.12)
	spray.visible_instance_count=spray.instance_count if breaking else 0
	if breaking: drops.set_shader_parameter("time",d-4.12)
	if d<0.: return
	for j in 11:
		var u:=d-j*.37
		if u<=0. or u>2.4: continue
		var side:=1. if j%2 else -1.
		var c:=point+Vector3(side*minf(45.,j*4.7+12.*smoothstep(.21,1.62,d))*minf(1.,float(j)),sin(j*7.)*5.-j*j*.29,4.+j*3.)
		var size:float=(1.-exp(-u*7.))*(24. if j==0 else 11.+(j%3)*2.4)
		for k in 8:
			var seed:=Vector3(cos(k*5.),sin(k*4.8),cos(k*2.))*size*.36
			_puff(c+seed+Vector3.UP*u*5.,size,size,u*(1.1 if j==0 else .63))
		_burst(c,u,26.,26)
	if d>=4.12 and d<8.65:
		var u:=d-4.12
		lamp.light_color=Color("ff6b21")
		lamp.light_energy=10.*exp(-u)
		lamp.position=Vector3(0,4.,-5.)

func environment(s:float,clock:float,morning:bool) -> void:
	var sea:=1. if morning else (smoothstep(39610.,40000.,s) if game.story.active else 0.)
	if sea<=0. and not was_sea: return
	was_sea=sea>0.
	var dawn:float=1. if morning else b.daylight
	var die:float=b.death
	var solar:float=b.dusk
	var sky=game.sky
	for group in [sky.towers,sky.ridges]:
		for layer in group:
			layer.visible=sea<1.
			layer.transparency=sea
	for mat in [sky.dusk,sky.grid]:
		mat.set_shader_parameter("causeway",sea)
		mat.set_shader_parameter("occult",solar)
		mat.set_shader_parameter("dawn",dawn)
	sky.grid.set_shader_parameter("ruins",1. if die>0. and die<5. else 0.)
	sky.dusk.set_shader_parameter("plunge",smoothstep(b.FILM+3.,b.DAWN,die)*(1.-dawn))
	var shade:=smoothstep(2.16,2.81,b.age)*(1.-smoothstep(3.24,4.45,b.age))
	var station:float=135.-(b.age-1.5)*96.
	if b.raid>=0.:
		shade=smoothstep(1.24,2.27,b.raid)*(1.-smoothstep(3.25,4.1,b.raid))
		station=125.-(b.raid-1.)*72.
	var road=game.road
	road.asphalt.set_shader_parameter("shadow_station",station)
	road.asphalt.set_shader_parameter("occult",solar)
	road.asphalt.set_shader_parameter("shadow_pass",shade)
	road.asphalt.set_shader_parameter("dawn",dawn)
	road.props.paint.set_shader_parameter("dawn",dawn)
	if sea<=0. or morning:
		road.asphalt.set_shader_parameter("route_glow",0.)
		road.asphalt.set_shader_parameter("contact_lights",Vector4.ZERO)
	if sea<=0.:return
	var env:Environment=sky.environment
	env.fog_light_color=env.fog_light_color.lerp(Color("a02346").lerp(Color("411641"),solar).lerp(Color("ffe5d6"),dawn),sea)
	env.fog_density=lerpf(env.fog_density,.00148+dawn*.0037,sea)
	env.volumetric_fog_density=lerpf(env.volumetric_fog_density,.00081+dawn*.00112,sea)
	env.tonemap_exposure=1.-.28*shade-.08*solar-.24*dawn
	env.glow_intensity=.82-dawn*.58
	if DisplayServer.get_name()=="headless":return
	var key:DirectionalLight3D=game.lighting.key
	key.light_energy*= (1.-.69*solar)*(1.-shade*.97)+.93*dawn
	key.light_color=key.light_color.lerp(Color("ffe0bf"),dawn)
	env.ambient_light_energy+=dawn*.73
	if dawn>0.:
		var axis:=Vector3(-.295,.118,-1.).normalized()
		key.basis=Basis.looking_at(-axis,Vector3.UP)
		key.light_specular=.009
		road.asphalt.set_shader_parameter("sun_axis",axis)
		for i in game.lighting.active: game.lighting.lamps[i].light_energy*=.12
	if not game.boss() or morning: return
	show()
	puffs=0
	sparks=0
	flame.set_shader_parameter("clock",clock)
	_position()
	_combat()
	_wreck()
	clouds.visible_instance_count=puffs
	particles.visible_instance_count=sparks
