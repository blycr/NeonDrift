extends RefCounted
const G=preload("res://scripts/geometry.gd")
const TITANIUM=Color("7187a9")
const LIP=Color("a8c6df")
const GASKET=Color("171c35")
const ICE=Color("22ceff")
const INDIGO=Color("7752ff")

static func material() -> ShaderMaterial:
	var mat:=G.paint(preload("res://shaders/induction.gdshader"))
	mat.set_shader_parameter("grain",preload("res://assets/fleet/binder.png"))
	return mat

# Revolve a closed stepped cross-section. UV.x is distance along the arc in metres.
static func arc(g:G,center:Vector3,r:float,a:float,b:float,n:int,w:float,ink:Color) -> void:
	var profile:=[Vector2(-.78,-.7),Vector2(.8,-.7),Vector2(1.,-.5),Vector2(1.,.48),
		Vector2(.79,.7),Vector2(-.25,.7),Vector2(-.37,.58),Vector2(-.37,.53),
		Vector2(-.73,.53),Vector2(-.85,.67),Vector2(-1.,.51),Vector2(-1.,-.49)]
	var surface:=[GASKET,TITANIUM,TITANIUM,LIP,TITANIUM,GASKET,GASKET,ink,LIP,LIP,TITANIUM,GASKET]
	var prev:=PackedVector3Array()
	for i in n+1:
		var angle:=lerpf(a,b,float(i)/n)
		var axis:=Vector3(cos(angle),sin(angle),0.)
		var row:=PackedVector3Array()
		for q:Vector2 in profile:row.append(center+axis*(r+q.x*w)+Vector3.BACK*q.y*w)
		for k in profile.size():
			var l:=(k+1)%profile.size()
			if i==0 or i==n:
				var mid:=center+axis*r
				g.triangle(mid,row[k],row[l],GASKET)
			if i==0:continue
			var u:=(angle-a)*r
			var v:=u-(b-a)*r/n
			var channel:=1 if k==7 else (2 if k==10 else (3 if k==4 else 0))
			g.triangle(prev[k],prev[l],row[l],surface[k],channel,Vector2(v,0),Vector2(v,1),Vector2(u,1))
			g.triangle(prev[k],row[l],row[k],surface[k],channel,Vector2(v,0),Vector2(u,1),Vector2(u,0))
		prev=row

static func rotor(g:G,c:Vector3,r:float,sections:int,wide:float) -> void:
	for j in sections:
		var a:=TAU*j/sections
		var b:=TAU*(j+1)/sections
		var ink:=ICE if j%3!=2 else INDIGO
		arc(g,c,r,a+.009,b-.009,18,wide,ink)
		var radial:=Vector3(cos(a),sin(a),0)
		var tangent:=Vector3(-sin(a),cos(a),0)
		var hub:=c+radial*r
		var basis:=Basis(radial,tangent,Vector3.BACK)
		g.casing(hub,Vector3(2.57,.94,1.71)*wide,GASKET,basis)
		g.casing(hub+Vector3.BACK*.83*wide,Vector3(1.98,.68,.24)*wide,LIP,basis)
		g.beam(hub+Vector3.BACK*wide-radial*.54*wide,hub+Vector3.BACK*wide+radial*.46*wide,.13*wide,Color("ff9941"),1)
