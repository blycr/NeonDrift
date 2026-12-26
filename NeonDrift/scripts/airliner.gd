extends "res://scripts/geometry.gd"
## Cross sections are in metres along +X. Positive Z is the visible flank.
## Only the skin is smoothed. The edges of the plates keep their own normals.
const PORCELAIN:=Color("dae3f8")
const ALLOY:=Color("8192b4")
const KEEL:=Color("182644")
const SEAL:=Color("080f24")
const GLASS:=Color("155084")
const ICE:=Color("36efff")
const ROSE:=Color("ff2077")
const COPPER:=Color("ff9851")
const VIOLET:=Color("863cff")

func _smooth(a:Vector3,b:Vector3,c:Vector3,d:Vector3,na:Vector3,nb:Vector3,nc:Vector3,nd:Vector3,tint:Color,kind:=0) -> void:
	quad(a,b,c,d,tint,kind)
	normals[-6]=na
	normals[-5]=nb
	normals[-4]=nc
	normals[-3]=na
	normals[-2]=nc
	normals[-1]=nd

# Smooth oval sections taper to a downward pointing prow. The shoulders
# climb at the nose so that the glazing reads even from below the deck.
func _section(t:float,a:float) -> Vector3:
	var x:=-30.+64.*t
	var breadth:=sqrt(maxf(.0001,1.-pow(2.*t-1.,2.)))
	var width:=breadth*(12.9-4.9*t)
	var h:=breadth*(7.55-3.2*t)
	return Vector3(x,1.-2.36*t*t+h*sin(a),width*cos(a))

func _body(t:float,a:float,raise:float) -> Vector3:
	var p:=_section(t,a)
	var normal:=(_section(t+.001,a)-p).cross(_section(t,a+.002)-p).normalized()
	return p+normal*raise

# One backed panel with a rolled lip. Use centered differences on the
# analytic shell so a plating seam never produces a shading seam.
func _panel(lo:float,hi:float,start:float,end:float,lift:float,tint:Color,kind:int,steps:int,bands:int) -> void:
	var prev:=PackedVector3Array()
	var last:=PackedVector3Array()
	for i in steps+1:
		var t:=lerpf(lo,hi,i/float(steps))
		var row:=PackedVector3Array()
		var ns:=PackedVector3Array()
		for j in bands+1:
			var a:=lerpf(start,end,j/float(bands))
			var p:=_body(t,a,lift)
			var n:=(_section(t+.0002,a)-_section(t-.0002,a)).cross(_section(t,a+.001)-_section(t,a-.001)).normalized()
			row.append(p)
			ns.append(n)
			if i and j: _smooth(prev[j-1],row[j-1],p,prev[j],last[j-1],ns[j-1],n,last[j],tint,kind)
			if lift<=0.: continue
			if i and j in [0,bands]:
				quad(prev[j],p,p-n*(lift+.07),prev[j]-last[j]*(lift+.07),ALLOY)
			if j and i in [0,steps]:
				quad(row[j-1],p,p-n*(lift+.07),row[j-1]-ns[j-1]*(lift+.07),ALLOY)
		prev=row
		last=ns

