extends RefCounted
const Track = preload("res://scripts/track.gd")
const Geo = preload("res://scripts/geometry.gd")
const CYAN := Color("15ebff")
const ICE := Color("9efaff")
const PINK := Color("ff116b")
const VIOLET := Color("854bff")
const DARK := Color("21163f")
const METAL := Color("544475")
var paint := Geo.paint(preload("res://shaders/structure.gdshader"))
var glass := Geo.paint(preload("res://shaders/veil.gdshader"))
var open: ArrayMesh
var tunnel: ArrayMesh
var ribs: ArrayMesh
var bridge: ArrayMesh
var portal: ArrayMesh
var monuments: Array[ArrayMesh] = []

func _init() -> void:
	paint.set_shader_parameter("surface_map",preload("res://assets/fleet/binder.png"))
	var mesh := Geo.new()
	_rails(mesh,true)
	open = mesh.mesh(paint)
	mesh = Geo.new()
	_rails(mesh,false)
	var halo := Geo.new()
	_bore(mesh,halo)
	tunnel = mesh.mesh(paint)
	ribs = halo.mesh(glass)
	mesh = Geo.new()
	_rails(mesh,false)
	_viaduct(mesh)
	bridge = mesh.mesh(paint)
	portal = _portal()
	for i in 4:
		monuments.append(_beacon(i))

# Split every longitudinal beam at the same 2.5 m knots as the deck.
func _strip(mesh: Geo, a: Vector2, b: Vector2, tint: Color, kind: int) -> void:
	for i in 20:
		var z := 25.-2.5*i
		mesh.quad(Vector3(a.x,a.y,z),Vector3(b.x,b.y,z),
			Vector3(b.x,b.y,z-2.5),Vector3(a.x,a.y,z-2.5),tint,kind)

const STEEL := Color("8285a4")
const CAST := Color("726f68")
const COAT := Color("393054")

func _stud(m:Geo,p:Vector3,axis:Vector3,r:=.056) -> void:
	var u:Vector3=axis.cross(Vector3.UP if absf(axis.y)<.8 else Vector3.RIGHT).normalized()
	var v:=axis.cross(u)
	var top:=p+axis*r*.68
	for i in 6:
		var a:=r*(u*cos(i*TAU/6.)+v*sin(i*TAU/6.))
		var b:=r*(u*cos((i+1)*TAU/6.)+v*sin((i+1)*TAU/6.))
		m.quad(p+a,p+b,top+b*.84,top+a*.84,METAL)
		m.triangle(top,top+a*.84,top+b*.84,STEEL)

func _shoe(m:Geo,x:float,z:float,side:float,w:float) -> void:
	m.casing(Vector3(x+side*.23,.07,z),Vector3(.54,.52,w),CAST)
	m.box(Vector3(x+side*.21,.31,z),Vector3(.68,.093,w+.08),STEEL)
	m.box(Vector3(x+side*.12,.398,z),Vector3(.53,.078,w*.79),COAT)
	m.box(Vector3(x-side*.065,.094,z),Vector3(.036,.115,w*.77),DARK)
	for end:float in [-1.,1.]:
		_stud(m,Vector3(x-.082*side,.094,z+w*.267*end),Vector3.LEFT*side,.039)

