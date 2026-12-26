extends RefCounted
## A two-kilometre flying dry dock. Its jaws and both longitudinal
## conveyor lines sit on the same tangent as the catapult.
const F=preload("res://scripts/night_forms.gd")
const G=preload("res://scripts/geometry.gd")
const Track=preload("res://scripts/track.gd")
const MOUTH:=2340.
const AFT:=4620.
const YELLOW:=Color("ffb337")
const VERMILION:=Color("d3482e")
const NAVY:=Color("1c2b44")
const CHALK:=Color("bea993")
const ROCK:=Color("464961")
const STAMP:=Color("f3e3b1")
var f:F

func build(forms:F) -> void:
	if forms.batch.has(&"bulkhead"):return
	f=forms
	_entry()
	_segment()
	_fleet()

func _engine(m:G,p:Vector3,r:float) -> void:
	f.ring(m,p,r,r*.33,r*.72,NAVY,0)
	f.ring(m,p+Vector3.BACK*r*.36,r*.94,r*.07,.38,F.ALLOY,0)
	f.ring(m,p+Vector3.BACK*r*.4,r*.84,r*.03,.27,F.GOLD)
	f.ring(m,p+Vector3.BACK*r*.16,r*.72,r*.68,1.,F.BLUE,3)
	f.ring(m,p+Vector3.BACK*r*.19,r*.69,r*.11,.58,F.ICE)
	f.ring(m,p+Vector3.BACK*r*.21,r*.41,r*.39,.2,F.WHITE,1)
	for i in 16:
		var rot:=Basis(Vector3.BACK,i*TAU/16.)
		m.box(p+rot.x*r*.975,Vector3(.13,.17,.64)*r,ROCK,0,rot)
		m.box(p+rot.x*r+Vector3.BACK*.345*r,Vector3(.18,.08,.01)*r,F.ICE if i%4==0 else F.ALLOY,1 if i%4==0 else 0,rot)

