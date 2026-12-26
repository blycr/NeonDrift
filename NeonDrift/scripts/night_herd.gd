extends RefCounted
const G=preload("res://scripts/geometry.gd")
const F=preload("res://scripts/night_forms.gd")
const Track=preload("res://scripts/track.gd")
const PALE:=Color("cce2d9")
const CYAN:=Color("3ffff0")
const DEEP:=Color("15588d")
const MID:=Color("497cc6")
const DUSK:=Color("36298a")
const SHADE:=Color("150d40")
# Longitudinal stations, width, depth and keel offset.
const SHAPE:=[
	Vector4(-59,.36,.33,-1.),Vector4(-58,4.,1.,-.64),Vector4(-56,7.8,2.9,-.55),
	Vector4(-52,10.,5.,.3),Vector4(-46,12.9,7.3,.39),Vector4(-37,14.,9.44,.54),
	Vector4(-24,15.,11.,.51),Vector4(-12,15.2,11.3,.42),Vector4(0,13.83,10.65,.77),
	Vector4(12,10.65,8.9,.63),Vector4(24,7.71,6.4,.5),Vector4(36,5.,4.9,.34),
	Vector4(43,3.68,3.61,.12),Vector4(51,2.91,2.7,.15),Vector4(56,3.82,1.66,.23),Vector4(60,1.,.96,.61)]
var flesh:=G.paint(preload("res://shaders/night_whale.gdshader"))
var f:F

func skin(row:Vector4,a:float,extra:=0.) -> Vector3:
	return Vector3(cos(a)*(row.y+extra),sin(a)*(row.z+extra)+row.w,row.x)

# Lay the luminous contours on the undeformed skin so they bend with each
# fin stroke. Integer periods close the seam around the whale's back.
func _panel(m:G,a:Vector3,b:Vector3,c:Vector3,d:Vector3,ink:Color,start:Vector2,span:Vector2) -> void:
	var uv:=start+Vector2(4.,0.)
	m.triangle(a,b,c,ink,0,uv,uv+Vector2(span.x,0.),uv+span)
	m.triangle(a,c,d,ink,0,uv,uv+span,uv+Vector2(0.,span.y))

func _fin(m:G,side:float,tail:bool) -> void:
	var old:=[]
	for j in 21:
		var p:=float(j)/20.
		# Humpback flippers are long and narrow with a rounded tip; the
		# flukes are broad at the peduncle and swept to pointed tips.
		var width:=lerpf(1.,.24,p)*sqrt(maxf(0.,1.-pow(p,6.))) if not tail else lerpf(1.,.3,p)*sqrt(maxf(0.,1.-pow(p,4.)))
		var x:=side*(lerpf(1.7,27.,p) if tail else lerpf(10.,47.,p))
		var y:=.96+3.6*p*p if tail else -3.1-6.2*sin(PI*p*.85)+2.9*p
		var z:=51.+9.5*p*p-1.5*sin(PI*p) if tail else -27.+17.*p*p+6.*p
		var a:=Vector3(x,y,z)
		var b:=a+Vector3(.0,.9*width,width*(10.3 if tail else 10.8))
		var spine:=a.lerp(b,.3)+Vector3.UP*width*(1.3 if tail else 1.75)
		var belly:=a.lerp(b,.38)+Vector3.DOWN*width*(.9 if tail else 1.3)
		var row:=[a,spine,b,belly]
		if j>0:
			for k in 4:
				var next:=(k+1)%4
				_panel(m,old[k],old[next],row[next],row[k],DEEP if k==0 else (DUSK if k==1 else MID),Vector2(k,(j-1)*.35),Vector2(1.,.35))
			m.beam(old[0],a,.41 if tail else .6,CYAN,3)
			m.beam(old[2],b,.28,F.GOLD,1)
			m.beam(old[1],spine,.19,F.ICE,3)
			if j%3==0:
				m.beam(spine,b,.13,F.BLUE,3)
				f.point(m,spine+Vector3.UP*.19,Vector3.ONE*.43,F.WHITE)
			if not tail and j%2==0 and j<19:
				f.point(m,a+Vector3(0.,.1,-.35*width),Vector3(.62,.7,.9)*maxf(width,.45),MID,0)
		old=row
	for j in 4:
		var q:=.3+.17*j
		var w:=lerpf(1.,.24,q)*sqrt(1.-pow(q,6.))
		var start:=Vector3(side*lerpf(10.,47.,q),-3.1-6.2*sin(PI*q*.85)+2.9*q+.9*w,-27.+17.*q*q+6.*q+10.8*w)
		if tail: start=Vector3(side*(11.+j*4.),3.54,59.)
		var last:=start
		for k in range(1,19):
			var p:=start+Vector3(side*k*.63,.066*k*k+sin(k*.4)*1.86,k*2.7)
			if k%3!=2: m.beam(last,p,.3-.012*k,CYAN,3)
			last=p