func _rails(mesh: Geo, lamps: bool) -> void:
	for side: float in [-1.,1.]:
		var x := side*Track.HALF
		_strip(mesh,Vector2(x,-.51),Vector2(x,.22),DARK,0)
		# Layered extrusion with a dark rubber gasket around the diffuser.
		for y:float in [.181,.631,.747]:
			var h:=.091 if y<.7 else .052
			_strip(mesh,Vector2(x+side*.016,y-h),Vector2(x+side*.016,y+h),COAT,0)
			_strip(mesh,Vector2(x+side*.016,y+h),Vector2(x+side*.35,y+h),STEEL,0)
			_strip(mesh,Vector2(x+side*.35,y-h),Vector2(x+side*.016,y-h),DARK,0)
			_strip(mesh,Vector2(x-side*.025,y+h),Vector2(x-side*.025,y+h-.022),METAL,0)
		_strip(mesh,Vector2(x,.13),Vector2(x,.23),PINK,1)
		_strip(mesh,Vector2(x,.59),Vector2(x,.67),PINK,1)
		_strip(mesh,Vector2(x,.72),Vector2(x,.774),Color("ff74ac"),1)
		for j in 10:
			var z := j*5.-22.5
			_shoe(mesh,x,z,side,.62)
			mesh.box(Vector3(x+.136*side,.81,z),Vector3(.55,.061,.33),STEEL)
			mesh.box(Vector3(x-.131*side,.595,z),Vector3(.105,.493,.315),COAT)
			_stud(mesh,Vector3(x-side*.182,.757,z),Vector3.LEFT*side,.046)
			mesh.box(Vector3(x,.4,z),Vector3(.31,.87,.24),DARK)
			mesh.box(Vector3(x-side*.16,.41,z),Vector3(.044,.45,.21),CYAN,1)
		if lamps:
			for z: float in [-12.5,12.5]:
				var a := Vector3(x,.27,z)
				var b := Vector3(x+side*1.48,4.9,z-.7)
				_shoe(mesh,x,z,side,1.18)
				mesh.beam(a,b,.48,DARK,0,.66)
				for j in 4:
					var u:=a.lerp(b,.06+j*.283)
					mesh.beam(u,u+(b-a)*.035,.613,STEEL,0,.786)
					_stud(mesh,u+Vector3.BACK*.401+Vector3(-side*.101,.051,0),Vector3.BACK)
				var inner:=Vector3(-side*.224,.057,.12)
				mesh.beam(a+inner,b+inner,.163,METAL,0,.28)
				mesh.beam(a+inner*1.38,b+inner*1.38,.085,ICE,1,.146)
				mesh.beam(a+Vector3.BACK*.345,b+Vector3.BACK*.345,.257,COAT,0,.083)
				mesh.beam(a+Vector3.BACK*.396,b+Vector3.BACK*.396,.063,ICE,1,.034)
				mesh.box(b+Vector3.UP*.045,Vector3(.66,.197,.89),STEEL)
				mesh.box(b-Vector3(.19*side,.101,.02),Vector3(.62,.089,.68),ICE,1)
				mesh.beam(a+Vector3(0,0,.345),b+Vector3(0,0,.345),.118,CYAN)
				mesh.beam(a+Vector3(-side*.24,0,0),b+Vector3(-side*.24,0,0),.057,CYAN)
				mesh.beam(b,b+(b-a)*.057,.46,CYAN,1,.68)
				for k in 3:
					var start := a.lerp(b,.12+k*.11)+Vector3(side*.21,0,.363)
					mesh.beam(start,start+Vector3(side*.085,.258,-.04),.067,PINK)

func _portal() -> ArrayMesh:
	var m := Geo.new()
	for side: float in [-1.,1.]:
		var points := [Vector3(side*(Track.HALF+.5),-.45,0),Vector3(side*(Track.HALF+.5),4.9,0),
			Vector3(side*(Track.HALF-2.95),8.95,0),Vector3(0,8.95,0)]
		for j in 3:
			var a: Vector3 = points[j]
			var b: Vector3 = points[j+1]
			var inward := (b-a).normalized().cross(Vector3.BACK)*-side
			for slot in 6:
				var vent := a.lerp(b,.22+slot*.047)+Vector3.BACK*.64
				m.beam(vent-inward*.29,vent+inward*.29,.112,DARK,0,.072)
			m.beam(a,b,.92,METAL,0,1.25)
			for p:Vector3 in [a.lerp(b,.07),a.lerp(b,.52),a.lerp(b,.93)]:
				m.beam(p,p+(b-a).normalized()*.153,1.081,STEEL,0,1.365)
				for h:float in [-1.,1.]:
					_stud(m,p+inward*h*.447+Vector3.BACK*.687,Vector3.BACK,.058)
			for lip:float in [-1.,1.]:
				var channel:=inward*lip*.317+Vector3.BACK*.769
				m.beam(a+channel,b+channel,.213,METAL,0,.096)
				m.beam(a+channel+Vector3.BACK*.078,b+channel+Vector3.BACK*.078,.048,ICE if lip>0. else PINK,1,.044)
			m.beam(a+Vector3.BACK*.67,b+Vector3.BACK*.67,.77,DARK,0,.16)
			for k in [-1.,1.]:
				var p: Vector3 = inward*k*.31+Vector3.BACK*.79
				m.beam(a+p,b+p,.105,CYAN if k>0. else PINK)
			for i in 7:
				var c := a.lerp(b,(i+.5)/7.)+Vector3.BACK*.77
				m.beam(c-inward*.112,c+inward*.112,.055,ICE)
		m.box(Vector3(6.3*side,8.65,.82),Vector3(2.4,1.43,.26),DARK)
		for j in 3:
			var p := Vector3(side*(5.68+j*.61),8.64,.99)
			for d in [-1.,1.]:
				m.beam(p+Vector3(-side*.22,0,0),p+Vector3(side*.18,d*.44,0),.111,CYAN if j<2 else PINK)
	m.box(Vector3(0,8.66,.88),Vector3(7.78,2.15,.34),DARK)
	for side: float in [-1.,1.]:
		m.beam(Vector3(-3.87,8.66+side*1.05,1.09),Vector3(3.87,8.66+side*1.05,1.09),.074,PINK)
		for i in 4:
			var p := Vector3(side*(1.79+.49*i),8.66,1.1)
			m.beam(p-Vector3(side*.18,.43,0),p+Vector3(side*.18,.43,0),.182,CYAN if i<3 else PINK)
		for y in [-1.,1.]:
			m.beam(Vector3(side*1.25,8.66,1.13),Vector3(0,8.66+y*.79,1.13),.105,ICE)
	m.box(Vector3(0,8.66,1.14),Vector3(.55,.55,.093),PINK,1,Basis(Vector3.BACK,PI*.25))
	return m.mesh(paint)