func _entry() -> void:
	var m:=G.new()
	m.casing(Vector3(0,-44.,-16),Vector3(232,68,98),NAVY)
	m.casing(Vector3(0,-14.5,19.),Vector3(157.,14.,77.),ROCK)
	m.casing(Vector3(0,94.,-56.),Vector3(245.,89.,190.),ROCK)
	m.casing(Vector3(0,72.,-4.),Vector3(181.,39.,119.),CHALK)
	m.casing(Vector3(0,124.,-41.),Vector3(150.,52.,69.),NAVY)
	m.box(Vector3(0,80.,55.9),Vector3(156.,9.,1.8),F.INK)
	for k in range(-13,14):
		m.box(Vector3(k*5.65,80.,57.),Vector3(5.33,4.,1.14),F.ICE if k%5 else F.GOLD,3)
		m.box(Vector3(k*5.65,89.,56.),Vector3(4.76,2.,1.14),F.WHITE,1)
	for i in 3:
		var w:=105.-i*20.
		m.box(Vector3(0,118.+7.*i,-3.),Vector3(w,3.1,2.3),F.ICE,1)
	for side:float in F.SIDES:
		m.casing(Vector3(side*85.,19.,-16.),Vector3(82.,103.,96.),NAVY)
		m.casing(Vector3(side*79.,24.,15.),Vector3(60.,124.,65.),ROCK)
		m.casing(Vector3(side*104.,27.,23.),Vector3(26.,164.,58.),CHALK)
		m.box(Vector3(side*104.,73.,53.),Vector3(25.,19.,3.),VERMILION)
		m.box(Vector3(side*104.,57.,53.),Vector3(25.,2.,3.),YELLOW,1)
		m.box(Vector3(side*48.,19.,24.),Vector3(7.,55.,20.),F.ALLOY)
		m.box(Vector3(side*42.1,19.,34.),Vector3(.81,57.,1.),F.GOLD,1)
		for k in 5:
			var p:=Vector3(side*(52.+k*8.),24.,51.)
			m.casing(p,Vector3(7.,61.-k*4.,14.),ROCK if k%2 else NAVY)
			for j in 6: m.box(p+Vector3(0,18.-j*6.,7.05),Vector3(5.,1.84,.42),F.BRASS if j%2 else F.ICE,1 if k==0 else 3)
		# Loaded nacelles on swept wings, antennae and working beacons.
		var bank:=Basis(Vector3.BACK,.173*side)
		m.casing(Vector3(side*208.,53.,-46.),Vector3(267.,38.,90.),ROCK,bank)
		m.box(Vector3(side*209.,54.,-.25),Vector3(201.,9.,2.),NAVY,0,bank)
		m.box(Vector3(side*212.,43.,1.),Vector3(207.,1.9,2.),F.ICE,1,bank)
		for j in 3:
			var hub:=Vector3(side*(143.+68.*j),34.+11.*j,12.-j*7.)
			_engine(m,hub,34.-j*3.5)
			m.casing(hub+Vector3(0,0,-67.),Vector3(62.-5.*j,64.-4.*j,125.),NAVY)
			m.casing(hub+Vector3(0,-41.,-44.),Vector3(35.,22.,81.),VERMILION)
			m.box(hub+Vector3(0,-41.,-2.),Vector3(27.,2.6,3.),F.GOLD,1)
		for j in 5:
			var x:=side*(54.+j*12.)
			m.beam(Vector3(x,113.,-22.),Vector3(x,153.+21.*j,-22.),1.6,ROCK,0)
			m.box(Vector3(x,153.+21.*j,-22.),Vector3(2.2,3.6,2.2),F.RED,1)
		for j in 4:
			var t:=Vector3(side*(53.+j*14.),-51.,14.)
			m.beam(t,t+Vector3(-side*39.,-48.,-64.),6.,F.IRON,0)
		for j in 4:
			var p:=Vector3(side*(22.+j*7.),65.,54.)
			m.beam(p,p+Vector3(-side*4.,-4.,0.),1.1,YELLOW)
			m.beam(p,p+Vector3(side*4.,-4.,0.),1.1,YELLOW)
		m.box(Vector3(side*27.,52.,34.),Vector3(34.,1.,2.),F.GOLD,1)
	f.add(&"bulkhead",m)
	m=G.new()
	m.casing(Vector3.ZERO,Vector3(45.,63.,5.9),NAVY)
	for i in 4:
		m.box(Vector3(-15.+i*10.,0,3.12),Vector3(9.5,60.,.41),ROCK)
		m.box(Vector3(-15.+i*10.,0,3.47),Vector3(.52,57.,.37),F.BRASS,3)
		for j in 9:
			m.box(Vector3(-15.+i*10.,-26.+j*6.,3.64),Vector3(8.,3.55,.48),F.INK)
	for sign_x:float in F.SIDES:
		m.box(Vector3(21.5*sign_x,0.,3.8),Vector3(1.3,60.,.6),F.GOLD,1)
		for j in 5:
			var p:=Vector3(-15.+7.*j,9.,5.*sign_x)
			m.beam(p+Vector3(0,-6.,0),p+Vector3(4.,0,0),1.22,F.GOLD)
			m.beam(p+Vector3(0,6.,0),p+Vector3(4.,0,0),1.22,F.GOLD)
		m.box(Vector3(0,0,5.*sign_x),Vector3(42.,1.,1.),F.RED,1)
	f.add(&"shutter",m)

func _box(m:G,p:Vector3,c:Color) -> void:
	m.casing(p,Vector3(10.,9.,20.),c)
	for k:float in F.SIDES:
		for j in 9: m.box(p+Vector3(k*5.,0.,-8.+2.*j),Vector3(.35,6.9,1.1),c.darkened(.28))
		for j:float in F.SIDES:
			m.box(p+Vector3(k*4.64,0.,9.7*j),Vector3(.6,9.,.6),NAVY)
			m.box(p+Vector3(k*2.15,0.,10.13*j),Vector3(.18,8.6,.18),CHALK)
			m.box(p+Vector3(k*3.67,3.3,10.26*j),Vector3(1.49,.25,.15),F.GOLD,1)
		m.box(p+Vector3(k*5.14,-3.8,0.),Vector3(.19,.19,16.7),F.ICE,3)
	m.box(p+Vector3(0,-4.54,0),Vector3(8.,.11,18.),NAVY)
	for j in 3: m.box(p+Vector3(0,-4.71,-3.+3.*j),Vector3(6.1,.11,.48),YELLOW,1)

