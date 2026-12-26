extends RefCounted
const G=preload("res://scripts/geometry.gd")
const F=preload("res://scripts/night_forms.gd")
const Track=preload("res://scripts/track.gd")
const Route=Track.Night
var f:F
var synth:=G.paint(preload("res://shaders/night_music.gdshader"))
var pane:=G.paint(preload("res://shaders/night_shatter.gdshader"))
var mirror:=G.paint(preload("res://shaders/night_gem.gdshader"))
var clone:=G.paint(preload("res://shaders/night_clone.gdshader"))

func build(a) -> void:
	f=a.f
	if a.race==4 and not f.batch.has(&"score0"): _spectrum()
	if a.race==5 and not f.batch.has(&"quartz"):
		f.batch[&"past"]=a.g.pilot.shell.get_node("Monocoque").mesh
		mirror.set_shader_parameter("dent",f.fog)
		_prisms()

func _split(m:G,x:Vector3,y:Vector3,z:Vector3) -> void:
	var center:=(x+y+z)/3.
	var col:=Color(.5+center.x/82.,.5+center.y/82.,f.rng.randf())
	m.triangle(x,y,z,col,0,Vector2.ZERO,Vector2.RIGHT,Vector2.DOWN)

func _spectrum() -> void:
	f.rng.seed=965711
	var m:=G.new()
	var previous:=[]
	for row in 9:
		var pts:=[]
		for i in 28:
			var p:=TAU*i/28.+.067*row+.035*sin(i*19.+row)
			var d:=row*(3.78+f.rng.randf_range(-.29,.29))
			var v:=Vector3(cos(p)*d,sin(p)*d,0.)
			pts.append(v)
		if row>0:
			for j in pts.size():
				var k:=(j+1)%pts.size()
				_split(m,pts[j],pts[k],previous[k])
				if row>1: _split(m,pts[j],previous[k],previous[j])
		previous=pts
	f.add(&"score_wall",m,pane)
	(f.batch[&"score_wall"] as Mesh).custom_aabb=AABB(Vector3(-84,-84,-124),Vector3(168,168,150))
	for i in 4:
		m=G.new()
		for k in 19:
			var key:=(k+i*19.)/76.
			var x:=1.24+sin(k*.42+i*2.)*.42
			var z:=(k-9.)*5.11
			var size:=Vector3(4.,27.+17.*x+sin(k*2.1)*6.,4.13)
			var p:=Vector3(x*2.75,size.y*.5,z)
			var color:=Color(key,.8,.91)
			m.box(p,size,color)
			m.box(p+Vector3(-2.,0,.0),Vector3(.13,size.y,.29),color,1)
			m.box(p+Vector3.UP*(size.y*.5+.3),Vector3(4.1,.8,4.1),color,2)
			var outside:=Vector3(24.+sin(k*7.3)*17.,size.y*1.11,z)
			m.box(outside,Vector3(4.2,size.y*2.78,4.51),Color(1.-key,.7,.4))
		f.add("score%d"%i,m,synth)
		(f.batch["score%d"%i] as Mesh).custom_aabb=AABB(Vector3(-5,-85,-62),Vector3(62,419,124))
	m=G.new()
	for j in 7:
		var angle:=TAU*j/7.
		f.ring(m,Vector3.ZERO,29.,1.9,2.5,F.INK,0,angle,.83,12)
		f.ring(m,Vector3.ZERO,28.1,.38,2.81,F.PINK if j%2 else F.LILAC,1,angle,.824,12)
		f.ring(m,Vector3.ZERO,29.3,.24,2.81,F.ICE,1,angle+.27,.55,8)
		for k in 7:
			var rot:=Basis(Vector3.BACK,angle+.117*k)
			m.box(rot.x*30.,Vector3(4.7+3.6*cos(float(k)),.74,4.),F.ALLOY,0,rot)
	f.add(&"track_head",m)
	# Level meter: a dark cabinet on a post with segmented LED rows.
	m=G.new()
	# Both faces carry LEDs: the left-hand meters are turned half a circle.
	m.casing(Vector3.ZERO,Vector3(9.,15.6,1.),F.INK)
	m.beam(Vector3(0,-7.8,0),Vector3(0,-24.,0),.9,F.IRON,0)
	for face:float in F.SIDES:
		m.box(Vector3(0,0,.52*face),Vector3(8.2,14.6,.06),F.NIGHT)
		for edge:float in F.SIDES:
			m.box(Vector3(edge*4.45,0,.55*face),Vector3(.14,15.2,.14),F.ICE,1)
		for j in 7:
			var y:=float(j-3)*1.94
			var lit:=j<5
			for k in 5:
				var c:Color=F.ICE.lerp(F.PINK,j/6.)
				if not lit: c=c.darkened(.75)
				m.box(Vector3(-3.04+k*1.52,y,.6*face),Vector3(1.3,1.36,.1),c,1 if lit else 0)
	f.add(&"bars",m)

