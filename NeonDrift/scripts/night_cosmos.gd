extends RefCounted
const G=preload("res://scripts/geometry.gd")
const F=preload("res://scripts/night_forms.gd")
const Track=preload("res://scripts/track.gd")
const Cage=preload("res://scripts/induction.gd")
var f:F
var core:=G.paint(preload("res://shaders/night_core.gdshader"))
var bolt:=G.paint(preload("res://shaders/night_bolt.gdshader"))
var center:=Transform3D.IDENTITY

func build(a) -> void:
	f=a.f
	if not f.batch.has(&"core"):
		core.set_shader_parameter("grains",f.fog)
		var sphere:=SphereMesh.new()
		sphere.radius=1.
		sphere.height=2.
		sphere.radial_segments=64
		sphere.rings=36
		sphere.material=core
		f.batch[&"core"]=sphere
		var m:=G.new()
		for j in 50:
			var x:=Vector3.RIGHT*1.44
			var y:=Vector3.UP*float(j)/50.
			var z:=Vector3.UP*float(j+1)/50.
			var u:=float(j)/50.
			var v:=float(j+1)/50.
			m.triangle(y-x,y+x,z+x,F.WHITE,0,Vector2(0,u),Vector2(1,u),Vector2(1,v))
			m.triangle(y-x,z+x,z-x,F.WHITE,0,Vector2(0,u),Vector2(1,v),Vector2(0,v))
		f.add(&"arc",m,bolt)
		_rocks()
	if a.race==2:
		center=Transform3D(Basis.IDENTITY,(a.pose(3000.).origin+a.pose(3950.).origin)*.5+Vector3.RIGHT*45.)
		if not f.batch.has(&"wall"): _accelerator(a)

# Lumpy bodies with bowl craters and raised rims. Normals are averaged so
# the silhouette stays faceted only where the rock really has an edge.
func _radius(dir:Vector3,lumps:Array,craters:Array,v:int) -> Vector2:
	var r:=1.
	for l in lumps: r+=l[1]*exp(-(1.-dir.dot(l[0]))*l[2])
	var shade:=0.
	for c in craters:
		var t:float=acos(clampf(dir.dot(c[0]),-1.,1.))/c[1]
		if t<1.: r-=c[2]*(1.-t*t)
		r+=c[2]*.45*exp(-pow(t-1.05,2.)*14.)
		shade=maxf(shade,1.-smoothstep(.55,1.,t))
	r+=.025*sin(dir.x*13.+v)*sin(dir.z*11.-2.*v)
	return Vector2(r,shade)

