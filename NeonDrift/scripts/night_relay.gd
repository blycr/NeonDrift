extends RefCounted
const G=preload("res://scripts/geometry.gd")
const F=preload("res://scripts/night_forms.gd")
const Track=preload("res://scripts/track.gd")
const Route=Track.Night
var f:F
var meteor:=G.paint(preload("res://shaders/night_comet.gdshader"))
var jets:=G.paint(preload("res://shaders/relay_jet.gdshader"))
var wake:=G.paint(preload("res://shaders/relay_wake.gdshader"))
var centers:=PackedVector3Array()
var spans:=PackedVector3Array()

func build(a) -> void:
	f=a.f
	if f.batch.has(&"comet"):return
	meteor.set_shader_parameter("dust",f.fog)
	_exhaust()
	var m:=G.new()
	for k in 3:
		var axis:=Basis(Vector3.UP,PI*k/3.).x
		for i in 15:
			var s:=i/15.
			var t:=(i+1)/15.
			var p:=Vector3.UP*s
			var q:=Vector3.UP*t
			var x:=axis*(.68+.72*s)
			var y:=axis*(.68+.72*t)
			m.triangle(p-x,p+x,q+y,F.WHITE,1,Vector2(0,s),Vector2(1,s),Vector2(1,t))
			m.triangle(p-x,q+y,q-y,F.WHITE,1,Vector2(0,s),Vector2(1,t),Vector2(0,t))
	f.add(&"comet",m,meteor)
	_satellite()
	_weapon()

func _satellite() -> void:
	var m:=G.new()
	m.casing(Vector3.ZERO,Vector3(13.,11.,22.),F.IVORY)
	for j in 3:
		f.ring(m,Vector3(0,0,7.*(j-1)),9.,2.,3.,F.IRON,0)
		f.ring(m,Vector3(0,0,7.*(j-1)),9.1,.26,.77,F.BRASS)
	for side:float in F.SIDES:
		m.beam(Vector3(side*5.,0,0),Vector3(side*70.,0,0),1.72,F.IRON,0)
		for k in 4:
			var p:=Vector3(side*(19.+k*14.),0.,0.)
			m.box(p,Vector3(13.7,33.,1.7),F.INK)
			for dx in 3:
				for dy in 7:
					var v:=p+Vector3(dx*4.25-4.25,(dy-3)*4.6,0)
					m.box(v,Vector3(3.99,4.36,1.9),F.BLUE if dy%3 else F.ICE,2)
				m.box(p+Vector3(0,15.95*(dx-1),0),Vector3(13.7,.17,2.),F.GOLD,3)
			m.box(p+Vector3(6.78,0,0),Vector3(.24,33.,1.92),F.COPPER)
	f.add(&"orbiter",m)
	m=G.new()
	for j in 9:
		var a:=TAU*j/9.
		if j==3 or j==6: continue
		f.ring(m,Vector3.ZERO,88.,4.1,7.,F.IRON,0,a,.646,13)
		f.ring(m,Vector3.ZERO,83.77,.64,7.47,F.BRASS,1,a,.615,13)
		f.ring(m,Vector3.ZERO,95.,.77,1.,F.IVORY,0,a-.05,.734,12)
		f.ring(m,Vector3.ZERO,81.,.37,3.1,F.RED,3,a+.15,.484,9)
		for k in 7:
			var r:=Basis(Vector3.BACK,a+.1*k)
			m.box(r.x*89.,Vector3(13.,2.7 if k%3 else 4.3,3.8),F.NIGHT,0,r)
			m.box(r.x*82.8,Vector3(1.,1.08,5.),F.GOLD,1,r)
			if k==0:
				m.casing(r.x*99.,Vector3(16.,26.,12.),F.IRON,r)
				m.box(r.x*99.,Vector3(5.,25.,12.4),F.COPPER,0,r)
				m.box(r.x*99.,Vector3(2.,25.,13.),F.RED,1,r)
	f.add(&"relic",m)