func _segment() -> void:
	for i in 3:
		var m:=G.new()
		var ink:=F.ICE if i!=2 else YELLOW
		m.box(Vector3(0,42,0),Vector3(115.,7.,120.),F.INK)
		m.box(Vector3(0,-12.,0),Vector3(115.,8.,120.),F.INK)
		for side:float in F.SIDES:
			m.box(Vector3(side*54.,8.,0),Vector3(9.,59.,120.),ROCK,2)
			m.box(Vector3(side*24.,34.,0),Vector3(3.,4.,120.),F.IRON)
			m.box(Vector3(side*23.6,31.9,0),Vector3(1.51,.34,120.),ink,1)
			m.box(Vector3(side*6.,36.,0),Vector3(2.,4.,120.),ROCK)
			m.box(Vector3(side*6.,33.9,0),Vector3(1.41,.32,120.),F.WHITE,3)
			m.box(Vector3(side*32.,-5.,0),Vector3(27.,4.,120.),ROCK)
			m.box(Vector3(side*19.,-2.76,0),Vector3(.83,.4,120.),YELLOW,1)
			for j in 4:
				var p:=Vector3(side*36.,0.,45.-j*30.)
				m.casing(p+Vector3(0,14.,0),Vector3(7.,42.,3.2),NAVY)
				m.beam(p+Vector3(-side*14.,34.,0),p+Vector3(0,14,0),3.1,CHALK,0)
				m.beam(p+Vector3(-side*15.,32.,1.),p+Vector3(-side*2.,13,1.),.62,ink,1)
				m.box(p+Vector3(-side*3.5,6.,0),Vector3(.43,13.,2.),F.GOLD,1)
				m.box(p+Vector3(-side*36.,36.,0),Vector3(59.,3.,2.),ROCK)
				for b in 2:
					m.box(p+Vector3(side*(-16.+b*1.71),-.64,0),Vector3(1.25,.76,27.),F.BRASS if b else F.ICE,3)
				if (i+j)%2==0:
					var c:Color=[VERMILION,CHALK,F.IRON][(i+j)%3]
					_box(m,p+Vector3(-side*9.,2.,-8.),c)
					if j%3!=1: _box(m,p+Vector3(-side*9.,11.43,-8.),CHALK)
				for k in 6:
					var hub:=p+Vector3(side*(-6.),20.+k*1.11,5.)
					m.box(hub,Vector3(1.07,.35,3.1),F.ICE if k%2 else YELLOW,1)
		f.add("bay%d"%i,m)
	var m:=G.new()
	_box(m,Vector3.ZERO,VERMILION)
	for side:float in F.SIDES:
		m.box(Vector3(side*4.,6.,0),Vector3(1.5,3.,15.),ROCK)
		for j:float in F.SIDES: m.beam(Vector3(side*4,4.5,j*7.5),Vector3(side*4,22.,j*7.5),.36,F.ALLOY,0)
	m.box(Vector3(0,16.,0),Vector3(13.,4.,19.),F.INK)
	m.box(Vector3(0,16.,9.61),Vector3(12.,.59,.54),F.RED,1)
	f.add(&"crane",m)
	m=G.new()
	m.casing(Vector3.ZERO,Vector3(3.8,1.62,6.),CHALK)
	m.casing(Vector3(0,-.24,1.),Vector3(4.1,.49,3.),NAVY)
	for k:float in F.SIDES:
		m.casing(Vector3(k*2.8,.3,.4),Vector3(3.,.73,2.3),VERMILION)
		m.casing(Vector3(k*3.83,.1,.22),Vector3(1.67,1.46,4.05),F.IRON)
		_engine(m,Vector3(k*3.83,.14,2.33),.92)
		m.box(Vector3(k*2.18,.51,1.58),Vector3(1.56,.41,.13),YELLOW,1)
		m.beam(Vector3(k*1.5,0.,0.),Vector3(k*3.,2.03,1.),.44,ROCK,0)
		m.beam(Vector3(k*1.54,-.81,2.),Vector3(k*1.54,-2.05,2.),.14,F.GOLD)
		m.beam(Vector3(k*1.54,-2.05,2.),Vector3(.0,-3.37,2.),.23,F.GOLD)
	m.box(Vector3(0,0,3.),Vector3(2.46,.46,.31),F.GOLD,1)
	f.add(&"tow",m)

# Thin tapered surface between a root and a tip chord, with a raised
# spine so the plate has thickness from every angle.
func _foil(m:G,root_a:Vector3,root_b:Vector3,tip_a:Vector3,tip_b:Vector3,lift:Vector3,thick:Vector2,ink:Color) -> void:
	var ra:=root_a.lerp(root_b,.32)
	var ta:=tip_a.lerp(tip_b,.32)
	for s:float in F.SIDES:
		var rs:=ra+lift*thick.x*s
		var ts:=ta+lift*thick.y*s
		m.quad(root_a,rs,ts,tip_a,ink)
		m.quad(rs,root_b,tip_b,ts,ink)
	m.quad(tip_a,ta+lift*thick.y,tip_b,ta-lift*thick.y,ink)

