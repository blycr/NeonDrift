extends Node3D
## Moving infrastructure on the same rebased road as the traffic and pilot.
const Track=preload("res://scripts/track.gd")
const G=preload("res://scripts/geometry.gd")
const Rotor=preload("res://scripts/induction.gd")
const MINT:=Color("39ffdf")
const HONEY:=Color("ffb03c")
const ROSE:=Color("ff335d")
const GAP_X:=5.35
const GAP_HALF:=3.85
const LIP:=2.9
var game
var titan:=Node3D.new()
var bay:Array[MeshInstance3D]=[]
var dock:=Node3D.new()
var hoops:Array[MeshInstance3D]=[]
var lifters:Array[MeshInstance3D]=[]
var turbines:Array[MeshInstance3D]=[]
var ship_lights:Array[MeshInstance3D]=[]
var wave:=Node3D.new()
var coil:Array[MeshInstance3D]=[]
var ramp:MeshInstance3D
var field:ShaderMaterial
var parts:ShaderMaterial
var clock:=0.
var fade:=0.
var surge:=0.
var grid:=Vector4.ZERO
var slow:=0.
var jump:=false
var launch_power:=0.
var awarded:=false
var lane:=0.
var reaction:=0
var picked:=0
var jumped:=false
var dark_peak:=0.
var lit:=false
var vs:=0.
var sunken:=false
var called:=false
var glow:=0.
var active_grid:=false

func setup(root) -> void:
	game=root
	parts=Rotor.material()
	add_child(titan)
	add_child(dock)
	add_child(wave)
	_build_docks()
	_build_wave()
	clear()

func clear() -> void:
	for n in [titan,dock,wave,ramp]: n.hide()
	for n in hoops: n.hide()
	for n in lifters: n.hide()
	for n in coil: n.hide()
	for key in ["switching","flux_wall","eclipse_ship","grid_loss"]:
		game.road.asphalt.set_shader_parameter(key,Vector4.ZERO)
	if active_grid: _power(Vector4.ZERO)
	grid=Vector4.ZERO
	active_grid=false
	fade=0.
	surge=0.
	glow=0.
	clock=0.
	jump=false
	slow=0.
	lane=0.
	awarded=false
	sunken=false
	called=false

func begin(e) -> void:
	clear()
	reaction=0
	picked=0
	jumped=false
	dark_peak=0.
	lit=false
	lane=e.side*GAP_X
	active_grid=e.kind==game.events.GRID

func step(events,e,old:float,s:float,dt:float) -> void:
	clock+=dt
	var d:float=s-e.start
	if not called and d>=-518.:
		called=true
		if e.kind==events.PULSE: Audio.play_once(&"warning_laser",-4.)
		elif e.kind!=events.GRID: Audio.play_once(&"overflight",-6.)
	match e.kind:
		events.BRIDGE,events.TITAN: _decks(events,e,d,old,s)
		events.PULSE: _pulse(events,e,d,old,s)
		events.GRID: _district(events,e,d,s)