# All five production hulls have the same twin compressor centres.
func _exhaust() -> void:
	var m:=G.new()
	var stream:=G.new()
	var rng:=RandomNumberGenerator.new()
	rng.seed=17534
	centers.resize(17)
	spans.resize(17)
	for side:float in F.SIDES:
		var socket:=Vector3(side*.595,-.053,2.05)
		for layer in 2:
			var mesh:=m if layer==0 else stream
			var steps:=14 if layer==0 else 32
			var slices:=16 if layer==0 else 28
			for j in slices:
				var a:=TAU*j/slices
				var b:=TAU*(j+1)/slices
				var p:=socket+Vector3(cos(a)*.25,sin(a)*.18,0.)
				var q:=socket+Vector3(cos(b)*.25,sin(b)*.18,0.)
				for k in steps:
					var uv:=Vector2(float(j)/slices,float(k)/steps)
					var dx:=Vector2.RIGHT/slices
					var dy:=Vector2.DOWN/steps
					var v:=Vector3.BACK*float(k)
					mesh.triangle(p+v,q+v,q+v+Vector3.BACK,F.WHITE,0,uv,uv+dx,uv+dx+dy)
					mesh.triangle(p+v,q+v+Vector3.BACK,p+v+Vector3.BACK,F.WHITE,0,uv,uv+dx+dy,uv+dy)
		for i in 54:
			var seed:=Color(rng.randf(),rng.randf(),rng.randf())
			stream.triangle(socket,socket+Vector3.UP,socket+Vector3.BACK,seed,1,Vector2.ZERO,Vector2.RIGHT,Vector2(.5,1.))
	f.add(&"relay_jet",m,jets)
	f.add(&"relay_wake",stream,wake)
	f.batch[&"relay_wake"].custom_aabb=AABB(Vector3(-18,-12,-2),Vector3(36,24,64))

func _weapon() -> void:
	var m:=G.new()
	for i in 6:
		var w:=i*PI/3.
		var r:=Basis(Vector3.BACK,w)
		f.ring(m,Vector3.ZERO,1.,.077,.11,F.WHITE,1,w,.79,9)
		f.ring(m,Vector3.ZERO,.88,.03,.05,F.WHITE,1,w+.12,.82,10)
		for j in 5:
			var angle:=Basis(Vector3.BACK,w+.13*j)
			m.box(angle.x*1.044,Vector3(.21 if j==0 else .097,.051,.083),F.WHITE,1,angle)
		m.beam(r.x*.86,r.x*.66,.041,F.WHITE)
	f.add(&"retort",m)
	m=G.new()
	f.point(m,Vector3.ZERO,Vector3(1.4,.56,3.05),F.COPPER,0)
	f.point(m,Vector3.ZERO,Vector3(.48,.61,3.13),F.GOLD,1)
	for side:float in F.SIDES:
		m.beam(Vector3(side*1.34,0,0),Vector3(0,.31,-2.92),.11,F.BRASS)
		m.beam(Vector3(side*1.34,0,0),Vector3(0,.14,2.84),.072,F.WHITE)
	f.add(&"segment",m)
	m=G.new()
	f.point(m,Vector3.ZERO,Vector3(.42,.42,.82),F.WHITE)
	f.ring(m,Vector3.ZERO,.71,.137,.12,F.WHITE,1,0.,TAU,12)
	f.add(&"cinder",m)

func _tick(a) -> void:
	meteor.set_shader_parameter("clock",a.clock)
	a.space.tick(a)

func _plume(a,o:Vector3,tail:Vector3,r:float,col:Vector4) -> void:
	if tail.length_squared()<.001 or col.w<.01:return
	var u:=tail.normalized()
	var x:=u.cross(Vector3.BACK if absf(u.z)<.89 else Vector3.RIGHT).normalized()
	a.place(&"comet",Transform3D(Basis(x*r,tail,x.cross(u)*r),o),col)

func _stone(a,p:Transform3D,size:float,side:float,j:int,alpha:float) -> void:
	var spin:float=a.clock*(.47+sin(j)*.71)+j
	a.place(&"rock0",p.rotated_local(Vector3.UP,spin).rotated_local(Vector3.RIGHT,.33*spin).scaled_local(Vector3.ONE*size))
	var col:=Vector4(1.56,.11,.023,alpha)
	var tail:=Vector3(-side*(11.+cos(j*2.9)*7.),18.,-10.)
	_plume(a,p.origin,p.basis*(tail*size),2.73*size,col)
	for k in 2:
		var point:=Vector3(side*(1.+k*1.51),3.-k*2.,k*1.83)
		var tip:Vector3=p*(point*size)
		_plume(a,tip,p.basis*(tail*size*.45),size*.35,col)

