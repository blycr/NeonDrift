extends RefCounted
## Two curling walls follow the driver's arc length all the way down to the
## sunken district. The crest closes overhead twice, then turns into a ramp.
const G=preload("res://scripts/geometry.gd")
const F=preload("res://scripts/night_forms.gd")
const Track=preload("res://scripts/track.gd")
const WATER:=250.
const FIRST:=2
const LAST:=28
const HUES:=[Vector3(.12,1.24,1.35),Vector3(1.15,.09,.56),Vector3(.62,.18,1.49),Vector3(.19,1.73,.65)]
var f:F
var current:=G.paint(preload("res://shaders/night_wave.gdshader"))
var medusa:=G.paint(preload("res://shaders/night_medusa.gdshader"))
var waterfront:=G.paint(preload("res://shaders/night_waterfront.gdshader"))

func build(a) -> void:
	f=a.f
	if f.batch.has(&"medusa"): return
	_life()
	_city()
	current.set_shader_parameter("spray",f.fog)
	for i in range(FIRST,LAST): _curl(a,i)

func _curl(a,index:int) -> void:
	var m:=G.new()
	var count:=20
	var rows:=15
	for side:float in F.SIDES:
		var last:=PackedVector3Array()
		for j in range(count+1):
			var s:=WATER*(index+float(j)/count)
			var up:=Track.window(s,530.,1240.,6190.,6890.)
			var close:=Track.window(s,1310.,2010.,2630.,3430.)+Track.window(s,3720.,4370.,5110.,6270.)
			var at:Transform3D=a.pose(s)
			var phase:=s*.022+1.1*side
			var row:=PackedVector3Array()
			for k in range(rows+1):
				var h:=float(k)/rows
				var curl:=smoothstep(.51,1.,h)
				var x:=21.+sin(h*PI)*8.+3.7*cos(phase*.66+h*6.)+3.4*sin(s*.037-h*3.)
				x+=18.*(1.-smoothstep(0.,.25,h))
				var y:float=-38.+h*106.+3.6*sin(phase*1.18)+4.*sin(s*.008-.65*side)
				x=lerpf(x,lerpf(18.+4.7*sin(phase*.46),-.43,close),curl)
				y-=curl*(8.+10.*close+6.*sin(phase*.71))
				y-=smoothstep(.86,1.,h)*6.5*(1.-close)
				x+=(1.-up)*66.
				y-=(1.-up)*84.
				row.append(at*Vector3(side*x,y,0))
				if j==0 or k==0: continue
				var uv:=Vector2(s,h)
				var u:=Vector2(WATER/count,0.)
				var v:=Vector2(0.,1./rows)
				m.triangle(last[k-1],row[k-1],row[k],F.ICE,0,uv-u-v,uv-v,uv)
				m.triangle(last[k-1],row[k],last[k],F.ICE,0,uv-u-v,uv,uv-u)
			last=row
	f.add("wake%d"%index,m,current)