func _decks(events,e,d:float,old:float,s:float) -> void:
	var track=game.road.course
	var x:float=game.pilot.lateral
	var side:float=track.branch(s,x)
	var fast:bool=side==e.side
	var heavy:bool=e.kind==events.TITAN
	var deck=game.road.asphalt
	deck.set_shader_parameter("switching",Vector4(d,e.length,e.side,clock))
	events.accent=HONEY if d<0. or fast else MINT
	if d<0.:
		events.hint=("◀  左升空" if e.side<0. else "右升空  ▶")+("   ·   中路穿舰底" if heavy else "   ·   中路下沉")
	elif d<e.length-20.:
		events.hint="空中捷径  ·  连续引流" if fast else ("巨舰横穿  ·  下穿" if heavy else ("下沉通道" if side==0. else "侧翼高架"))
	if old<e.start and s>=e.start:
		picked=int(side)
		# The lower route under the freighter has its own hull call.
		if fast or not heavy:
			game.arcade.event.emit(&"scene",&"sky" if fast else (&"low" if side==0. else &"side"),s,x,0.)
		Audio.play_once(&"slingshot" if fast else &"landing",-4.)
	if fast and d<e.length-36. and s>old:
		# Real speed advantage. Brake and off-throttle always win.
		events.matching=true
		game.arcade.extend_burst(&"sky",.52)
		for at in [28.,115.,206.,e.length-152.,e.length-62.]:
			if old<e.start+at and d>=at:
				game.arcade.reward(&"upper",s,x)
	elif side!=0. and old<e.start+182. and d>=182.:
		game.arcade.reward(&"cell",s,x)
	if old<e.end() and s>=e.end(): Audio.play_once(&"landing",-4.)
	for i in hoops.size():
		var at:float=e.start+42.+(e.length-84.)*i/float(hoops.size()-1)
		var ring:=hoops[i]
		ring.visible=at>s-18. and at<s+603.
		if ring.visible:
			ring.transform=track.frame(at,e.side*Track.WING,e.side).translated_local(Vector3.UP*1.8)
	for j in lifters.size():
		var arm:=1. if j%2 else -1.
		var at:float=e.start+25.+(j/2)*50.
		var jack:=lifters[j]
		jack.visible=at<e.end() and at>s-29. and at<s+531.
		if jack.visible:
			var base:Transform3D=track.frame(at,arm*Track.WING,arm)
			var active:=smoothstep(119.,237.,at-s)
			var lean:float=-arm*(.09+active*(.78+.26*sin(clock*3.1+j)))
			jack.transform=base.translated_local(Vector3(arm*12.94,-2.3,0.)).rotated_local(Vector3.BACK,lean)
	if heavy: _freight(e,s,d)

func _freight(e,s:float,d:float) -> void:
	var k:float=e.length*.5
	var to:float=k-d
	titan.visible=to<640. and to> -101.
	dock.visible=titan.visible
	if not titan.visible:
		game.road.asphalt.set_shader_parameter("eclipse_ship",Vector4.ZERO)
		return
	# Keep the crossing anchored to a station, even when the pilot brakes.
	var pivot:=maxf(s-30.,e.start+k)
	var frame:Transform3D=game.road.course.frame(pivot).translated_local(Vector3.BACK*(pivot-e.start-k))
	frame.origin+=frame.basis.y*10.
	var x:float=-e.side*clampf(to*.72-34.,-208.,315.)
	var y:=20.2+2.7*smoothstep(68.,345.,to)+sin(clock*2.05)*.33
	dock.transform=frame
	titan.transform=frame.translated_local(Vector3(x,y,0.)).rotated_local(Vector3.UP,PI if e.side<0. else 0.)
	var opening:=1.-smoothstep(-125.,216.,to)
	for i in bay.size():
		bay[i].position.z=(1. if i%2 else -1.)*(13.7-8.*opening)
		bay[i].rotation.x=(1. if i%2 else -1.)*(1.-opening)*.36
	for i in ship_lights.size(): ship_lights[i].rotation.z=clock*(1. if i==0 else -1.)
	for motor in turbines: motor.rotation.z=clock*1.55
	var strength:=1.-smoothstep(109.,173.,absf(x))
	glow=strength*(1.-smoothstep(26.,109.,absf(to)))
	if to<144. and not sunken:
		sunken=true
		Audio.play_once(&"thunder",-5.)
		Audio.play_once(&"overflight",1.)
	game.road.asphalt.set_shader_parameter("eclipse_ship",Vector4(x,to,strength,clock))

func lift(s:float,x:float) -> float:
	var events=game.events
	var e=events.active
	if not e or e.kind!=events.PULSE: return 0.
	var d:float=s-e.start
	# Commit only at the foot, not on a late sideways crossing of the beam.
	if not jump and d>=-80. and d< -60. and absf(x+lane)<LIP:
		jump=true
		launch_power=smoothstep(112.,215.,game.speed)
		Audio.play_once(&"slingshot",-3.)
	if jump: return (3.96+launch_power*1.42)*Track.window(d,-80.,-6.,6.,84.+launch_power*78.)
	return 0.