func _fuselage() -> void:
	_panel(.0001,.9999,0.,TAU,0.,SEAL,0,46,40)
	for t:float in [.0001,.9999]:
		var pole:=Vector3(-30. if t<.5 else 34.,1.-2.36*t*t,0.)
		for i in 40:
			triangle(pole,_section(t,i*TAU/40.),_section(t,(i+1)*TAU/40.),KEEL)
	var joints:=[.002,.116,.23,.465,.66,.865,.967,.999]
	for j in joints.size()-1:
		var t:float=joints[j]+.0017
		var end:float=joints[j+1]-.0017
		var steps:=maxi(4,ceili((end-t)*54.))
		var coat:=PORCELAIN if j not in [0,1] else ALLOY
		_panel(t,end,.53,PI-.53,.21,coat,0,steps,15)
		_panel(t,end,PI+.24,TAU-.24,.18,KEEL if j<4 else ALLOY,0,steps,16)
		for a:float in [0.,PI]:
			var side:=1. if a==0. else -1.
			_panel(t,end,a-.19*side,a+.01*side,.27,coat,0,steps,3)
			_panel(t,end,a+.052*side,a+.46*side,.094,GLASS,2,steps,6)
			_panel(t,end,a+.47*side,a+.5*side,.13,ALLOY,0,steps,1)
			if j>1:
				_panel(t,end,a+.006*side,a+.042*side,.31,ICE if j!=3 else ROSE,1,steps,1)
	# Split dorsal fairing and recessed guide lights.
	for side:float in [-1.,1.]:
		var keel:=1.5*PI+side*.54
		for i in 3:
			var a:=.25+.182*i
			_panel(a,a+.162,keel-.047,keel+.047,.23,ICE if i else ROSE,1,10,2)
		for i in 5:
			var t:=.153+i*.061
			var p:=_body(t,PI*.5-side*.25,.22)
			var tip:=p+Vector3(-3.4,1.32,side*.53)
			var sill:=p+Vector3(1.8,.51,0.)
			var lip:=Vector3(0.,.07,side*1.82)
			quad(tip,tip+lip,sill+lip,sill,ALLOY)
			quad(tip,tip+lip,p+lip,p,SEAL)
			triangle(p,tip,sill,KEEL)
			triangle(p+lip,tip+lip,sill+lip,KEEL)
			beam(tip,tip+lip,.108,ICE)
		for i in 8:
			var t:=.49+i*.025
			var a:=PI*.5-side*(.62 if i<5 else .58)
			beam(_body(t,a,.24),_body(t+.012,a+side*.24,.28),.19,KEEL,0)
	# A thin copper ID band and a flush optical sensor at the nose.
	_panel(.664,.675,.54,PI-.54,.24,COPPER,0,2,24)
	_panel(.948,.965,PI+.67,TAU-.67,.22,ICE,1,2,14)

func _wing_point(t:float,u:float,side:float,top:float) -> Vector3:
	var span:=7.1+t*18.4
	var leading:=lerpf(16.,-31.,pow(t,1.36))
	var chord:=39.*(1.-pow(t,1.65))+.62
	var camber:=(1.-t)*sin(PI*u)*2.51
	var height:=1.22+5.6*pow(t,3.)-.92*u+camber*.35
	return Vector3(leading-u*chord,height+top*(.19+camber*.63),side*span)

func _wings(side:float) -> void:
	var bands:=[0.,.08,.19,.38,.61,.79,.87,.94,1.]
	for i in 23:
		var t:=i/23.
		var v:=(i+1)/23.
		for j in bands.size()-1:
			var u:float=bands[j]
			var w:float=bands[j+1]
			for sign_y:float in [-1.,1.]:
				var tint:=PORCELAIN if sign_y>0. else ALLOY
				if j in [1,5,6] or i in [13,20]: tint=KEEL
				if j==2 and i>14: tint=COPPER
				quad(_wing_point(t,u,side,sign_y),_wing_point(v,u,side,sign_y),
					_wing_point(v,w,side,sign_y),_wing_point(t,w,side,sign_y),tint)
			if i==22:
				quad(_wing_point(v,u,side,1.),_wing_point(v,w,side,1.),_wing_point(v,w,side,-1.),_wing_point(v,u,side,-1.),ROSE,1)
		for u:float in [0.,1.]:
			quad(_wing_point(t,u,side,1.),_wing_point(v,u,side,1.),_wing_point(v,u,side,-1.),_wing_point(t,u,side,-1.),ICE if u==0. else ROSE,1)

