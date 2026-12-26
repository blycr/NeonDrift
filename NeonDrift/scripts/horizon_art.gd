extends RefCounted
# Shared machined glass and titanium hardware. One mesh per repeated part.
const G=preload("res://scripts/geometry.gd")
const R=preload("res://scripts/induction.gd")
const INK=Color("1b213e")
const BLUE=Color("526595")
const EDGE=Color("98b9d6")
const FIRE=Color("ff7138")
const MINT=Color("4affda")
const ROSE=Color("ff4789")
const VIOLET=Color("aa82ff")
var metal:=R.material()

# A cambered, bevelled panel swept around the outer rim of a viaduct.
static func vane(g:G,a:Vector3,b:Vector3,w:float,tint:Color) -> void:
	var direction:=(b-a).normalized()
	var right:=direction.cross(Vector3.UP).normalized()
	var up:=right.cross(direction)
	var last:=PackedVector3Array()
	for j in 9:
		var t:=j/8.
		var root:=a.lerp(b,t)+up*(sin(t*PI)*w*.37)
		var chord:=w*(.32+.71*sin(.24+t*2.89))
		var row:=PackedVector3Array()
		for p:Vector2 in [Vector2(-1.,0.),Vector2(-.74,.22),Vector2(.6,.27),Vector2(1.,0.),Vector2(.55,-.21),Vector2(-.83,-.16)]:
			row.append(root+chord*(right*p.x+up*p.y))
		for k in 6:
			var l:=(k+1)%6
			if j==0 or j==8: g.triangle(root,row[k],row[l],BLUE)
			if j>0:
				g.quad(last[k],row[k],row[l],last[l], [EDGE,BLUE,EDGE,INK,BLUE,INK][k])
		if j>0:
			g.beam(last[3],row[3],.09*w,tint)
			g.beam(last[0],row[0],.12*w,INK,0)
		last=row

func leaf() -> Mesh:
	var g:=G.new()
	# Broken outer shoulder, cable duct, insulation and exposed underside truss.
	for i in 5:
		var c:=Vector3(0,0,4.86*i-9.72)
		g.casing(c,Vector3(7.5,.74,4.76),BLUE)
		g.casing(c+Vector3(0,.38,0),Vector3(6.96,.16,4.24),INK)
		for x:float in [-3.35,3.35]:
			g.beam(c+Vector3(x,.49,-2.2),c+Vector3(x,.49,2.2),.14,FIRE)
			g.casing(c+Vector3(x,-.66,0.),Vector3(.65,.76,4.83),EDGE)
		var y:=1.16 if i%2 else 2.3
		g.beam(c+Vector3(-3.,-.45,-2.),c+Vector3(2.,-y,2.),.39,EDGE,0)
		g.beam(c+Vector3(3.,-.45,-2.),c+Vector3(-2.,-y,2.),.39,BLUE,0)
		for k in 3:
			var a:=c+Vector3(-1.85+k*1.85,.48,0)
			g.beam(a-Vector3(.63,0,1.08),a+Vector3(.63,0,1.08),.38,FIRE if i%3==0 else BLUE,1 if i%3==0 else 0)
	vane(g,Vector3(3.1,.23,-12.),Vector3(3.1,2.18,11.7),.86,FIRE)
	return g.mesh(metal)

func bearing(r:float,ink:Color,amount:int,thick:float) -> Mesh:
	var g:=G.new()
	for j in amount:
		var a:=TAU*j/amount
		var b:=TAU*(j+1)/amount
		R.arc(g,Vector3.ZERO,r,a+.018,b-.018,13,thick,ink)
		var mid:=(a+b)*.5
		var axis:=Vector3(cos(mid),sin(mid),0.)
		var tangent:=Vector3(-axis.y,axis.x,0.)
		var hub:=axis*(r+thick*1.48)
		g.casing(hub,Vector3(1.14,3.05,1.18)*thick,INK,Basis(axis,tangent,Vector3.BACK))
		for k in 4:
			var p:=hub+tangent*((k-1.5)*.56*thick)
			g.beam(p+Vector3.BACK*thick*.62,p+Vector3.BACK*thick*.75,.27*thick,ink if k!=3 else EDGE)
	return g.mesh(metal)