func _rocks() -> void:
	f.rng.seed=911430
	var stone:=G.paint(preload("res://shaders/night_rock.gdshader"))
	stone.set_shader_parameter("grains",f.fog)
	f.stone=stone
	const RINGS:=18
	const COLS:=28
	for v in 3:
		var lumps:=[]
		for k in 7: lumps.append([Vector3(f.rng.randf_range(-1,1),f.rng.randf_range(-1,1),f.rng.randf_range(-1,1)).normalized(),f.rng.randf_range(-.16,.2),f.rng.randf_range(2.,6.)])
		var craters:=[]
		for k in 9: craters.append([Vector3(f.rng.randf_range(-1,1),f.rng.randf_range(-1,1),f.rng.randf_range(-1,1)).normalized(),f.rng.randf_range(.16,.42),f.rng.randf_range(.05,.13)])
		var pos:=[]
		var ink:=[]
		var acc:=[]
		for i in RINGS+1:
			var a:=i*PI/RINGS
			for j in COLS:
				var b:=j*TAU/COLS
				var dir:=Vector3(cos(b)*sin(a),cos(a),sin(b)*sin(a))
				var r:=_radius(dir,lumps,craters,v)
				pos.append(dir*r.x)
				var mottle:=.5+.5*sin(dir.dot(Vector3(2.3,1.7,-1.9))+v*1.7)
				ink.append(F.ALLOY.lerp(F.INK,.35+.4*mottle).darkened(.3*r.y))
				acc.append(Vector3.ZERO)
		for i in RINGS:
			for j in COLS:
				var l:=(j+1)%COLS
				var p0:Vector3=pos[i*COLS+j]
				var p1:Vector3=pos[(i+1)*COLS+j]
				var p2:Vector3=pos[(i+1)*COLS+l]
				var p3:Vector3=pos[i*COLS+l]
				var n:=(p1-p0).cross(p2-p0)+(p2-p0).cross(p3-p0)
				for q in [i*COLS+j,(i+1)*COLS+j,(i+1)*COLS+l,i*COLS+l]: acc[q]+=n
		var m:=G.new()
		for i in RINGS:
			for j in COLS:
				var l:=(j+1)%COLS
				for tri in [[i*COLS+j,(i+1)*COLS+j,(i+1)*COLS+l],[i*COLS+j,(i+1)*COLS+l,i*COLS+l]]:
					for q:int in tri:
						var p:Vector3=pos[q]
						var nn:Vector3=acc[q]
						if q<COLS: nn=Vector3.UP
						elif q>=RINGS*COLS: nn=Vector3.DOWN
						elif nn.dot(p)<0.: nn=-nn
						m.vertices.append(p)
						m.normals.append(nn.normalized())
						var cc:Color=ink[q]
						cc.a=0.
						m.colors.append(cc)
						m.coords.append(Vector2.ZERO)
		for k in 3:
			var c:Vector3=craters[k][0]
			var w:=c.cross(Vector3.UP if absf(c.y)<.9 else Vector3.RIGHT).normalized()
			var p:=c*_radius(c,lumps,craters,v).x*1.004
			for s in 6:
				var dir:=(c+w*.16*(s+1)+c.cross(w)*.08*sin(s*2.1+k)).normalized()
				var q:=dir*_radius(dir,lumps,craters,v).x*1.004
				m.beam(p,q,.011,F.LILAC if v%2 else F.BRASS,1)
				p=q
		f.add("rock%d"%v,m,stone)