func _stream(a,e,mark:Vector3,body:Transform3D,color:Vector4,gap:float) -> void:
	var reach:=clampf(gap+4.,12.,54.)
	var local:Transform3D=e.shell.global_transform.affine_inverse()*a.g.road.global_transform
	# Follow the actual deck through each turn. Join the nozzles without
	# inheriting their banking angle at the far end of the wake.
	for j in 17:
		var d:=reach*j/16.
		var at:float=e.s-2.05-d
		var lane:float=a.n.line(mark,at-a.n.origin,e.grid)
		var pose:Transform3D=local*a.g.road.course.frame(at,lane)
		var w:=smoothstep(0.,6.,d)
		centers[j]=Vector3(0.,-.053,2.05+d).lerp(pose*Vector3.UP*.89,w)
		spans[j]=Vector3.RIGHT.lerp(pose.basis.x,w)
	wake.set_shader_parameter("centers",centers)
	wake.set_shader_parameter("spans",spans)
	wake.set_shader_parameter("reach",reach)
	wake.set_shader_parameter("clock",a.clock)
	a.place(&"relay_wake",body,color)

func _shower(a) -> void:
	a.space.field(a,7)
	var u:float=a.u
	for j in range(maxi(0,floori((u-180.)/156.)),mini(66,ceili((u+905.)/156.))):
		var at:=156.*j+70.
		var sign_x:=1. if j%2 else -1.
		var k:float=(at-u)/452.
		var x:=sign_x*(81.+18.*cos(j*32.)-182.*k)
		var y:=259.*k-51.+16.*sin(j*13.)
		if absf(x)<32.: y=maxf(y,23.-maxf(0.,absf(x)-19.))
		var r:=3.86+sin(j*35.)*2.5
		var pose:Transform3D=a.pose(at+211.*k,x,y)
		_stone(a,pose,r,sign_x,j,1.-smoothstep(1.06,1.86,k))
		if j%3==1:
			var rotation:float=a.clock*.13+j*7.
			var orb:Transform3D=a.pose(at,-sign_x*114.,cos(j*65.)*73.)
			orb=orb.rotated_local(Vector3.BACK,rotation).rotated_local(Vector3.UP,.53*cos(j*26.))
			a.place(&"orbiter",orb)
	for j in 7:
		var at:=520.+1250.*j
		if at-u>1180. or at-u< -270.: continue
		var turn:float=j*.9+a.clock*(.16 if j%2 else -.24)
		var base:Transform3D=a.pose(at,17.*sin(j),21.).rotated_local(Vector3.BACK,turn)
		a.place(&"relic",base.rotated_local(Vector3.UP,.41*sin(float(j))))
		if j in [2,5]:
			a.place(&"relic",base.translated_local(Vector3.FORWARD*150.).rotated_local(Vector3.BACK,-2.2*turn).scaled_local(Vector3.ONE*.85))

func advance(a) -> void:
	_tick(a)
	_shower(a)
	jets.set_shader_parameter("clock",a.clock)
	var trace:=Vector4.ZERO
	for e in a.g.traffic.rivals:
		var gap:float=e.s-a.g.distance
		if not e.active or not e.root.visible or gap< -4. or gap>120.: continue
		var body:Transform3D=a.global_transform.affine_inverse()*e.shell.global_transform
		var paint:Color=e.livery.srgb_to_linear()
		var power:=smoothstep(0.,190.,e.pace)
		var ink:=Vector4(paint.r,paint.g,paint.b,power)
		a.place(&"relay_jet",body,ink)
		if e.grid!=a.n.relay_lead() or gap<=6.: continue
		var mark:Vector3=a.n.BEATS[7][e.grid]
		var drift:float=absf(e.x-a.n.line(mark,e.s-a.n.origin,e.grid))
		var strength:=smoothstep(-310.,-48.,a.u-mark.x+mark.z)*(1.-smoothstep(50.,95.,gap))
		strength*=1.-smoothstep(1.,a.n.RADIUS,drift)
		if e.grid==a.n.hit_id:
			strength*=smoothstep(.71,1.,a.n.pulse)
		if strength<=0.: continue
		# Keep the same reflection under the fading tail after the handoff.
		a.line=Vector4(mark.x-a.u,mark.y,mark.z,1. if e.grid%2==0 else -1.)
		trace=Vector4(paint.r*strength,paint.g*strength,paint.b*strength,gap-2.05)
		ink.w=strength*lerpf(.72,1.,power)
		_stream(a,e,mark,body,ink,gap)
	a.g.road.asphalt.set_shader_parameter("relay_wake",trace)
	if a.n.hit_id>=0 and a.hero>.38:
		var side:=1. if a.n.hit_id%2 else -1.
		a._fire(a.pose(a.n.strike+106.,side*21.,6.).origin,(1.-a.hero)/.58,14.,float(a.n.hit_id%2))