func build(forms:F) -> void:
	if forms.batch.has(&"whale"): return
	f=forms
	flesh.set_shader_parameter("clouds",f.fog)
	var m:=G.new()
	for j in range(1,SHAPE.size()):
		var a:Vector4=SHAPE[j-1]
		var b:Vector4=SHAPE[j]
		for i in 36:
			var p:=TAU*i/36.
			var q:=TAU*(i+1)/36.
			_panel(m,skin(a,p),skin(a,q),skin(b,q),skin(b,p),DEEP if i<=17 else MID,Vector2(i*.5,(a.x+59.)*.14),Vector2(.5,(b.x-a.x)*.14))
		for side:float in F.SIDES:
			var az:=.033*j-.14
			var prev:=.033*(j-1)-.14
			for i in 3:
				var off:=i*.097
				var p:=skin(a,prev+off if side>0. else PI-prev-off,.23)
				var q:=skin(b,az+off if side>0. else PI-az-off,.23)
				m.beam(p,q,.33 if i==0 else .122,F.GOLD if i==0 else F.ICE,1 if i==0 else 3)
			if j>1 and j<11:
				var ang:=.74 if side>0. else PI-.74
				f.point(m,skin(a,ang,.21),Vector3(.5,.4,.95),CYAN,3)
			if j<6:
				var mouth_a:=skin(a,-.32 if side>0. else PI+.32,.16)
				var mouth_b:=skin(b,-.32 if side>0. else PI+.32,.16)
				m.beam(mouth_a,mouth_b,.51,SHADE,2)
	for side:float in F.SIDES:
		_fin(m,side,false)
		_fin(m,side,true)
		f.point(m,Vector3(side*14.,-1.03,-34.),Vector3(1.33,1.68,3.3),SHADE,2)
		f.point(m,Vector3(side*15.15,-.95,-34.23),Vector3(.45,.61,1.16),F.GOLD)
		for k in 7:
			var sp:=Vector3(side*(10.14+.66*k),3.2+1.06*k,-49.+4.*k)
			f.point(m,sp,Vector3.ONE*.28,CYAN)
	# A low dorsal hump two thirds of the way back, with a short ridge of
	# knuckles running down to the flukes.
	var fore:=Vector3(0,9.05,13.)
	var tip:=Vector3(0,12.9,24.5)
	var aft:=Vector3(0,7.1,25.)
	for side:float in F.SIDES:
		var root:=fore.lerp(aft,.45)+Vector3(side*1.35,-.5,0.)
		m.triangle(fore,tip,root,MID)
		m.triangle(tip,aft,root,DEEP)
	m.beam(fore,tip,.3,CYAN,3)
	m.beam(tip,aft,.18,F.ICE,3)
	for k in 5:
		var z:=29.+k*4.6
		var top:=lerpf(6.2,3.3,k/4.)+.25
		f.point(m,Vector3(0,top,z),Vector3(.55,.62-k*.07,1.25),MID,0)
	f.add(&"whale",m,flesh)
	_wind()