func _life() -> void:
	f.rng.seed=617242
	var m:=G.new()
	var slices:=40
	var prev:=PackedVector3Array()
	for i in range(13):
		var arc:=i*1.942/12.
		var row:=PackedVector3Array()
		for j in slices:
			var angle:=j*TAU/slices
			var r:=sin(arc)*(7.63+.46*sin(angle*8.)*sin(arc))
			var y:=6.3*cos(arc)+.66*sin(5.*angle)*smoothstep(1.,1.94,arc)
			var p:=Vector3(cos(angle)*r,y,sin(angle)*r)
			row.append(p)
		if i>0:
			for j in slices:
				var k:=(j+1)%slices
				m.quad(prev[j],row[j],row[k],prev[k],F.ICE)
				if i==12: m.beam(row[j],row[k],.114,F.WHITE,2)
				if j%5==1: m.beam(prev[j],row[j],.065,F.WHITE,1)
		prev=row
	for j in 23:
		var v:=TAU*j/23.
		var r:=f.rng.randf_range(1.4,6.9)
		var length:=f.rng.randf_range(6.,17.)
		var p:=Vector3(cos(v)*r,-1.,sin(v)*r)
		for k in range(1,13):
			var s:=float(k)/12.
			var d:float=r*(1.-s*.41)+.61*sin(9.*s+v)
			var w:=v+s*.56
			var q:=Vector3(cos(w)*d,-1.-s*length,sin(w)*d)
			m.beam(p,q,lerpf(.16,.046,s),F.BLUE,1)
			if k%4==2: f.point(m,q,Vector3(.127,.26,.127),F.PINK,2)
			p=q
	for j in 6:
		var v:=TAU*j/6.
		var p:=Vector3(cos(v)*1.91,1.1,sin(v)*1.91)
		f.point(m,p,Vector3(.83,2.56,.83),F.GOLD,2)
	f.add(&"medusa",m,medusa)
	m=G.new()
	# Laterally compressed bodies with a forked tail and a dorsal fin.
	var along:=Basis(Vector3(0,0,-1),Vector3.UP,Vector3.RIGHT)
	var body:=PackedVector2Array([Vector2(-.9,.035),Vector2(-.66,.11),Vector2(-.3,.25),Vector2(.12,.3),Vector2(.5,.24),Vector2(.76,.13),Vector2(.9,.03)])
	for j in 97:
		var angle:=f.rng.randf_range(.0,TAU)
		var x:=f.rng.randf_range(-17.,17.)
		var spread:=sqrt(1.-pow(x/17.,2.))*f.rng.randf_range(.07,1.)
		var p:=Vector3(x,sin(angle)*spread*4.,cos(angle)*spread*6.2+x*.49)
		var r:=f.rng.randf_range(.58,1.43)
		var scaled:=PackedVector2Array()
		for q:Vector2 in body: scaled.append(q*r)
		f.lathe(m,p,along,scaled,8,F.WHITE,3,Vector2(.42,1.))
		var root:=p-Vector3(.84,0,0)*r
		m.triangle(root,p+Vector3(-1.24,.36,0)*r,p-Vector3(1.06,0,0)*r,F.ICE,3)
		m.triangle(root,p-Vector3(1.06,0,0)*r,p+Vector3(-1.24,-.36,0)*r,F.ICE,3)
		m.triangle(p+Vector3(.08,.28,0)*r,p+Vector3(-.34,.47,0)*r,p+Vector3(-.44,.22,0)*r,F.ICE,3)
	f.add(&"shoal",m,medusa)
	m=G.new()
	for j in 196:
		var x:=f.rng.randf_range(-11.,11.)
		var p:=Vector3(x,f.rng.randf_range(-1.,11.),f.rng.randf_range(-35.,35.))
		f.point(m,p,Vector3.ONE*f.rng.randf_range(.014,.125),F.WHITE,3)
	f.add(&"spume",m,medusa)

# Each block uses a fixed footprint, with rooftop ribs, glazed setbacks and
# a few old signs. All of the frontage stays beyond the driving envelope.
func _city() -> void:
	var inks:=[F.PINK,F.ICE,F.BRASS,F.LILAC]
	for block in 3:
		var m:=G.new()
		for k in 5:
			var i:int=block*5+k
			var z:=42.*(k-2)
			var w:=23.+13.*(.5+.5*cos(i*4.17))
			var h:=21.+63.*(.5+.5*sin(i*3.73))
			var x:=9.+13.*sin(i*9.1)
			var lamp:Color=inks[i%4]
			var tint:Color=inks[(i+1)%4]
			var roof:=Vector3(x,h,z)
			m.box(Vector3(x,(h-95.)*.5,z),Vector3(w,h+95.,36.),tint,2)
			m.box(roof,Vector3(w+1.5,2.5,37.5),F.INK)
			m.box(roof+Vector3.UP*1.21,Vector3(w+1.63,.54,37.58),lamp,1)
			for sign_x:float in F.SIDES:
				var edge:=roof+Vector3(sign_x*(w*.5-.32),0,18.12)
				m.box(edge+Vector3.DOWN*36.,Vector3(.93,71.,.59),F.NIGHT)
				if i%3!=1:
					m.box(edge+Vector3.DOWN*31.,Vector3(.37,59.,.81),lamp,1)
			if i%3==0:
				for j in 3:
					var top:=roof+Vector3.UP*(6.+8.*j)
					var size:=Vector3(w-4.-4.*j,8.,31.-6.*j)
					m.box(top,size,tint,2)
					m.box(top+Vector3.UP*3.82,Vector3(size.x+.39,.61,size.z+.48),lamp,1)
				for j in range(-1,2):
					var high:=19.-absf(j)*10.
					var p:=roof+Vector3(3.*j,26.+high*.5,0.)
					m.box(p,Vector3(.59,high,.59),F.ALLOY)
					m.box(p+Vector3.UP*high*.5,Vector3(.96,2.,.96),F.RED,1)
			elif i%3==1:
				for j in 4:
					m.box(roof+Vector3.DOWN*(3.6+3.2*j),Vector3(w+.45,.61,36.52),lamp,1)
			# A second row of towers sets the skyline across the river.
			var high:=89.+54.*cos(i*2.25)
			m.box(Vector3(68.,high*.5-24.,z),Vector3(39.,high+48.,39.),Color("5456bf"),2)
			m.box(Vector3(68.,high,z),Vector3(39.3,1.,39.3),tint,1)
		f.add("waterfront%d"%block,m,waterfront)
	_marquees()