func _accelerator(a) -> void:
	var m:=G.new()
	for i in 22:
		var angle:=i*TAU/22.
		var rot:=Basis(Vector3.BACK,angle)
		var axis:=rot.x
		var ink:=F.RED if i%2==0 else F.ICE
		f.ring(m,Vector3.ZERO,111.,6.1,12.,F.IRON,0,angle,.251,5)
		f.ring(m,Vector3.ZERO,104.,1.24,12.,ink,1,angle,.25,5)
		f.ring(m,Vector3.ZERO,114.,1.82,11.,ink,3,angle,.21,5)
		m.casing(axis*116.,Vector3(14.,4.7,16.),F.INK,rot)
		m.box(axis*119.+Vector3.BACK*7.8,Vector3(5.3,3.,1.),ink,1,rot)
		if i%2==0: m.beam(axis*105.,axis*77.,.8,ink,1)
	f.ring(m,Vector3.ZERO,128.,.93,2.4,F.BLUE,1,0.,TAU,123)
	f.ring(m,Vector3.ZERO,146.,.9,.01,F.ICE,3,0.,TAU,123)
	f.add(&"gyro",m)
	m=G.new()
	Cage.rotor(m,Vector3.ZERO,52.,8,1.65)
	f.add(&"rotor",m)
	m=G.new()
	for k:float in F.SIDES:
		var c:=F.RED if k<0. else F.ICE
		var joint:=Vector3(k*22.,0,0)
		m.casing(joint,Vector3(8.,15.,7.),F.IRON)
		m.box(joint+Vector3(0,0,3.5),Vector3(3.4,13.,.33),c,1)
		m.beam(Vector3(k*21.,0,0),Vector3(k*33.,-26.,0),2.8,F.ALLOY,0)
		m.beam(Vector3(k*23.,0,0),Vector3(k*33.,21.,0),3.9,F.INK,0)
		m.beam(Vector3(k*21.,0,.8),Vector3(k*30.,19.,.8),.52,c)
		m.beam(Vector3(k*30.,19.,.8),Vector3(k*21.,25.,.8),.5,c)
		m.casing(Vector3(k*33.,22.,0),Vector3(8.,9.,11.),F.IRON)
		for j in 7:
			m.box(Vector3(k*33.,19.+j*1.1,5.62),Vector3(6.,.42,.8),c,1)
		# Insulator string ending in the electrode the arcs jump from.
		var toward:=Basis(Vector3(0,0,k),Vector3.UP,Vector3(-k,0,0))
		var string:=PackedVector2Array([Vector2(0.,.8),Vector2(2.4,.8)])
		for d in 5:
			var z:=2.6+d*1.15
			string.append_array(PackedVector2Array([Vector2(z,.72),Vector2(z+.12,2.1-d*.12),Vector2(z+.5,2.1-d*.12),Vector2(z+.62,.72)]))
		string.append(Vector2(8.9,.72))
		f.lathe(m,Vector3(k*36.,22.,0.),toward,string,14,F.IVORY)
		f.lathe(m,Vector3(k*36.,22.,0.),toward,PackedVector2Array([Vector2(8.6,.9),Vector2(9.,1.6),Vector2(9.7,1.95),Vector2(10.4,1.6),Vector2(10.8,.6),Vector2(10.9,0.)]),16,c,1)
		f.ring_at(m,Transform3D(toward,Vector3(k*(36.-9.7),22.,0.)),2.6,.22,.25,c,3,24)
		for j in 5:
			m.box(Vector3(k*(40.+j*1.17),-12.,0.),Vector3(.58,98.-j*4.,.87),c,3)
	m.beam(Vector3(-32.,-9.,0.),Vector3(32,-9.,0.),3.,F.INK,0)
	f.add(&"magnet",m)
	m=G.new()
	# A fixed structural spine under the whole 360-degree helix. The
	# central playable deck is always the very same mesh as the main road.
	for j in 122:
		var station:=2730.+20.*j
		m.quad(a.pose(station,-13.,-2.3).origin,a.pose(station,13.,-2.3).origin,
				a.pose(station+20.,13.,-2.3).origin,a.pose(station+20.,-13.,-2.3).origin,F.INK)
		for side:float in F.SIDES:
			var c:=F.RED if side<0. else F.ICE
			var p:Vector3=a.pose(station,side*15.,-3.2).origin
			var q:Vector3=a.pose(station+20.,side*15.,-3.2).origin
			var r:Vector3=a.pose(station+10.,side*29.,-24.).origin
			var b:Vector3=a.pose(station+30.,side*29.,-24.).origin
			m.beam(p,q,2.6,F.INK,0)
			m.beam(p,r,1.03,F.ALLOY,0)
			m.beam(r,q,1.03,F.ALLOY,0)
			m.beam(r,b,2.35,F.IRON,0)
			m.beam(a.pose(station,side*15.,-1.62).origin,a.pose(station+20.,side*15.,-1.62).origin,.57,c)
			m.beam(a.pose(station,side*26.,-17.).origin,a.pose(station+20.,side*26.,-17.).origin,.9,c,3)
			if j%2==0:
				m.beam(r,a.pose(station+10.,0.,-6.).origin,1.43,F.INK,0)
	f.add(&"wall",m)
	m=G.new()
	var axis:=Vector3(0,1.9,0)
	for i in 8:
		var a0:=TAU*i/8.
		Cage.arc(m,axis,25.,a0,a0+.63,7,1.45,F.RED if i in [1,2,3,4] else F.ICE)
		f.ring(m,axis,27.,.31,.74,F.RED if i in [1,2,3,4] else F.ICE,1,a0+.12,.65,7)
	f.add(&"coil",m)

func tick(a) -> void:
	bolt.set_shader_parameter("clock",a.clock)
	bolt.set_shader_parameter("impulse",a.hero)
	core.set_shader_parameter("clock",a.clock)
	core.set_shader_parameter("glow",Vector3(a.tune.x,a.tune.y,a.hero))

func ray(a,p:Vector3,q:Vector3,colour:Vector4,wide:=1.) -> void:
	var d:=q-p
	if d.length_squared()<.01:return
	var axis:=d.normalized()
	var x:=axis.cross(Vector3.BACK if absf(axis.z)<.9 else Vector3.UP).normalized()
	var base:=Basis(x*wide,d,x.cross(axis)*wide)
	a.place(&"arc",Transform3D(base,p),colour)