func _wind() -> void:
	var tower:=G.new()
	# Tapered tubular mast under a streamlined nacelle. The mast keeps going
	# down through the cloud deck; nothing hangs off it above the clouds.
	var upright:=Basis(Vector3.RIGHT,Vector3.FORWARD,Vector3.UP)
	f.lathe(tower,Vector3(0,0,-13.),upright,PackedVector2Array([Vector2(-300.,6.4),Vector2(-180.,5.3),Vector2(-60.,4.1),Vector2(-9.,3.3),Vector2(-5.,3.)]),18,F.ALLOY)
	f.lathe(tower,Vector3(0,0,0),Basis.IDENTITY,PackedVector2Array([Vector2(-31.,.6),Vector2(-30.,3.4),Vector2(-27.,6.4),Vector2(-21.,8.1),Vector2(-8.,8.4),Vector2(-1.,7.8),Vector2(1.5,6.9)]),24,F.IVORY,0,Vector2(1.,.92))
	f.ring(tower,Vector3(0,0,-14.),8.55,.5,.7,F.ICE,1,0.,TAU,32)
	f.ring(tower,Vector3(0,0,-24.),8.25,.32,.5,F.PINK,1,0.,TAU,32)
	for j in 4:
		var y:=-46.-j*44.
		var r:=4.1+.0092*(46.+j*44.)
		var band:=Transform3D(upright,Vector3(0,y,-13.))
		var collar:=G.new()
		f.ring(collar,Vector3(0,0,.5),r+.9,1.2,.5,F.IRON,0,0.,TAU,24)
		f.ring(collar,Vector3(0,0,-.35),r+.45,.45,1.1,F.ICE if j%2 else F.PINK,1,0.,TAU,24)
		for v in collar.vertices.size():
			tower.vertices.append(band*collar.vertices[v])
			tower.normals.append(upright*collar.normals[v])
			tower.colors.append(collar.colors[v])
			tower.coords.append(collar.coords[v])
	f.ring(tower,Vector3.ZERO,64.,.48,.01,F.ICE,3,0.,TAU,72)
	for j in 3:
		f.ring(tower,Vector3.ZERO,65.6,1.12,.55,F.PINK if j==1 else F.BRASS,1,.5+j*TAU/3.,.69,12)
	f.add(&"wind",tower)
	var blades:=G.new()
	for k in 3:
		var frame:=Basis(Vector3.BACK,k*TAU/3.)
		var root:=frame*Vector3(6,0,4.)
		var a:=frame*Vector3(16,5,6.)
		var b:=frame*Vector3(63,-4,4.)
		var c:=frame*Vector3(62,-6,4.)
		var d:=frame*Vector3(19,-3,1.)
		blades.quad(root,a,b,d,F.IVORY)
		blades.triangle(d,b,c,F.ALLOY)
		blades.beam(root,a,1.07,F.ICE)
		blades.beam(a,b,.89,F.WHITE,3)
		blades.beam(b,c,1.6,F.PINK)
		blades.beam(a.lerp(b,.74),b,1.08,F.BRASS)
		blades.beam(root,d,2.41,F.IRON,0)
	f.lathe(blades,Vector3.ZERO,Basis.IDENTITY,PackedVector2Array([Vector2(-.5,6.7),Vector2(2.,6.8),Vector2(5.,6.2),Vector2(8.,4.6),Vector2(10.5,2.4),Vector2(12.,.4)]),24,F.IVORY)
	f.ring(blades,Vector3(0,0,1.2),6.95,.55,.9,F.JADE,1,0.,TAU,32)
	f.add(&"sails",blades)