func _pulse(events,e,d:float,old:float,s:float) -> void:
	var track=game.road.course
	var beam:=clampf(-d*.23,-32.,128.)
	var ahead:=beam-d
	var charge:=smoothstep(-540.,-219.,d)
	var pad:=smoothstep(-438.,-160.,d)
	var x:float=game.pilot.lateral
	var aligned:=absf(x-lane)<=GAP_HALF-1.05
	if d<0.:
		events.hint="磁轨脉冲  ·  "+("左缺口   /   右跳台" if lane<0. else "左跳台   /   右缺口")
	elif d<155.:
		events.hint="越脉冲  ·  加速" if reaction==2 else ("安全穿越" if reaction==1 else "脉冲干扰  ·  减速")
	events.accent=MINT if aligned or jump else (ROSE if d>=-80. else HONEY)
	ramp.visible=d< -5. and pad>.001
	if ramp.visible:
		var pivot:float=maxf(s-22.,e.start-80.)
		ramp.transform=track.frame(pivot,-lane).translated_local(Vector3.BACK*(pivot-e.start+80.)).scaled_local(Vector3(1.,pad,1.))
	wave.visible=ahead<580. and ahead> -14.
	if wave.visible:
		wave.transform=track.frame(s+ahead).scaled_local(Vector3(e.side,1.,1.))
		field.set_shader_parameter("signal",Vector2(clock,charge))
	for j in coil.size():
		var position_s:float=e.start+beam+(j/2)*28.
		coil[j].visible=position_s>s-22. and position_s<s+537.
		if coil[j].visible:
			var sign_x:=1. if j%2 else -1.
			coil[j].transform=track.frame(position_s,sign_x*13.5).translated_local(Vector3.UP*2.1).rotated_local(Vector3.UP,sign_x*1.26).rotated_local(Vector3.BACK,clock*2.65*sign_x)
	game.road.asphalt.set_shader_parameter("flux_wall",Vector4(ahead,lane,charge*(1.-smoothstep(4.,86.,d)),d))
	if not awarded and old<e.start and d>=0.:
		awarded=true
		var hit_x:=lerpf(game.traffic.prev_x,x,(e.start-old)/(s-old))
		var edge:=absf(hit_x-lane)
		jumped=game.pilot.air>1.82
		if jumped: game.pilot.cleared_jump=true
		if jumped or edge<=GAP_HALF-1.05:
			var skim:=jumped or edge>1.68
			reaction=2 if skim else 1
			game.arcade.reward(&"upper",s,x)
			game.arcade.event.emit(&"scene",&"fly" if jumped else (&"tight" if skim else &"pulse"),s,x,0.)
			if skim:
				game.arcade.extend_burst(&"pulse",1.08)
				slow=.19
				game.pilot.kick=.46
				Audio.play_once(&"sonic_boom",-4.)
			else: Audio.play_once(&"resonate",-3.)
		else:
			reaction=-1
			game.arcade.event.emit(&"clip",&"pulse",s,x,0.)
			game.speed*=.79
			game.pilot.kick=.59
			game.arcade.energy=maxf(0.,game.arcade.energy-9.)
			Audio.play_once(&"sweep")
	events.matching=reaction>0 and d<135.

func _power(value:Vector4) -> void:
	for mat in game.sky.layers:
		mat.set_shader_parameter("grid_loss",value)
	game.road.props.paint.set_shader_parameter("grid_loss",value)
	game.road.asphalt.set_shader_parameter("grid_loss",value)

func _district(events,e,d:float,s:float) -> void:
	var beat:float=1.-fposmod(game.traffic.beat,1.)
	if events.chapter!=2: beat=1.-game.halo.accent.x
	fade=Track.window(d,-127.,12.,e.length-176.,e.length-14.)
	surge=Track.window(d,e.length-122.,e.length-44.,e.length-10.,e.length+60.)
	dark_peak=maxf(fade,dark_peak)
	grid=Vector4(fade,beat,surge,d)
	_power(grid)
	if d> -218. and not sunken:
		sunken=true
		Audio.play_once(&"depleted",-4.)
	if d>e.length-117. and not lit:
		lit=true
		Audio.play_once(&"resonate",-1.)
		Audio.play_once(&"sonic_boom",-7.)
	events.accent=MINT
	if d> -215. and d<e.length-185.: events.hint="电网离线  ·  沿脉冲灯行驶"
	elif surge>.05: events.hint="电网恢复"
	events.matching=surge>.12