func _bore(m: Geo, light: Geo) -> void:
	for side: float in [-1.,1.]:
		var ring := [Vector2(Track.HALF+1.16,-.4),Vector2(Track.HALF+1.16,5.06),Vector2(Track.HALF-2.37,8.74),
			Vector2(5.91,9.28),Vector2(0.,9.28)]
		for j in 4:
			var a: Vector2 = ring[j]*Vector2(side,1.)
			var b: Vector2 = ring[j+1]*Vector2(side,1.)
			_strip(m,a,b,DARK,2)
			var seam := a.lerp(b,.29)
			_strip(m,seam,seam.lerp(b,.023),STEEL,0)
			var inward := (b-a).normalized().orthogonal()*-side
			for k in 8:
				var z := 24.1-k*6.25
				var shift := Vector3(inward.x,inward.y,0.)
				var p := Vector3(a.x,a.y,z)
				var q := Vector3(b.x,b.y,z)
				var tint := CYAN if k%3 != 0 else PINK
				m.beam(p+shift*.17,q+shift*.17,.38,METAL,0,.65)
				m.beam(p+shift*.13+Vector3.BACK*.338,q+shift*.13+Vector3.BACK*.338,.308,COAT,0,.081)
				m.beam(p+shift*.144+Vector3.BACK*.39,q+shift*.144+Vector3.BACK*.39,.088,tint,1,.039)
				m.beam(p+shift*.322,q+shift*.322,.138,STEEL,0,.414)
				var dir:Vector3=(q-p).normalized()
				m.beam(p+shift*.175,p+shift*.175+dir*.281,.531,STEEL,0,.83)
				_stud(m,p+shift*.204+dir*.133+Vector3.BACK*.418,Vector3.BACK,.069)
				if j==0:
					_shoe(m,p.x,z,side,1.19)
				m.beam(p+shift*.374,q+shift*.374,.06,tint,1,.24)
				m.beam(p+shift*.17+Vector3.BACK*.334,q+shift*.17+Vector3.BACK*.334,.116,tint)
				light.quad(p+shift*.4,q+shift*.4,q+shift*.92,p+shift*.92,tint)
			if j == 1:
				for i in 20:
					var z := 23.75-i*2.5
					var p := Vector3((Track.HALF-.11)*side,6.,z)
					m.beam(p,p+Vector3(-side,1.,-.62),.125,ICE if i%4 else PINK)

func _stay(m:Geo,a:Vector3,b:Vector3,ink:Color) -> void:
	var axis:=(b-a).normalized()
	var normal:=axis.cross(Vector3.RIGHT).normalized()
	for i in 8:
		var u:=normal.rotated(axis,i*PI/4.)
		var v:=normal.rotated(axis,(i+1)*PI/4.)
		m.quad(a+u*.129,a+v*.129,b+v*.129,b+u*.129,METAL)
		for end in [a,b]:
			var d:=axis if end==a else -axis
			var p:Vector3=end+d*1.08
			m.quad(end+u*.23,end+v*.23,p+v*.23,p+u*.23,STEEL)
			m.quad(p+u*.23,p+v*.23,p+v*.13+d*.16,p+u*.13+d*.16,ink,1)