func _prisms() -> void:
	var m:=G.new()
	var pole:=Vector3(1.1,34.,1.4)
	var heel:=Vector3(-2.5,-28.,-.8)
	for i in 6:
		var p:=Vector3(cos(TAU*i/6.),0,sin(TAU*i/6.))*6.
		var q:=Vector3(cos(TAU*(i+1)/6.),0,sin(TAU*(i+1)/6.))*6.
		_split(m,p,q,pole)
		_split(m,heel,p,q)
	f.add(&"quartz",m,mirror)
	m=G.new()
	for j in 12:
		var start:=j*TAU/12.
		var rot:=Basis(Vector3.BACK,start)
		var radius:=31.+5.4*cos(j*.74)
		var p:=rot.x*radius
		var q:=Basis(Vector3.BACK,start+.52).x*(31.+5.4*cos((j+1)*.74))
		var a:=p+Vector3.FORWARD*66.
		var b:=q+Vector3.FORWARD*66.
		var c:=(p+b)*.57
		_split(m,p,q,c)
		_split(m,p,a,c)
		_split(m,a,b,c)
		_split(m,q,b,c)
	f.add(&"facet",m,mirror)
	m=G.new()
	for k in 3:
		var a:=k*TAU/3.-PI*.5
		var x:=Vector3(sin(a),cos(a),0)
		var y:=Vector3(sin(a+TAU/3.),cos(a+TAU/3.),.0)
		var c:=F.PINK if k%2 else F.ICE
		m.beam(x*38.,y*38.,1.76,F.INK,0)
		m.beam(x*36.84,y*36.84,.36,c)
		m.beam(x*39.,y*39.,.49,F.WHITE,3)
	f.add(&"prism",m)
	m=G.new()
	for k:float in F.SIDES:
		m.beam(Vector3(k*12.,0,0),Vector3(k*17.,7.,0),.77,F.INK,0)
		m.beam(Vector3(k*11.5,0,0),Vector3(k*16.5,7.,0),.22,F.WHITE)
		m.beam(Vector3(k*17.,7.,0),Vector3(k*5.,17.4,0),.7,F.IRON,0)
		m.beam(Vector3(k*16.3,7.,0),Vector3(k*4.6,16.7,0),.25,F.JADE)
		m.box(Vector3(k*12.,8.,0.),Vector3(.47,16.,1.3),F.PINK if k<0. else F.ICE,1)
	m.box(Vector3(0,16.5,0.),Vector3(13.,4.,1.7),F.INK)
	for j in 15:
		m.box(Vector3(-5.6+j*.8,16.46,.93),Vector3(.68,1.56,.29),F.PINK if j%2 else F.ICE,1)
	f.add(&"split",m)
	m=G.new()
	for k:float in F.SIDES:
		m.beam(Vector3(k*1.54,1.07,0),Vector3(0.,0.,0.),.16,F.JADE)
		m.beam(Vector3(k*.92,1.24,0),Vector3(0.,.62,0.),.12,F.WHITE)
	f.add(&"arrow",m)

func _mix(a) -> void:
	pane.set_shader_parameter("clock",a.clock)
	pane.set_shader_parameter("beat",a.tune)
	synth.set_shader_parameter("clock",a.clock)
	synth.set_shader_parameter("sparkle",a.hero)
	synth.set_shader_parameter("rebuilt",a.n.hits/6.)