func hint(a,s:float) -> void:
	var t:=Route.vista(a.race,s)
	if t<=0.: return
	_tick(a)
	for i in range(ceili((s-43.)/255.),ceili((s+1110.)/255.)):
		var at:=i*255.
		var side:=1. if i%2 else -1.
		var k:float=(at-s)/811.
		var pos:Transform3D=a.g.road.course.frame(at,side*(k*322.-141.))
		pos=pos.translated_local(Vector3.UP*(27.+192.*k+(1.-t)*186.))
		_stone(a,pos,6.1,-side,i,t)
	if s>18620.:
		var v:Transform3D=a.g.road.course.frame(s+328.,sin(s*.0011)*182.)
		v=v.translated_local(Vector3.UP*(91.+133.*(1.-t))).rotated_local(Vector3.BACK,a.clock*.63)
		a.place(&"orbiter",v.scaled_local(Vector3.ONE*1.8))

func _field(a,p:Vector3,r:float,turn:float,ink:Vector4) -> void:
	var rot:=Basis(Vector3.BACK,turn).scaled(Vector3.ONE*r)
	a.place(&"retort",Transform3D(rot,p),ink,f.echo)

func _salvage(a,core:Vector3) -> void:
	var n=a.n
	var t:float=a.u
	var x:float=a.g.pilot.lateral
	var quiet:=Track.window(t,0.,1.,21.71,24.8)
	var marks:Array=n.BEATS[8]
	if n.cursor<marks.size():
		var mark:Vector3=marks[n.cursor]
		var left:=maxf(0.,mark.x-t)
		var run:=left*60.
		var p:=Vector3(mark.y,31.*smoothstep(.45,3.12,left),-run)
		p=p.lerp(core-Vector3.UP*1.86,smoothstep(1.59,3.73,left))
		a.line=Vector4(run,mark.y,0.,1.)
		# Release hardware from the broken wing and line it up with the
		# real point of contact on the deck, irrespective of engine speed.
		var frame:=Transform3D(Basis(Vector3.BACK,smoothstep(1.,3.,left)*t*2.),p)
		a.place(&"plate",frame)
		_field(a,p+Vector3.UP*2.,3.56+.39*cos(5.*t),t,Vector4(1.68,.54,.043,.72))
		var dest:=Vector3(mark.y,.21,-minf(43.,run))
		for side:float in F.SIDES:
			var q:=dest+Vector3.RIGHT*side*2.86
			var u:=Vector3(q.x,.091,0)
			if q.distance_to(u)>1.:
				_plume(a,u,q-u,.34,Vector4(1.56,.37,.02,.95))
		if left>1.:
			a.space.ray(a,p,dest,Vector4(1.45,.51,.056,.47),.48)
	for j in 12:
		var age:float=fposmod(t*1.31+j*3.37,4.01)
		var side:=1. if j%2 else -1.
		var root:=Vector3(side*(12.+age*11.),18.+age*6.-age*age*6.,-102.+age*34.)
		root=root.lerp(core,1.-smoothstep(.0,.55,age))
		root.x+=side*(1.-quiet)*38.
		var rot:=Basis.from_euler(Vector3(j*2.+age,age*1.59,age*2.11))
		a.place(&"segment",Transform3D(rot,root))
		_plume(a,root,Vector3(-side*2.,3.1,-13.),1.,Vector4(1.57,.19,.015,quiet*.77))
	for j in marks.size():
		if (n.feats&(1<<j))==0: continue
		var h:float=-.29+.939*j+sin(t*2.2+j)*.18
		var p:=Vector3(x+4.*cos(h),1.82+2.65*sin(h),-1.9+cos(t*3.+j))
		p.x+=(1.-quiet)*signf(cos(h))*21.
		p.y+=(1.-quiet)*14.
		var axis:=Basis(Vector3.BACK,h)*Basis(Vector3.RIGHT,-.23)
		a.place(&"segment",Transform3D(axis.scaled(Vector3.ONE*.43),p))
	if n.pulse>.27:
		_field(a,Vector3(x,1.44,-2.),(1.-n.pulse)*11.+2.,t,Vector4(1.78,.61,.09,n.pulse*.56))