# Lathe the nacelle around its thrust axis. Separate axial steps provide
# a recessed turbine throat, a rolled intake lip and an annular nozzle.
func _engine(side:float) -> void:
	var center:=Vector3(0.,-.48,side*13.45)
	var profile:=[Vector2(8.,.3),Vector2(10.,2.49),Vector2(10.66,2.86),Vector2(10.77,3.19),
		Vector2(10.1,3.67),Vector2(6.,4.03),Vector2(5.74,3.82),Vector2(5.21,3.82),
		Vector2(4.94,4.04),Vector2(-5.65,4.37),Vector2(-6.,4.21),Vector2(-7.2,4.12),
		Vector2(-7.55,4.42),Vector2(-17.,4.29),Vector2(-17.4,4.),Vector2(-19.,3.86),
		Vector2(-19.42,4.1),Vector2(-24.5,3.93),Vector2(-25.52,3.4),Vector2(-25.61,3.05),
		Vector2(-24.3,2.78),Vector2(-22.92,2.46),Vector2(-22.4,.14)]
	for i in 48:
		var a:=i*TAU/48.
		var b:=(i+1)*TAU/48.
		var u:=Vector3(0.,sin(a),cos(a))
		var v:=Vector3(0.,sin(b),cos(b))
		for j in profile.size()-1:
			var p:Vector2=profile[j]
			var q:Vector2=profile[j+1]
			var tint:=ALLOY
			var kind:=0
			if j in [0,5,7,9,11,14,19]: tint=SEAL
			if j in [4,8,12]: tint=PORCELAIN if i<25 else KEEL
			if j==13: tint=COPPER
			if j in [1,6,10,18,20,21]:
				kind=1
				tint=ICE if j in [1,6,20] else ROSE
			if j in [8,12,16,17] and i%6==0: tint=KEEL
			var f:=center+Vector3.RIGHT*p.x
			var g:=center+Vector3.RIGHT*q.x
			var slope:=Vector3.RIGHT*(q.y-p.y)
			var nu:=(slope+u*(p.x-q.x)).normalized()
			var nv:=(slope+v*(p.x-q.x)).normalized()
			_smooth(f+u*p.y,f+v*p.y,g+v*q.y,g+u*q.y,nu,nv,nv,nu,tint,kind)
		if i%2==0:
			# Twisted rotor vanes in the intake.
			var hub:=center+Vector3.RIGHT*8.74
			quad(hub+u*.49,hub+v*.49,hub+v*2.61,hub+u*2.41+Vector3.RIGHT*.62,ALLOY)
		var lip:=center-Vector3.RIGHT*24.5
		for j in 5:
			var t:=j*.2
			var w:=t+.2
			var p:=lip-Vector3.RIGHT*21.*t
			var q:=lip-Vector3.RIGHT*21.*w
			var r1:=2.68*(1.-t)*(.87+.12*cos(t*12.))
			var r2:=2.68*(1.-w)*(.87+.12*cos(w*12.))
			var x:=i/48.
			var y:=(i+1)/48.
			triangle(p+u*r1,p+v*r1,q+v*r2,ICE,3,Vector2(x,t),Vector2(y,t),Vector2(y,w))
			if j<4: triangle(p+u*r1,q+v*r2,q+u*r2,ICE,3,Vector2(x,t),Vector2(y,w),Vector2(x,w))
	for j in 6:
		var a:=center+Vector3(-16.+1.48*j,-1.,side*4.18)
		var b:=a+Vector3(.84,2.21,0.)
		beam(a,b,.87,SEAL,0,.46)
		beam(a+Vector3(0.,.15,side*.29),b+Vector3(0.,-.17,side*.29),.3,ICE)
	var spine:=center+Vector3(-22.,2.78,0.)
	var peak:=spine+Vector3(-6.,7.3,-side*1.6)
	var heel:=spine+Vector3(13.,.47,0.)
	for h:float in [-.48,.48]:
		var edge:=Vector3.BACK*h
		triangle(spine+edge,heel+edge,peak+edge,ALLOY if h*side<0. else KEEL)
		beam(heel+edge,peak+edge,.183,ROSE)
	quad(spine-Vector3.BACK*.48,spine+Vector3.BACK*.48,peak+Vector3.BACK*.48,peak-Vector3.BACK*.48,ALLOY)
	quad(heel-Vector3.BACK*.48,heel+Vector3.BACK*.48,peak+Vector3.BACK*.48,peak-Vector3.BACK*.48,PORCELAIN)

func build(finish:Material) -> ArrayMesh:
	_fuselage()
	for side:float in [-1.,1.]:
		_wings(side)
		_engine(side)
	return mesh(finish)