func _wall_angle(clock:float,i:int) -> float:
	return clock*.27+i*2.49

func impact(g,i:int) -> void:
	# The pane rotates around a hub five metres above the road.
	var point:=Vector2(g.pilot.lateral,g.pilot.deck+g.pilot.air+g.pilot.shell.position.y-5.)
	point=point.rotated(-_wall_angle(g.world_time,i))
	pane.set_shader_parameter("impact",Vector3(point.x,point.y,g.speed))

func concert(a) -> void:
	_mix(a)
	var u:float=a.u
	for i in range(maxi(0,floori((u-330.)/97.)),mini(99,ceili((u+985.)/97.))):
		var at:=i*97.+41.
		for side:float in F.SIDES:
			var base:Transform3D=a.pose(at,side*19.,-5.)
			var nod:float=-side*(.13+.32*sin(i*.73+a.clock*.52)+.17*a.hero)
			base=base.rotated_local(Vector3.BACK,nod)
			if side<0.: base=base.rotated_local(Vector3.UP,PI)
			a.place("score%d"%(i%4),base)
			if i%3==0:
				var panel:Transform3D=a.pose(at,side*25.,16.2)
				if side<0.: panel=panel.rotated_local(Vector3.UP,PI)
				a.place(&"bars",panel)
	for i in a.n.BEATS[4].size():
		var mark:float=a.n.BEATS[4][i].x
		var gap:=mark-u
		if gap>1020. or gap< -360.:continue
		var panel:Transform3D=a.pose(mark,0,5.).rotated_local(Vector3.BACK,_wall_angle(a.clock,i))
		var done:bool=i==a.n.hit_id and a.n.pulse>0.
		var left:=gap/maxf(110.,a.g.speed)
		var time:float=(1.-a.hero)/.58+1./Engine.physics_ticks_per_second if done else 0.
		var white:=1. if a.n.cursor==i and a.n.lit else 0.
		var approach:=smoothstep(.88,2.5,left)
		if gap> -60.: a.place(&"track_head",panel)
		if (not done and gap> -8.) or (done and time<.89):
			# An unbroken wall fades only between the hull and the chase camera.
			var disappear:=0. if done else 1.-smoothstep(-8.,a.n.nose_reach,gap)
			if done and time<.061: white=1.
			a.place(&"score_wall",panel,Vector4(time,white,disappear,approach))
		if white>0. and not done:
			var s:=6.+approach*24.
			a.place(&"aura",panel.scaled_local(Vector3.ONE*s))
	if a.hero>.01 and a.n.hit_id>=0:
		var elapsed:float=(1.-a.hero)/.58
		for side:float in F.SIDES:
			a._fire(a.pose(a.n.strike+223.,side*26.,25.).origin,elapsed,39.,.74)

func write_trace(road:ShaderMaterial,echo) -> void:
	var samples:=PackedFloat32Array()
	for body:Vector3 in echo.poses: samples.append(body.x)
	var path:=Image.create_from_data(samples.size(),1,false,Image.FORMAT_RF,samples.to_byte_array())
	road.set_shader_parameter("last_lap",ImageTexture.create_from_image(path))