func _marquees() -> void:
	var m:=G.new()
	m.box(Vector3.ZERO,Vector3(28.7,28.7,1.64),F.INK)
	m.quad(Vector3(-14,-14,1),Vector3(14,-14,1),Vector3(14,14,1),Vector3(-14,14,1),F.WHITE,3)
	for j in 3:
		for side:float in F.SIDES:
			m.box(Vector3(side*(9.+j*1.6),-22.,0.),Vector3(.55,16.,.52),F.PINK if j==0 else F.BLUE,1)
	f.add(&"sun_dial",m,waterfront)
	m=G.new()
	m.box(Vector3.ZERO,Vector3(15.,34.,2.),F.NIGHT)
	for side:float in F.SIDES:
		m.box(Vector3(side*7.22,0,1.1),Vector3(.32,34.,.36),F.PINK,1)
		m.box(Vector3(0,side*16.76,1.1),Vector3(14.5,.36,.36),F.PINK,1)
	# Bent neon tube strokes for 雨城. Both signs face the oncoming craft.
	var rain:=[[-6,6,6,6],[-5,-6,-5,3,5,3,5,-6,3.5,-5.5],[0,6,0,-5.9],
		[-3.8,1.2,-1.5,.4],[1.3,1.2,3.6,.4],[-3.8,-2.1,-1.5,-2.9],[1.3,-2.1,3.6,-2.9]]
	var city:=[[-6,2,-2.5,2],[-4.25,5,-4.25,-3.6],[-6,-4.3,-2.8,-3],
		[-2.8,-6,-1.5,-1,-1.5,3.4,6,3.4],[-1.5,.5,.9,.5,.4,-3,-.9,-2.8],
		[2.1,6,2.55,-.6,4.25,-5.,5.6,-5.7,6.1,-3.5],[5.7,1,.6,-6.],[4.,6.,5.44,4.65]]
	for glyph in 2:
		for stroke:Array in (rain if glyph==0 else city):
			var y:=7.65-15.3*glyph
			for k in range(2,stroke.size(),2):
				var start:=Vector3(stroke[k-2],stroke[k-1]+y,1.46)
				var end:=Vector3(stroke[k],stroke[k+1]+y,1.46)
				m.beam(start,end,.68,F.WHITE if glyph==0 else F.BRASS,1)
	f.add(&"rain_sign",m,waterfront)

func _animate(a) -> void:
	waterfront.set_shader_parameter("tide",Vector4(a.clock,a.n.muffle,a.hero,a.tune.x))
	medusa.set_shader_parameter("clock",a.clock)
	medusa.set_shader_parameter("charged",a.hero)
	current.set_shader_parameter("clock",a.clock)
	current.set_shader_parameter("submerge",a.n.muffle)
	current.set_shader_parameter("charged",a.hero)
	a.space.tick(a)

func _bell(a,pose:Transform3D,j:int,r:float) -> void:
	var col:Vector3=HUES[j%HUES.size()]
	var v:=pose.rotated_local(Vector3.BACK,.28*sin(j*1.7+a.clock*.53)).scaled_local(Vector3.ONE*r)
	a.place(&"medusa",v,Vector4(col.x,col.y,col.z,j*1.57))