func _fleet() -> void:
	var m:=G.new()
	# Streamlined hull, nose toward -Z, engines aft.
	f.lathe(m,Vector3(0,3.,0),Basis.IDENTITY,PackedVector2Array([Vector2(-51.,.6),Vector2(-49.,3.6),Vector2(-45.,6.3),Vector2(-39.,8.),Vector2(-31.,8.7)]),28,F.IVORY,0,Vector2(1.,.8))
	f.lathe(m,Vector3(0,3.,0),Basis.IDENTITY,PackedVector2Array([Vector2(-31.,8.7),Vector2(-12.,9.),Vector2(10.,8.8),Vector2(21.,7.4),Vector2(27.,5.),Vector2(29.,1.)]),28,NAVY,0,Vector2(1.,.8))
	f.ring(m,Vector3(0,3.,-31.),8.85,.5,.8,F.ICE,1,0.,TAU,32)
	f.ring(m,Vector3(0,3.,-29.6),8.9,.35,.5,VERMILION,0,0.,TAU,32)
	# Canopy and dorsal stripe.
	f.lathe(m,Vector3(0,9.1,-38.),Basis.IDENTITY,PackedVector2Array([Vector2(-7.,.2),Vector2(-5.,1.6),Vector2(0.,2.3),Vector2(5.,1.9),Vector2(7.,.3)]),16,F.INK,2,Vector2(1.6,.7),false)
	m.casing(Vector3(0,10.,-6.),Vector3(3.2,1.4,40.),VERMILION)
	m.box(Vector3(0,10.75,-6.),Vector3(.5,.2,38.),F.GOLD,1)
	f.ring(m,Vector3(0,3.,-47.6),5.05,.45,.5,F.ICE,1,0.,TAU,28)
	f.ring(m,Vector3(0,3.,-50.4),1.9,.35,.4,F.WHITE,1,0.,TAU,16)
	for side:float in F.SIDES:
		# Swept wing through the nacelle, lit along the leading edge.
		var root_a:=Vector3(side*7.,1.,-4.)
		var root_b:=Vector3(side*7.,1.6,18.)
		var tip_a:=Vector3(side*36.,3.6,12.)
		var tip_b:=Vector3(side*36.,3.9,21.)
		_foil(m,root_a,root_b,tip_a,tip_b,Vector3.UP,Vector2(1.2,.45),ROCK)
		m.beam(root_a+Vector3.UP*.3,tip_a+Vector3.UP*.3,.36,F.ICE,1)
		m.beam(tip_a+Vector3.UP*.2,tip_b+Vector3.UP*.2,.55,VERMILION,1)
		# Engine nacelle with an ivory intake cowl.
		var hub:=Vector3(side*27.,3.,0.)
		f.lathe(m,hub,Basis.IDENTITY,PackedVector2Array([Vector2(-3.,4.6),Vector2(-1.,5.9),Vector2(3.,6.3),Vector2(8.,6.3)]),24,F.IVORY,0,Vector2.ONE,false)
		f.lathe(m,hub,Basis.IDENTITY,PackedVector2Array([Vector2(8.,6.3),Vector2(23.,6.2),Vector2(28.,5.8),Vector2(29.6,5.5)]),24,NAVY,0,Vector2.ONE,false)
		f.ring(m,hub+Vector3(0,0,-3.),4.7,1.2,.6,F.INK,0,0.,TAU,24)
		f.ring(m,hub+Vector3(0,0,-1.4),4.3,4.3,.2,F.INK,0,0.,TAU,24)
		f.ring(m,hub+Vector3(0,0,-1.6),1.3,1.3,.6,F.ALLOY,0,0.,TAU,12)
		f.ring(m,hub+Vector3(0,0,8.),6.45,.4,.6,F.BRASS,1,0.,TAU,24)
		_engine(m,hub+Vector3(0,0,30.),5.8)
		# Canted tail fins.
		var fin:=Basis(Vector3.BACK,-.33*side)
		_foil(m,Vector3(side*5.,6.5,12.),Vector3(side*5.,6.5,27.),Vector3(side*5.,6.5,22.)+fin*Vector3(0,15.,0),Vector3(side*5.,6.5,29.)+fin*Vector3(0,15.,0),fin*Vector3.RIGHT,Vector2(.9,.35),F.IVORY)
		m.beam(Vector3(side*5.,7.,12.),Vector3(side*5.,6.5,22.)+fin*Vector3(0,15.,0),.3,F.ICE,1)
		# Slung containers on cradle arms.
		for j in 3:
			var c:=Vector3(side*5.7,-8.,-18.+20.*j)
			_box(m,c,VERMILION if j==1 else F.IRON)
			for e:float in F.SIDES: m.beam(c+Vector3(0,4.4,e*7.),c+Vector3(-side*1.5,9.,e*7.),.7,ROCK,0)
	f.add(&"tug",m)