func field(a,race:int) -> void:
	var start:=maxi(0,floori((a.u-540.)/75.))
	for j in range(start,mini(132,ceili((a.u+1240.)/75.))):
		var fixed:float=float(j)*75.+27.
		var side:=1. if j%2==0 else -1.
		var scatter:=sin(146.*j)
		var x:=side*(103.+66.*scatter)
		var y:=cos(92.*j)*104.
		var size:=11.+sin(29.*j)*8.
		if j%5==0:
			x*=2.23
			size*=2.
		var mat:Transform3D=a.pose(fixed,x,y)
		mat=mat.rotated_local(Vector3.RIGHT,.54*sin(j)+a.clock*(.07+.14*sin(j*41.)))
		mat=mat.rotated_local(Vector3.UP,j*.4-a.clock*.071).scaled_local(Vector3(1.22,.75,1.)*size)
		a.place("rock%d"%((j+1)%2+1 if race==2 else 0),mat)

func advance(a) -> void:
	tick(a)
	field(a,2)
	var u:float=a.u
	if u>775. and u<5680.:
		a.place(&"wall",Transform3D.IDENTITY)
		var earth:=center.rotated_local(Vector3.UP,a.clock*.15).rotated_local(Vector3.RIGHT,a.clock*.09)
		var energy:float=clampf(a.n.hits/5.,.0,1.)
		a.place(&"core",earth.scaled_local(Vector3.ONE*(61.+a.hero*7.)),Vector4(.23,.42,1.5,energy))
		for i in 2:
			var ring:=center.rotated_local(Vector3.UP,-.98+i*1.26).rotated_local(Vector3.RIGHT,.48*sin(a.clock*.34+i*2.7))
			ring=ring.rotated_local(Vector3.BACK,(i*2.-1.)*a.clock*.32)
			a.place(&"gyro",ring)
		a.place(&"rotor",earth.scaled_local(Vector3.ONE*1.46))
	for j in range(maxi(0,floori((u-205.)/165.)),mini(60,ceili((u+1120.)/165.))):
		var at:=j*165.+60.
		var m:Transform3D=a.pose(at)
		if at<2500. or at>5150.:
			a.place(&"magnet",m)
			if j%3==0:
				var reach:float=a.hero
				var p:Vector3=m*Vector3(-27,22,0)
				var q:Vector3=m*Vector3(27,22,0)
				ray(a,p,q,Vector4(.23,.79,1.,.46+reach*.5),.8+reach*.77)
		else:
			a.place(&"coil",m.rotated_local(Vector3.BACK,.44*sin(j*2.18+a.clock*.3)))
			if j%2==0:
				var side:=1. if j%4==0 else -1.
				var p:Vector3=m*Vector3(side*26.,2.,0.)
				var q:=p.lerp(center.origin,.75)+m.basis.x*side*36.
				ray(a,p,q,Vector4(.29,.53,1.,.83) if side>0. else Vector4(1.,.13,.25,.83),2.3)
	# The pulse from a successful contact outruns the player.
	if a.n.pulse>.02:
		var mark:float=a.n.strike+(1.-a.hero)*936.
		var p:Transform3D=a.pose(mark,0,2.)
		a.place(&"aura",p.scaled_local(Vector3.ONE*(19.+(1.-a.hero)*66.)))

func hint(a,s:float) -> void:
	var open:=Track.Night.vista(a.race,s-a.g.story.offset)
	if open<=0.:return
	tick(a)
	var loc:Transform3D=a.g.road.course.frame(s+344.)
	var side:=1. if s>16000. else -1.
	loc=loc.translated_local(Vector3(-132.*side,126.+273.*(1.-open),0)).rotated_local(Vector3.UP,.73*side)
	a.place(&"core",loc.scaled_local(Vector3.ONE*73.),Vector4(.06,.51,.91,.14))
	a.place(&"gyro",loc.rotated_local(Vector3.BACK,a.clock*.17))