func lamps(rig,s:float) -> void:
	if wave.visible:
		for n in coil:
			if n.visible: rig._lamp(n.global_transform,Vector3.ZERO,ROSE,39.,12.)
		if absf(wave.global_position.length())<45.:
			rig._lamp(wave.global_transform,Vector3(-4.,1.,0.),ROSE,13.,9.)
	if titan.visible:
		for n in ship_lights: rig._lamp(n.global_transform,Vector3.DOWN*2.,HONEY,173.,24.,.67)
		for motor in turbines:
			if motor.global_position.z>titan.global_position.z:
				rig._lamp(motor.global_transform,Vector3.BACK*3.5,MINT,78.,16.,.51)
		rig._lamp(titan.global_transform,Vector3.DOWN*13.,MINT,122.,25.,.76)
	if fade>0.:
		var k:=floori(s/22.)
		for i in range(0,4):
			var at:float=(k+i)*22.
			var pose:Transform3D=game.road.course.frame(at)
			var energy:=fade*(2.4+grid.y*grid.y*18.)
			for side:float in [-1.,1.]: rig._lamp(pose,Vector3(side*9.,.65,0.),MINT,energy,9.)

func _build_docks() -> void:
	var city=game.vistas.river
	var harbour=preload("res://scripts/arcology.gd").new()
	var large:=G.place(titan,"Transverse freighter",city.couriers[0].mesh)
	large.scale=Vector3(4.52,2.04,2.85)
	large.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	large.set_instance_shader_parameter("guide",.41)
	# Machined meridians, running lights and ribs following the curved hull.
	var skin=preload("res://scripts/airliner.gd").new()
	for belt in 27:
		var u:=.096+.029*belt
		var angle:=.13 if belt%5 else .19
		for half in 2:
			var t:=PI*half
			skin._panel(u,u+.003,t+.034,t+3.09,.13,Color("182744"),0,2,32)
			if belt%4==1:
				skin._panel(u,u+.0017,t+.072,t+3.07,.18,HONEY,1,2,32)
			for h in 3:
				var v:=t+angle+h*.52
				skin._panel(u+.004,u+.027,v,v+.46,.143,Color("65749a") if (belt+h)%3 else Color("253661"),0,3,6)
				skin._panel(u+.007,u+.021,v+.19,v+.23,.169,MINT if h%2 else HONEY,1,2,2)
	var shutters:=G.place(titan,"Solar radiators",skin.mesh(parts))
	shutters.scale=large.scale
	var hub_mesh:=G.new()
	for j in 36:
		var a:=j*TAU/36.
		var b:=a+.136
		var p:=Vector3(cos(a),sin(a),0.)
		var q:=Vector3(cos(b),sin(b),0.)
		hub_mesh.quad(p*2.2,q*2.2,q*7.8,p*7.3+Vector3.BACK*1.6,Color("8aadc9"))
		hub_mesh.beam(p*4.6+Vector3.BACK*1.52,q*7.25+Vector3.BACK*1.7,.21,MINT)
	Rotor.rotor(hub_mesh,Vector3.ZERO,8.21,12,.72)
	Rotor.arc(hub_mesh,Vector3.BACK,2.25,.0,TAU,48,.65,HONEY)
	Rotor.arc(hub_mesh,Vector3.BACK,6.94,.0,TAU,64,.32,MINT)
	var fan:=hub_mesh.mesh(parts)
	for side:float in [-1.,1.]:
		for j in 3:
			var bearing:=Node3D.new()
			titan.add_child(bearing)
			bearing.position=Vector3(-43.+j*32.,-.6,side*48.)
			bearing.rotation.y=PI if side<0. else 0.
			turbines.append(G.place(bearing,"Vector lift",fan))
	var body:=G.new()
	var seal:=G.new()
	var rotor:=G.new()
	Rotor.rotor(rotor,Vector3.ZERO,6.6,9,.83)
	Rotor.arc(rotor,Vector3.ZERO,4.1,0.,TAU,52,.86,HONEY)
	var rotors:=rotor.mesh(parts)
	var lip:=G.new()
	for j in range(-6,7):
		var a:=Vector3(j*5.2,-12.,0.)
		lip.casing(a,Vector3(5.08,1.7,11.3),Color("526280") if j%3 else Color("273457"))
		lip.beam(a+Vector3(-1.4,-.89,-4.),a+Vector3(1.4,-.89,4.),.24,HONEY)
		lip.beam(a+Vector3(-2.5,-.87,5.32),a+Vector3(2.5,-.87,5.32),.23,MINT)
	var door:=lip.mesh(parts)
	for side:float in [-1.,1.]:
		for j in 22:
			var x:=-106.+j*6.8
			var rz:=(11.6 if x>19. else 12.52)
			var ry:=8.98
			for seg in 18:
				var a:=TAU*seg/18.
				var b:=TAU*(seg+1)/18.
				var p:=Vector3(x,-1.+ry*sin(a),side*(38.3+rz*cos(a)))
				var q:=Vector3(x,-1.+ry*sin(b),side*(38.3+rz*cos(b)))
				if j%4==1 or (seg in [0,16,17] and j%2==0):
					body.beam(p,q,.58,Color("5c7191"),0,.8)
				if j%4==1 and seg%3!=0:
					body.beam(p+Vector3.RIGHT*.81,q+Vector3.RIGHT*.81,.32,HONEY)
				if seg in [2,10,16]:
					body.beam(p,p+Vector3.RIGHT*6.4,.4,MINT)
		for j in 4:
			var lit_strip:=Vector3(-48.,-10.9,side*(17.+j*1.6))
			body.beam(lit_strip,lit_strip+Vector3.RIGHT*91.,.48,MINT if j==0 else HONEY)
		harbour.dock(Vector3(178.*side,21.,0.),side,MINT if side>0. else HONEY)
		for i in 4:
			harbour.tower(Vector3(side*(93.+i*14.),-123.,(105.+i*51.)*(-1. if i%2 else 1.)),15.,19.,186.+i*37.,i,.41)
		bay.append(G.place(titan,"Sliding cargo shield",door))
		var root:=Vector3(-5.,-7.9,side*28.)
		body.casing(root,Vector3(94.,6.5,9.5),Color("2f4166"))
		for i in 18:
			var p:=root+Vector3(i*5.-43.,0.,0.)
			body.casing(p+Vector3(0.,-.95,side*4.35),Vector3(4.72,3.9,2.4),Color("5c6c8a"))
			body.beam(p+Vector3(-1.7,.2,side*5.72),p+Vector3(1.7,.2,side*5.72),.43,HONEY)
			body.beam(p+Vector3(-1.5,-3.35,0.),p+Vector3(1.5,-3.35,0.),.72,MINT)
		var hub:=Node3D.new()
		titan.add_child(hub)
		hub.position=Vector3(-34.,-11.3,side*29.)
		var motor:=G.place(hub,"Lift turbine",rotors)
		motor.rotation.x=PI*.5
		ship_lights.append(motor)
	var ship:=G.place(titan,"Keel",body.mesh(parts))
	ship.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	G.place(dock,"Transshipment spires",harbour.mesh(city.material))
	for i in 4:
		Rotor.arc(seal,Vector3.ZERO,13.1,.035+i*PI*.25,(i+1)*PI*.25-.035,18,.44,HONEY)
		Rotor.arc(seal,Vector3.ZERO,13.92,.04+i*PI*.25,(i+1)*PI*.25-.04,14,.18,MINT)
	var arch:=seal.mesh(parts)
	for j in 6: hoops.append(G.place(self,"Express collector",arch))
	var arm:=G.new()
	Rotor.arc(arm,Vector3.ZERO,2.14,.0,TAU,34,.48,MINT)
	for sign_x:float in [-1.,1.]:
		var a:=Vector3(sign_x*1.47,-.84,-.58)
		var b:=Vector3(sign_x*.28,-7.,-.5)
		arm.beam(a,b,1.14,Color("6579a0"),0,1.28)
		arm.beam(a+Vector3.BACK*.75,b+Vector3.BACK*.75,.18,HONEY)
		arm.beam(b,Vector3(0.,-1.,-18.),.75,Color("677794"),0)
	arm.beam(Vector3(0.,-7.,0.),Vector3(0.,-7.,-14.),.43,MINT)
	var linkage:=arm.mesh(parts)
	for j in 28: lifters.append(G.place(self,"Swing cradle",linkage))
	var wake:=PlaneMesh.new()
	wake.size=Vector2(89.,68.)
	wake.material=G.paint(preload("res://shaders/rotorwash.gdshader"))
	var plume:=G.place(titan,"Engine mist",wake)
	plume.position=Vector3(-33.,-15.,0.)
	plume.extra_cull_margin=6.