func _counter(a,core:Vector3) -> void:
	var n=a.n
	var t:float=a.u
	var marks:Array=n.BEATS[9]
	var ship:=Vector3(a.g.pilot.lateral,1.05,-2.92)
	var o:=Vector3(0.,3.,0.)
	if n.cursor<marks.size():
		var left:=maxf(0.,marks[n.cursor].x-t)
		var k:=1.-smoothstep(.0,3.24,left)
		var p:=core.lerp(o,k)
		p.y+=sin(PI*k)*4.
		p.z=minf(p.z,-2.7)
		var c:=Vector4(1.77,.049,.022,.74) if not n.lit else Vector4(1.16,1.23,1.36,.83)
		var size:=4.25+3.46*k
		_field(a,p,size,t*1.53,c)
		_field(a,p+Vector3.FORWARD*1.2,size*1.28,-t*.67,c*.74)
		if not n.lit:
			var axis:=Vector3.UP*(1.+.47*sin(t*9.1))
			a.space.ray(a,p-axis,p+axis,Vector4(1.72,.19,.01,.83),1.21)
			for side:float in F.SIDES:
				var at:Vector3=a.g.eclipse.art.ship.transform*Vector3(16.*side,0.,9.)
				a.space.ray(a,at,p,c*.59,.67)
	if a.hero>.26:
		var age:float=(1.-a.hero)/.58
		var h:=smoothstep(.016,.54,age)
		var pos:=ship.lerp(core,h)
		var back:=ship.lerp(core,smoothstep(.34,.84,age))
		var w:=1.-smoothstep(.61,1.18,age)
		_field(a,pos,4.+2.*h,-t*3.,Vector4(.11,1.52,1.87,w))
		_plume(a,pos,back-pos,1.37,Vector4(.23,1.42,1.93,w))
		for side:float in F.SIDES:
			var lead:=Vector3(side*3.,1.,1.)
			a.space.ray(a,back+lead,pos,Vector4(.08,.96,1.74,w*.69),.57)
		if age>.49: a._fire(core,age-.49,26.,1.)
		if age<.73: _field(a,ship,3.2+age*13.,t,Vector4(.53,1.43,1.87,w*(.73-age)))

func _salvo(a,b,core:Vector3) -> void:
	var die:float=b.death
	var stars:int=a.g.story.stars&255
	var up:=smoothstep(.11,1.51,b.hit_age) if die<0. else 1.
	var away:=smoothstep(.0,2.2,die)
	var fire:=smoothstep(-.01,.21,b.pierce)*(1.-smoothstep(.04,.57,die))
	for i in 8:
		if (stars&(1<<i))==0:continue
		var angle:=.015+i*(PI-.03)/7.
		var radial:=Vector3(cos(angle),sin(angle),0.)
		var p:=Vector3(0.,1.71,-3.)+radial*(6.11+1.6*sin(i*2.14+a.clock))
		p.z-=1.6+absf(i-3.5)*2.
		p+=radial*((1.-up)*36.+away*59.)
		var c:Color=Route.TINT[i].srgb_to_linear()
		var tone:=Vector4(c.r*1.75,c.g*1.75,c.b*1.75,.81)
		a.place(&"cinder",Transform3D(Basis(Vector3.BACK,angle+a.clock*.91),p),tone,f.echo)
		_plume(a,p,Vector3.BACK*6.,.54,tone*.83)
		if fire>.01:
			tone.w=fire*.78
			a.space.ray(a,p,core,tone,.45)
	if die<0. and b.pierce>.0:
		for side:float in F.SIDES:
			var p:=Vector3(a.g.pilot.lateral+side*2.04,1.08,-2.)
			a.space.ray(a,p,core,Vector4(.15,1.16,1.78,fire),.58)
	if die>.0 and die<2.9:
		for i in 8:
			if (stars&(1<<i))==0: continue
			var side:=1. if i%2 else -1.
			var p:=Vector3(side*(23.+i*5.7),13.+i*6.8,-48.-i*17.)
			a._fire(p,die-.137*i-.33,21.+1.87*i,float(i%2))

func combat(a) -> void:
	var b=a.g.eclipse
	if not a.n.special and (not b.finish or b.death>=3.):return
	_tick(a)
	if a.n.special:
		if a.n.mode==8: _salvage(a,b.art.point)
		else: _counter(a,b.art.point)
	elif b.finish: _salvo(a,b,b.art.point)