func corridor(a) -> void:
	var u:float=a.u
	clone.set_shader_parameter("clock",a.clock)
	mirror.set_shader_parameter("clock",a.clock)
	mirror.set_shader_parameter("beat",a.tune)
	for j in range(maxi(0,floori((u-172.)/75.)),mini(133,ceili((u+968.)/75.))):
		var s:=j*75.+50.
		var loop_s:=Route.local(5,s)
		var inside:=loop_s>=1160. and loop_s<2180.
		if inside:
			a.place(&"facet",a.pose(s).rotated_local(Vector3.BACK,j*.22+a.clock*.27))
			if j%2==0:
				a.place(&"prism",a.pose(s,0,2.).rotated_local(Vector3.BACK,-j*.42+a.clock*.43))
		else:
			for k in 7:
				var turn:=float(k)*TAU/7.+j*.211+.11*sin(a.clock*.61+j*.64)
				var radius:=58.+9.*cos(k*j+2.)
				var pos:Transform3D=a.pose(s,radius*cos(turn),radius*sin(turn))
				pos=pos.rotated_local(Vector3.BACK,turn+.38*sin(k*2.1+j)).rotated_local(Vector3.UP,a.clock*.45+j)
				var scale:=2.+sin(k*3.3+j*7.)*.71
				a.place(&"quartz",pos.scaled_local(Vector3(scale,1.13,scale*1.33)))
		if j%4==0 and not inside and (s<440. or s>7310.): a.place(&"prism",a.pose(s).rotated_local(Vector3.BACK,.42*j+a.clock*.42))
	for mark:float in [Route.ECHO_IN,Route.ECHO_MID,Route.ECHO_OUT]:
		if mark-u< -72. or mark-u>900.:continue
		a.place(&"split",a.pose(mark))
		for j in 3: a.place(&"split",a.pose(mark+j*10.+7.).scaled_local(Vector3.ONE*(1.06+.09*j)))
	var echo=a.n.echo
	if u>Route.ECHO_IN and u<Route.ECHO_OUT:
		var k:=Track.window(u,Route.ECHO_IN,Route.ECHO_IN+150.,Route.ECHO_OUT-155.,Route.ECHO_OUT)
		var body:=Vector3(a.g.pilot.lateral,0.,a.g.pilot.shell.rotation.z)
		if echo.second>=0.:
			var idx:float=clampf((u-Route.ECHO_MID)/echo.SAMPLE,0.,echo.COUNT-1.)
			var i:=mini(floori(idx),echo.COUNT-2)
			body=echo.poses[i].lerp(echo.poses[i+1],idx-i)
		# A suspended reflection always shows the first pass at this station.
		# The second, road-level racer runs against the actual first clock.
		var glass:Transform3D=a.pose(u+9.,body.x,7.6).rotated_local(Vector3.BACK,PI-body.z)
		var colour:=Vector4(1.16,.052,.56,.89*k) if echo.second>=0. else Vector4(.08,.73,1.05,.8*k)
		a.place(&"past",glass,colour,clone)
		a.place(&"thrust",glass.translated_local(Vector3.BACK*4.8),colour*.54,f.echo)
	if echo.second<0. or echo.complete: return
	var lead:float=echo.distance-u
	if lead< -27. or lead>895.: return
	var ship:Transform3D=a.pose(echo.distance,echo.pose.x,1.+echo.pose.y)
	var mat:=ship.rotated_local(Vector3.BACK,echo.pose.z)
	var fade:=smoothstep(-24.,-5.,lead)*(1.-smoothstep(450.,886.,lead))
	if lead<4.: fade*=smoothstep(-9.,4.,lead)*.75+.25
	a.place(&"past",mat,Vector4(1.47,.044,.64,.84*fade),clone)
	if lead>7.:
		a.place(&"arrow",ship.translated_local(Vector3.UP*(2.6+absf(sin(a.clock*4.))*.47)))
		var tail:=ship.translated_local(Vector3.BACK*5.)
		a.place(&"thrust",tail,Vector4(1.23,.086,.61,.51*fade),f.echo)

func hint(a,s:float) -> void:
	var local:float=s-a.g.story.offset
	var t:=Route.vista(a.race,local)
	if t<=0.:return
	if a.race==4:
		_mix(a)
		synth.set_shader_parameter("rebuilt",.8)
	else:
		mirror.set_shader_parameter("clock",a.clock)
		mirror.set_shader_parameter("beat",a.tune)
	for k in range(1,9):
		var at:=floorf(s/101.)*101.+k*101.
		var w:=t*smoothstep(0.,124.,at-s)*(1.-smoothstep(580.,792.,at-s))
		for side:float in F.SIDES:
			var v:Transform3D=a.g.road.course.frame(at,side*49.).translated_local(Vector3.UP*(7.+(1.-w)*145.))
			if a.race==4:
				if side<0.:v=v.rotated_local(Vector3.UP,PI)
				a.place("score%d"%(int(at)%4),v)
			else:
				v=v.rotated_local(Vector3.BACK,side*.63).rotated_local(Vector3.UP,a.clock*.18+at)
				a.place(&"quartz",v.scaled_local(Vector3.ONE*1.73))