func _viaduct(m: Geo) -> void:
	for side: float in [-1.,1.]:
		var x := side*(Track.HALF+.95)
		_strip(m,Vector2(x,-.1),Vector2(x,-48.),DARK,3)
		_strip(m,Vector2(x,3.96),Vector2(x,4.31),METAL,0)
		_strip(m,Vector2(x-side*.03,4.19),Vector2(x-side*.03,4.32),CYAN,1)
		_strip(m,Vector2(x-side*.03,3.92),Vector2(x-side*.03,3.99),ICE,1)
		for i in 8:
			var z := 25.-i*6.25
			var a := Vector3(x,4.07 if i%2 else .07,z)
			var b := Vector3(x,.07 if i%2 else 4.07,z-6.25)
			m.beam(a,b,.33,METAL,0)
			m.beam(a-Vector3.RIGHT*side*.19,b-Vector3.RIGHT*side*.19,.195,PINK)
		var foot := Vector3(side*(Track.HALF+1.9),-12.,0)
		var tower := Vector3(side*(Track.HALF+1.9),14.,0)
		m.casing((foot+tower)*.5,Vector3(1.14,26.,1.46),METAL)
		m.box(Vector3(side*(Track.HALF+1.9),1.29,0),Vector3(1.62,4.61,1.94),CAST)
		for h in [3.5,5.2,9.6,11.3,13.7]:
			m.box(Vector3(side*(Track.HALF+1.9),h,0),Vector3(1.355,.226,1.614),STEEL)
			for flange:float in [-1.,1.]:
				_stud(m,Vector3((Track.HALF+1.9)*side+.38*flange,h,.804),Vector3.BACK,.081)
		for flange:float in [-1.,1.]:
			m.beam(foot+Vector3(flange*.44,0,.69),tower+Vector3(flange*.44,0,.69),.164,METAL,0,.227)
		for j in 4:
			m.box(tower-Vector3.UP*(j*.68)-Vector3.FORWARD*.24,Vector3(1.24,.315,1.25),COAT)
		m.beam(foot+Vector3.BACK*.76,tower+Vector3.BACK*.76,.261,CYAN)
		m.casing(tower+Vector3.UP*.38,Vector3(1.47,.45,1.79),STEEL)
		m.beam(tower,tower+Vector3.UP*.16,1.28,PINK,1,1.51)
		for sign_z in [-1.,1.]:
			for j in 4:
				_stay(m,tower-Vector3.UP*j*.68,Vector3(x,4.16,sign_z*(23.-4.5*j)),ICE if j%2 else VIOLET)
		# Below-deck pylons give the distant sea a second, faster parallax.
		for j in 3:
			var base := Vector3(side*(24.+j*23.),-4.-j*4.,(j-1.)*side*15.)
			var tint := CYAN if j!=1 else VIOLET
			var r := 1.65+j*.84
			m.box(base-Vector3.UP*32.,Vector3(r*1.52,64.,r*1.52),DARK)
			for edge in [-1.,1.]:
				var lip := base+Vector3(-side*r*.77,0.,edge*r*.77)
				m.beam(lip,lip-Vector3.UP*53.,.16,tint)
			for k in 12:
				var a := k*TAU/12.
				var b := (k+1)*TAU/12.
				var p := base+Vector3(cos(a),0,sin(a))*r*1.24
				var q := base+Vector3(cos(b),0,sin(b))*r*1.24
				m.beam(p,q,.176,tint)
				m.beam(p-Vector3.UP*.72,q-Vector3.UP*.72,.11,PINK)

func _beacon(variant: int) -> ArrayMesh:
	var m := Geo.new()
	var side := -1. if variant%2 else 1.
	var x := (26.+variant*3.2)*side
	var h := 17.+variant*4.1
	var ink := CYAN if variant==0 or variant==3 else PINK
	m.casing(Vector3(x,(h-22.)*.5,0),Vector3(2.24,h+22.,2.24),DARK)
	for edge: float in [-1.,1.]:
		m.beam(Vector3(x+edge,-20.,1.15),Vector3(x+edge,h,1.15),.155,ink)
		m.beam(Vector3(x-side*1.14,-20.,edge),Vector3(x-side*1.14,h,edge),.09,ink)
	m.beam(Vector3(x,h,0),Vector3(x,h+6.,0),.19,ICE)
	for j in 8:
		m.box(Vector3(x,h-1.-j*.66,1.16),Vector3(1.25,.19,.12),ink,1)
	for j in 2:
		var r := 4.8-j*.55
		for k in 72:
			var a := TAU*k/72.
			var b := TAU*(k+1)/72.
			var p := Vector3(x,h-5.+j*1.35,0)
			m.beam(p+Vector3(r*cos(a),0.,r*sin(a)),p+Vector3(r*cos(b),0.,r*sin(b)),.124,ink if j==0 else ICE)
	return m.mesh(paint)