func _gate(a,station:float,departure:bool) -> void:
	var approach:float=station-a.u
	if approach< -240. or approach>2150.:return
	var base:Transform3D=a.pose(station)
	var opening:=smoothstep(-640.,-112.,-approach)
	if departure: opening=smoothstep(-591.,-138.,-approach)
	if departure: base=base.rotated_local(Vector3.UP,PI)
	a.place(&"bulkhead",base)
	for k:float in F.SIDES:
		var leaf:=base.translated_local(Vector3(k*(22.6+49.*opening),24.,7.))
		if k<0.: leaf=leaf.rotated_local(Vector3.UP,PI)
		a.place(&"shutter",leaf)

func _escort(a) -> void:
	var n=a.n
	for i in n.BEATS[3].size():
		var mark:Vector3=n.BEATS[3][i]
		var d:float=mark.x-a.u
		if d>mark.z+500. or d< -251.:continue
		var rise:=smoothstep(.0,340.,d-mark.z)+smoothstep(-mark.z*.48,40.,-d)
		var x:float=n.line(mark,a.u+34.,i)
		var s:float=maxf(mark.x-mark.z,a.u+35.+93.*rise)
		var k:=1. if mark.y>0. else -1.
		var p:Transform3D=a.pose(s,x+rise*k*17.,6.+rise*12.+sin(a.clock*3.)*.37)
		var in_bay:=s>2100. and s<4650.
		if not in_bay: p.origin.y+=rise*19.
		p=p.rotated_local(Vector3.BACK,k*(-.16*rise+.09*sin(a.clock*2.)))
		a.place(&"tow",p)
		if rise<.35 and absf(x-a.g.pilot.lateral)<3.25:
			var tail:Vector3=a.pose(a.u+3.,a.g.pilot.lateral,1.21).origin
			for side:float in F.SIDES:
				var q:=p*Vector3(side*3.83,.13,2.41)
				var z:Vector3=tail+p.basis.x*side
				var eye:=Basis.looking_at(q-z,p.basis.y)
				a.place(&"bolt",Transform3D(eye.scaled_local(Vector3(.037,.071,q.distance_to(z))),(q+z)*.5))

func advance(a) -> void:
	var u:float=a.u
	_gate(a,MOUTH,false)
	_gate(a,AFT,true)
	_escort(a)
	for j in 19:
		var s:=MOUTH+j*120.+60.
		if s-u>1390. or s-u< -130.:continue
		a.place("bay%d"%(j%3),a.pose(s))
		if j%2!=0:
			var x:=sin(j*23.+a.clock*.69)
			var p:Transform3D=a.pose(s,x*25.,17.4+sin(j*3.+a.clock*1.07)*3.)
			a.place(&"crane",p.rotated_local(Vector3.BACK,.031*x))
	for j in 10:
		var s:=4690.+44.*j
		if absf(s-u)>720.:continue
		var k:float=smoothstep(4470.,4780.,u)
		for side:float in F.SIDES:
			var m:Transform3D=a.pose(s,side*(20.+5.*k),.1)
			m=m.rotated_local(Vector3.BACK,-side*.21).scaled_local(Vector3(.16,.82,.81))
			a.place(&"shutter",m)
	for j in 3:
		var t:=Track.window(u,-850.,-170.,1180.,1810.)+Track.window(u,4460.,5150.,8330.,9120.)
		if t<=0.:continue
		var side:=1. if j==1 else -1.
		var side_x:=side*(96.+52.*j+42.*sin(.0014*u+j)+310.*(1.-t))
		var p:Transform3D=a._anchor(u+170.+124.*sin(.0018*u+2.45*j))
		p=p.translated_local(Vector3(side_x,27.+56.*cos(j*4.2+.0022*u),0.))
		p=p.rotated_local(Vector3.UP,side*.31).rotated_local(Vector3.BACK,.17*cos(j+a.clock*.8))
		a.place(&"tug",p.scaled_local(Vector3.ONE*(1.61-.22*j)))

func hint(a,s:float) -> void:
	var t:=Track.Night.vista(a.race,s)
	if t<=0.:return
	for i in 3:
		var p:Transform3D=a.g.road.course.frame(s+135.+i*72.)
		p=p.translated_local(Vector3(sin(s*.0019+i*.73)*84.,30.+i*14.+(1.-t)*229.,0))
		p=p.rotated_local(Vector3.UP,cos(s*.002+i)*.64).rotated_local(Vector3.BACK,sin(i*1.6+s*.004)*.22)
		a.place(&"tug",p.scaled_local(Vector3.ONE*1.14))