func _turbines(a,at:Transform3D,i:int) -> void:
	var side:=1. if i%2 else -1.
	var wind:=at.translated_local(Vector3(side*(134.+27.*sin(i*56.)),15.+43.*sin(i*7.31),0))
	wind=wind.rotated_local(Vector3.UP,side*.29)
	a.place(&"wind",wind)
	a.place(&"sails",wind.rotated_local(Vector3.BACK,i*2.+a.clock*(.37+.11*sin(i*47.))))

func advance(a) -> void:
	var u:float=a.u
	flesh.set_shader_parameter("clock",a.clock)
	flesh.set_shader_parameter("music",a.tune)
	for i in range(maxi(0,floori((u-311.)/192.)),mini(53,ceili((u+1170.)/192.))):
		var s:=i*192.+96.
		if (s>1360. and s<2110.) or (s>5570. and s<6530.): continue
		_turbines(a,a._anchor(s),i)
	# The herd crosses the road in a single unbroken flight. Keep their
	# horizontal separation until the belly has cleared a jumping player.
	var leg:=1 if u>4040. else 0
	var jump:Vector3=Track.Night.FLIGHTS[1][leg]
	var t:float=(u-jump.x)/jump.y
	var side:=1. if leg==0 else -1.
	var step:=smoothstep(-.56,1.44,t)
	var mid:=smoothstep(-.28,.25,t)*(1.-smoothstep(.72,1.35,t))
	var delta:=side*lerpf(262.,-288.,step)
	var height:float=lerpf(-56.,24.,mid)+6.*sin(t*5.)
	var leader:Transform3D=a._anchor(u+lerpf(252.,133.,smoothstep(-1.17,.37,t)))
	leader=leader.translated_local(Vector3(delta,height,0.))
	var bank:=-side*.51*sin(PI*t)
	leader=leader.rotated_local(Vector3.UP,side*1.28).rotated_local(Vector3.RIGHT,.33*cos(2.8*t+.4)).rotated_local(Vector3.BACK,bank)
	if t> -1.92 and t<2.25:
		a.place(&"whale",leader.scaled_local(Vector3.ONE*(1.37 if leg==0 else 1.75)),Vector4(1.,.12,.0,1.))
		for i in (3 if leg else 1):
			var calf:=leader.translated_local(Vector3(-side*(34.+18.*i),15.+13.*cos(t*4.+i),86.+i*39.)).rotated_local(Vector3.RIGHT,-.22)
			a.place(&"whale",calf.scaled_local(Vector3.ONE*(.45+.08*i)),Vector4(i+2.,.48,.0,1.))
	# Two young whales surf the cloud layer beside the wind farm.
	var fade:=Track.window(u,1820.,2430.,5190.,5610.)+Track.window(u,6410.,6990.,8340.,9000.)
	if fade>.0:
		for i in 2:
			var k:=1. if i==0 else -1.
			var anchored:Transform3D=a.pose(u+58.+sin(u*.0032+i*4.)*31.,k*(41.+(1.-fade)*155.),4.+sin(u*.007+4.*i)*13.)
			anchored=anchored.rotated_local(Vector3.RIGHT,cos(u*.009)*.15).rotated_local(Vector3.BACK,k*.4)
			a.place(&"whale",anchored.scaled_local(Vector3.ONE*.45),Vector4(i*4.,.84,.0,1.))

func hint(a,s:float) -> void:
	var loc:=Track.Night.vista(a.race,s)
	if loc<=0.:return
	flesh.set_shader_parameter("clock",a.clock)
	flesh.set_shader_parameter("music",a.tune)
	var pos:Transform3D=a.g.road.course.frame(s+133.)
	pos=pos.translated_local(Vector3(sin(s*.0027)*(39.+(1.-loc)*170.),26.+(1.-loc)*215.,0.))
	pos=pos.rotated_local(Vector3.UP,-cos(s*.0027)*.78)
	a.place(&"whale",pos.scaled_local(Vector3.ONE*.78),Vector4(1.,.27,0.,1.))