func vault() -> Mesh:
	var g:=G.new()
	for side:float in [-1.,1.]:
		for j in 2:
			var offset:=Vector3(side*1.55*j,0,2.2*j)
			vane(g,offset+Vector3(19.*side,-35.,5.),offset+Vector3(11.*side,18.,-9.),1.7,FIRE)
			vane(g,offset+Vector3(14.*side,14.,-10.),offset+Vector3(1.*side,24.,-13.),1.18,BLUE)
		for k in 9:
			var a:=Vector3(side*17.,-12.+3.1*k,-2.)
			g.beam(a,a+Vector3(7.*side,4.,-3.),.38,EDGE,0)
			g.beam(a,a+Vector3(.8*side,1.,-1.),.46,FIRE)
	return g.mesh(metal)

func underside() -> Mesh:
	var g:=G.new()
	for side:float in [-1.,1.]:
		var c:=Vector3(12.68*side,0.,0.)
		g.casing(c+Vector3.UP*.42,Vector3(.64,.91,50.),BLUE)
		for j in 10:
			var p:=c+Vector3(0.,-.11,5.*j-22.5)
			g.beam(p+Vector3.BACK*2.34,p-Vector3.BACK*2.34,.18,ROSE if side<0. else MINT)
			g.casing(p+Vector3(side*.11,.6,0),Vector3(1.22,1.14,1.19),EDGE)
			if j%2==0:
				vane(g,p+Vector3(side*.2,.2,0),p+Vector3(side*5.1,5.,-4.),.86,VIOLET)
	return g.mesh(metal)

func chute(side:float) -> Mesh:
	var g:=G.new()
	var last:=PackedVector3Array()
	for j in 65:
		var u:=j/64.
		var base:=Vector3(side*(6.7+114.*u*u),38.*u*u-.52,296.*u)
		var row:=PackedVector3Array()
		for p in [Vector2(-5.,0.),Vector2(5.,0.),Vector2(4.45,-.93),Vector2(-4.45,-.93)]:
			row.append(base+Vector3(p.x,p.y,0))
		if j>0:
			for k in 4:
				var l:=(k+1)%4
				g.quad(last[k],row[k],row[l],last[l],INK if k==0 else BLUE)
			for k in 2:
				g.beam(last[k],row[k],.21,ROSE if side<0. else MINT)
			if j%3==0:
				var p:=base+Vector3.UP*.07
				for sign_x in [-1.,1.]:
					g.beam(p-Vector3.BACK,p+Vector3(2.5*sign_x,0.,1.4),.12,EDGE)
		last=row
	return g.mesh(metal)

# Vertical barrel city with a recessed observation strip and fluted roof.
func spindle(tint:Color) -> Mesh:
	var g:=G.new()
	var levels:=[Vector2(8.,-97.),Vector2(11.,-57.),Vector2(10.,-45.),Vector2(15.,-39.),Vector2(15.4,-38.),
		Vector2(15.4,-36.),Vector2(12.,-35.),Vector2(12.,-18.),Vector2(17.,-16.),Vector2(17.,-14.8),
		Vector2(13.,-13.),Vector2(13.,-6.),Vector2(17.,-5.4),Vector2(18.,-2.),Vector2(18.,0.),Vector2(13.,1.),Vector2(9.,1.),Vector2(0.,1.)]
	for i in 32:
		var a:=TAU*i/32.
		var b:=TAU*(i+1)/32.
		var n:=Vector3(cos(a),0.,sin(a))
		var m:=Vector3(cos(b),0.,sin(b))
		for j in levels.size()-1:
			var low:Vector2=levels[j]
			var hi:Vector2=levels[j+1]
			var off:=Vector3.UP*low.y
			var top:=Vector3.UP*hi.y
			var trim:=j in [4,8,13] and i%8!=0
			g.quad(n*low.x+off,m*low.x+off,m*hi.x+top,n*hi.x+top,tint if trim else (INK if j in [6,10,15] else (BLUE if j%2==0 else EDGE)),1 if trim else 0)
		if i%2==0:
			g.beam(n*14.-Vector3.UP*38.,n*14.-Vector3.UP*6.,.58,BLUE,0)
			g.beam(n*14.36-Vector3.UP*35.,n*14.36-Vector3.UP*20.,.125,tint)
		for j in 6:
			if (i*7+j*13)%9<4: continue
			var off:=Vector3.UP*(-33.+j*2.5)
			g.beam(n*12.2+off,n.lerp(m,.68)*12.2+off,.4,EDGE if j%3 else tint)
	return g.mesh(metal)