func advance(a) -> void:
	_animate(a)
	var s:float=a.u
	for j in range(maxi(FIRST,floori((s-219.)/WATER)),mini(LAST,ceili((s+975.)/WATER))):
		a.place("wake%d"%j,Transform3D.IDENTITY)
	for j in range(maxi(0,floori((s-340.)/215.)),mini(47,ceili((s+1200.)/215.))):
		var at:=215.*j+84.
		for side:float in F.SIDES:
			var p:Transform3D=a._anchor(at)
			p=p.translated_local(Vector3(side*(72.+11.*cos(j*1.79)),16.*sin(j*4.31+side),0))
			if side<0.: p=p.rotated_local(Vector3.UP,PI)
			var block:=posmod(j+int(side),3)
			var bank:float=.058*sin(j*2.6)*a.n.muffle
			a.place("waterfront%d"%block,p.rotated_local(Vector3.BACK,bank),Vector4(j*2.41+side,0.,0.,0.))
		if j%2==1:
			var side:=1. if j%4==1 else -1.
			var sign_at:Transform3D=a._anchor(at)
			sign_at=sign_at.translated_local(Vector3(43.*side,14.+6.*sin(j*2.1),0.))
			sign_at=sign_at.rotated_local(Vector3.UP,-side*.44).rotated_local(Vector3.BACK,.081*sin(j*1.4))
			a.place(&"rain_sign" if j%6==1 else &"sun_dial",sign_at)
	for j in range(maxi(6,floori((s-171.)/169.)),mini(40,ceili((s+535.)/169.))):
		var at:=169.*j+23.
		var side:=1. if j%2 else -1.
		var x:float=side*(19.+sin(a.clock*.57+j)*4.2)
		var y:float=18.6+3.71*sin(a.clock*.89+j*7.)
		if j in [9,14,20,27,33,38]:
			x*=.29
			y+=9.
		_bell(a,a.pose(at,x,y),j,1.12 if j%3==0 else .83)
		if j%2==0:
			for k in 3:
				var p:Transform3D=a.pose(at-38.-k*15.,-x*.87+k*3.,13.+k*4.+1.3*sin(a.clock+k))
				_bell(a,p,j+k+1,.34+k*.082)
		if j%3!=0:
			var school:Transform3D=a.pose(at+72.,sin(a.clock*.56+j*9.)*11.,10.+4.*sin(a.clock*.34+j))
			var color:=Vector4(.14,1.,1.46,j) if j%2 else Vector4(1.6,.54,.073,j)
			a.place(&"shoal",school.rotated_local(Vector3.UP,0. if j%2 else PI),color)
	if s>790. and s<6830.:
		for j in range(floori(s/68.),ceili((s+163.)/68.)):
			var pos:Transform3D=a.pose(j*68.,0.,.66*sin(a.clock+j))
			a.place(&"spume",pos,Vector4(.45,.97,1.2,j))
	if a.hero>.28 and s-a.n.strike>=0.:
		var mark:float=a.n.strike+151.
		var power:float=smoothstep(.26,.62,a.hero)*smoothstep(12.,68.,mark-s)
		var dest:Vector3=a.pose(mark,0.,10.).origin
		for side:float in F.SIDES:
			var start:Vector3=a.pose(mark+14.*side,side*35.,56.).origin
			var spark:Vector3=a.pose(mark,side*13.,2.).origin
			a.space.ray(a,start,spark,Vector4(.064,.88,1.61,power),.87)
			a.space.ray(a,start.lerp(spark,.41),dest,Vector4(.085,.37,1.68,power),.57)
			a._fire(spark,(1.-a.hero)/.58,9.,1.)
	if s>5470. and s<7480.:
		for j in 3:
			var h:=float(j)*64.+6650.
			for dir:float in F.SIDES:
				var src:Vector3=a.pose(h+40.,dir*91.,163.).origin
				var dst:Vector3=a.pose(h,dir*26.,4.).origin
				var w:float=pow(maxf(0.,cos(a.clock*5.31+j*2.41+dir*.67)),4.)
				if w>.07: a.space.ray(a,src,dst,Vector4(.17,.82,1.54,w),2.71)

func hint(a,s:float) -> void:
	var local:float=s-a.g.story.offset
	var t:=Track.Night.vista(a.race,local)
	if t<=0.: return
	_animate(a)
	for j in range(ceili((s-43.)/187.),ceili((s+495.)/187.)):
		var d:=j*187.
		var k:=t*(1.-smoothstep(334.,486.,d-s))
		var side:=1. if j%2 else -1.
		var p:Transform3D=a.g.road.course.frame(d,side*40.)
		var y:float=14.+9.*cos(a.clock*.7+j)-58.*(1.-k)
		_bell(a,p.translated_local(Vector3.UP*y),j,1.54)
		if j%3==0:
			var dst:=p.translated_local(Vector3.UP*-3.).origin
			var fire:float=pow(maxf(0.,cos(a.clock*3.33+j*5.67)),7.)*k
			if fire>.05: a.space.ray(a,dst+Vector3(side*77.,239.,31.),dst,Vector4(.12,.89,1.74,fire),3.)