func _build_wave() -> void:
	var rim:=G.new()
	Rotor.rotor(rim,Vector3.ZERO,2.58,9,.37)
	var wheel:=rim.mesh(parts)
	for i in 6: coil.append(G.place(self,"Magnet",wheel))
	var plane:=G.new()
	var guide:=G.new()
	for edge:Vector2 in [Vector2(-12.6,GAP_X-GAP_HALF),Vector2(GAP_X+GAP_HALF,12.6)]:
		plane.quad(Vector3(edge.x,.04,0.),Vector3(edge.y,.04,0.),Vector3(edge.y,3.4,0.),Vector3(edge.x,3.4,0.),Color.WHITE)
		for y in [1.54,.45]:
			guide.beam(Vector3(edge.x,y,0.),Vector3(edge.y,y,0.),.092,ROSE)
	for side:float in [-1.,1.]:
		var a:=Vector3(GAP_X+side*GAP_HALF,.12,0.)
		var b:=a+Vector3(0.,4.8,0.)
		guide.beam(a,b,.132,MINT)
		guide.beam(b,b+Vector3(-side*1.52,1.33,0.),.132,MINT)
		for j in 3:
			var tip:=Vector3(13.4*side,.7,-j*1.68)
			guide.casing(tip+Vector3.UP*4.5,Vector3(1.35,9.,1.2),Color("535476"))
			guide.beam(tip+Vector3.BACK*.68,tip+Vector3(0.,8.63,.68),.22,ROSE)
			guide.beam(tip+Vector3.UP*9.,tip+Vector3(side*2.8,12.,0.),.31,ROSE)
		for j in 4:
			Rotor.arc(guide,Vector3(0.,.5,-3.*j),14.7,.18+.5*PI*(side+1.)*.5,.5*PI-.04+.5*PI*(side+1.)*.5,32,.25,ROSE)
			guide.beam(Vector3(13.55*side,4.2,-3.*j),Vector3(10.3*side,10.1,-3.*j),.145,ROSE)
			guide.beam(Vector3(10.3*side,10.1,-3.*j),Vector3(6.*side,13.,-3.*j),.145,ROSE)
	G.place(wave,"Clear aperture",guide.mesh(parts))
	field=G.paint(preload("res://shaders/inductor.gdshader"))
	G.place(wave,"Plasma",plane.mesh(field))
	var wedge:=G.new()
	for i in 24:
		var u:=float(i)/24.
		var v:=float(i+1)/24.
		var a:=Vector3(0.,.04+3.96*smoothstep(0.,1.,u),-74.*u)
		var b:=Vector3(0.,.04+3.96*smoothstep(0.,1.,v),-74.*v)
		var w:=Vector3.RIGHT*LIP
		wedge.quad(a-w,a+w,b+w,b-w,Color("364566"))
		for side:float in [-1.,1.]:
			wedge.beam(a+w*side,b+w*side,.155,HONEY)
			wedge.quad(a+w*side,b+w*side,Vector3(w.x*side,0.,b.z),Vector3(w.x*side,0.,a.z),Color("253968"))
			if i%3==0:
				wedge.beam(a+w*side*.79+Vector3.UP*.13,b+Vector3.UP*.13,.21,HONEY)
	ramp=G.place(self,"Pulse kicker",wedge.mesh(parts))
