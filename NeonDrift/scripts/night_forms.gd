extends RefCounted
## Batches are built once. Their vertices are in metres, with +Z toward
## the spectator. Materials use four channels: metal, light, windows, sweep.
const G=preload("res://scripts/geometry.gd")
const BRASS:=Color("ffa134")
const GOLD:=Color("ffde76")
const RED:=Color("ff384c")
const ICE:=Color("44eaff")
const BLUE:=Color("4371ff")
const WHITE:=Color("ffe9d1")
const LILAC:=Color("a683ff")
const PINK:=Color("ff318d")
const JADE:=Color("38ffbd")
const INK:=Color("18243f")
const NIGHT:=Color("14112b")
const IRON:=Color("415377")
const ALLOY:=Color("8b9dbc")
const IVORY:=Color("cfcac8")
const COPPER:=Color("ac472f")
const SIDES:=[-1.,1.]
var coat:=G.paint(preload("res://shaders/night_coat.gdshader"))
var echo:=G.paint(preload("res://shaders/night_echo.gdshader"))
var fire:=G.paint(preload("res://shaders/night_fire.gdshader"))
var rng:=RandomNumberGenerator.new()
var batch:={}
var fog:Texture2D
var stone:ShaderMaterial

func setup(density:Texture2D) -> void:
	fog=density
	coat.set_shader_parameter("plating",preload("res://assets/fleet/binder.png"))
	coat.set_shader_parameter("windows",preload("res://assets/fleet/bays.png"))

func add(id:StringName,m:G,mat:Material=null) -> void:
	batch[id]=m.mesh(coat if not mat else mat)

func ring(m:G,p:Vector3,r:float,w:float,d:float,ink:Color,kind:int=1,start:=0.,arc:=TAU,count:=48) -> void:
	var prev:=Vector3(cos(start),sin(start),0.)
	for i in range(1,count+1):
		var a:=start+arc*i/count
		var next:=Vector3(cos(a),sin(a),0.)
		var back:=Vector3.BACK*d*.5
		var u:=p+prev*r
		var v:=p+next*r
		var l:=p+prev*(r-w)
		var j:=p+next*(r-w)
		m.quad(u+back,v+back,j+back,l+back,ink,kind)
		if d>.025:
			m.quad(u-back,v-back,v+back,u+back,ink,kind)
			m.quad(l-back,j-back,j+back,l+back,ink,kind)
			m.quad(u-back,v-back,j-back,l-back,ink,kind)
		prev=next

# Smooth surface of revolution along frame.z. Profile entries are (z, radius)
# in increasing z. Squash scales the section into an ellipse.
func lathe(m:G,o:Vector3,frame:Basis,profile:PackedVector2Array,sides:int,ink:Color,kind:=0,squash:=Vector2.ONE,caps:=true) -> void:
	var n:=profile.size()
	var rings:=[]
	var norms:=[]
	for i in n:
		var pr:Vector2=profile[i]
		var d:Vector2=profile[mini(i+1,n-1)]-profile[maxi(i-1,0)]
		var row:=PackedVector3Array()
		var nr:=PackedVector3Array()
		for k in sides:
			var t:=TAU*k/sides
			var radial:=Vector3(cos(t)/squash.x,sin(t)/squash.y,0.).normalized()
			row.append(o+frame*Vector3(cos(t)*pr.y*squash.x,sin(t)*pr.y*squash.y,pr.x))
			nr.append((frame*(radial*d.x-Vector3(0.,0.,d.y))).normalized())
		rings.append(row)
		norms.append(nr)
	for i in range(1,n):
		var a:PackedVector3Array=rings[i-1]
		var b:PackedVector3Array=rings[i]
		var na:PackedVector3Array=norms[i-1]
		var nb:PackedVector3Array=norms[i]
		for k in sides:
			var l:=(k+1)%sides
			m.quad(a[k],a[l],b[l],b[k],ink,kind)
			var v:=m.normals.size()
			m.normals[v-6]=na[k]
			m.normals[v-5]=na[l]
			m.normals[v-4]=nb[l]
			m.normals[v-3]=na[k]
			m.normals[v-2]=nb[l]
			m.normals[v-1]=nb[k]
	if not caps: return
	for end in [0,n-1]:
		if profile[end].y<.01: continue
		var c:=o+frame*Vector3(0.,0.,profile[end].x)
		var row:PackedVector3Array=rings[end]
		for k in sides:
			var l:=(k+1)%sides
			if end==0: m.triangle(c,row[l],row[k],ink,kind)
			else: m.triangle(c,row[k],row[l],ink,kind)

# A ring built in its own frame (facing local +Z) and copied into m.
func ring_at(m:G,at:Transform3D,r:float,w:float,d:float,ink:Color,kind:=1,count:=24) -> void:
	var tmp:=G.new()
	ring(tmp,Vector3.ZERO,r,w,d,ink,kind,0.,TAU,count)
	for v in tmp.vertices.size():
		m.vertices.append(at*tmp.vertices[v])
		m.normals.append((at.basis*tmp.normals[v]).normalized())
		m.colors.append(tmp.colors[v])
		m.coords.append(tmp.coords[v])

func point(m:G,p:Vector3,r:Vector3,ink:Color,kind:=1) -> void:
	var a:=r.x*Vector3.RIGHT
	var b:=r.y*Vector3.UP
	var f:=r.z*Vector3.BACK
	for side:float in SIDES:
		var q:=p+side*b
		m.triangle(q,p+a,p+f,ink,kind)
		m.triangle(q,p+f,p-a,ink,kind)
		m.triangle(q,p-a,p-f,ink,kind)
		m.triangle(q,p-f,p+a,ink,kind)

func common() -> void:
	if batch.has(&"dart"): return
	var m:=G.new()
	for k:float in SIDES:
		m.beam(Vector3(k*2.8,.22,.45),Vector3(0,.22,-1.8),.19,WHITE,1,.36)
		m.beam(Vector3(k*2.8,.26,.89),Vector3(0,.26,-1.43),.17,JADE,1,.11)
		m.beam(Vector3(k*3.1,.22,.78),Vector3(k*3.1,1.47,.78),.135,ICE)
	add(&"dart",m)
	m=G.new()
	for k:float in SIDES:
		for j in 2:
			var f:=Vector3(k*9.,.0,5.-j*7.)
			m.beam(f,Vector3(k*.2,.0,f.z-5.8),.46,GOLD,1,.1)
		m.casing(Vector3(k*11.,.35,0),Vector3(1.,.6,16.),IRON)
		for j in 8: m.box(Vector3(k*10.6,.74,6.8-2.*j),Vector3(.8,.13,1.3),ICE if j<5 else WHITE,1)
	add(&"lip",m)
	m=G.new()
	for k:float in SIDES:
		m.beam(Vector3(k*2.8,0,.55),Vector3(k*3.,1.78,0),.27,BRASS,1)
		m.beam(Vector3(k*3.,1.78,0),Vector3(k*1.82,3.28,0),.19,GOLD,1)
		m.beam(Vector3(k*2.14,.69,.2),Vector3(.0,.34,-.72),.11,WHITE,1)
		m.beam(Vector3(k*1.5,1.17,.4),Vector3(.0,.68,-.5),.1,GOLD,1)
		for j in 4:
			m.box(Vector3(k*(2.1+.28*j),4.75+.38*j,0),Vector3(.11,.23+.3*j,.11),BRASS,1)
	point(m,Vector3(0,2.35,0),Vector3(.59,1.56,.59),GOLD)
	for k in 2:
		var r:=1.38+k*.21
		ring(m,Vector3(0,2.35,0),r,.093,.17,WHITE if k==1 else BRASS,1,PI*.5,TAU,8)
	add(&"fuse",m)
	for k in 2:
		var c:=RED if k==0 else ICE
		m=G.new()
		for side:float in SIDES:
			m.casing(Vector3(side*3.42,1.71,0),Vector3(.61,3.42,2.7),IRON)
			m.box(Vector3(side*3.42,1.71,1.38),Vector3(.21,3.42,.12),c,1)
			for j in 3:
				ring(m,Vector3(0,4.3,0),3.62+j*.32,.12,.29,c if j!=1 else WHITE,1,.12,PI-.24,21)
			m.beam(Vector3(side*3.42,3.12,0),Vector3(side*3.38,4.9,0),.21,c)
		m.box(Vector3(0,4.7,.72),Vector3(2.59,.45,.21),WHITE,1)
		if k==1: m.box(Vector3(0,4.7,.72),Vector3(.45,2.59,.21),WHITE,1)
		ring(m,Vector3(0,4.7,.67),1.94,.11,.12,c)
		add(&"minus" if k==0 else &"plus",m)
	m=G.new()
	point(m,Vector3(0,2.,0),Vector3(1.,1.76,1.),GOLD)
	ring(m,Vector3(0,2.,0),2.48,.13,.15,BRASS,1,PI/6.,TAU,6)
	for k:float in SIDES: m.box(Vector3(k*2.85,1.,0),Vector3(.25,2.,.12),WHITE,1)
	add(&"plate",m)
	m=G.new()
	ring(m,Vector3.ZERO,1.,.034,.15,WHITE,1,0.,TAU,52)
	add(&"aura",m)
	m=G.new()
	m.box(Vector3.ZERO,Vector3.ONE,WHITE,1)
	add(&"bolt",m)
	m=G.new()
	for i in 3:
		m.beam(Vector3(0,0,-3.),Vector3((i-1)*.89,.04,4.),.192,ICE,1,.11)
	add(&"thrust",m)
	_firework()
	
func _firework() -> void:
	rng.seed=818630
	var m:=G.new()
	for i in 398:
		var t:=rng.randf()*TAU
		var z:=rng.randf_range(-1.,1.)
		var r:=sqrt(1.-z*z)
		var v:=Vector3(r*cos(t),r*sin(t),z)*rng.randf_range(.78,1.)
		var c:=GOLD if i%4 else BRASS
		if i%3==0:
			v*=rng.randf_range(.16,.68)
			c=RED if i%6==0 else PINK
		if i%10==0: c=WHITE
		if i%15==0: c=ICE
		if i%5==0: v.y+=.56
		# The vertex shader unfolds each strip along a ballistic trajectory.
		for j in 4:
			var a:=float(j)/4.
			var b:=float(j+1)/4.
			m.triangle(v,v,v,c,0,Vector2(0,a),Vector2(1,a),Vector2(1,b))
			m.triangle(v,v,v,c,0,Vector2(0,a),Vector2(1,b),Vector2(0,b))
	add(&"fire",m,fire)
	(batch[&"fire"] as ArrayMesh).custom_aabb=AABB(Vector3(-2,-2,-2),Vector3(4,4,4))

func rooftops() -> void:
	if batch.has(&"roof0"): return
	for i in 4:
		var m:=G.new()
		rng.seed=i*319+66
		for k:float in SIDES:
			for j in 4:
				var w:=rng.randf_range(19.,39.)
				var h:=rng.randf_range(14.,68.)+j*10.
				if j==0: h=h*.34-6.
				var x:=k*(47.+j*52.+rng.randf_range(-4.,11.))
				var z:=rng.randf_range(-42.,42.)
				var tint:Color=[RED,GOLD,LILAC,PINK,BRASS][(j+i+int(k>0.))%5]
				var lip:=Vector3(x,h,z)
				var span:=Vector3(w,211.,w*1.18)
				m.box(lip-Vector3.UP*105.5,span,tint,2)
				m.box(lip,Vector3(w+.77,1.8,w*1.18+.71),INK)
				m.box(lip+Vector3.UP*1.33,Vector3(w*.77,1.5,w*.89),IRON)
				m.box(lip+Vector3.UP*.5,Vector3(w+1.,.57,w*1.18+1.),tint,1)
				for b in 3:
					m.box(lip+Vector3(k*w*.49,-52.,w*(float(b)-1.)*.56),Vector3(.43,103.,1.4),tint,1)
				m.beam(lip,lip+Vector3.UP*16.,.5,INK,0)
				m.box(lip+Vector3.UP*16.,Vector3(.85,1.4,.85),RED,1)
				for b in 4:
					m.box(lip+Vector3.DOWN*(b*4.+3.1),Vector3(w+.25,.49,w*1.18+.3),tint,3)
			for j in 6:
				var p:=Vector3(k*(23.+j*2.38),-6.+j*1.71,0.)
				m.box(p,Vector3(2.53,1.98,121.),INK)
				m.box(p+Vector3.UP*.93,Vector3(2.36,.12,119.),PINK if (j+i)%2 else BRASS,3)
				# Seated fans: a dark torso and head, each waving a glow stick.
				for b in 45:
					var fan:=p+Vector3(rng.randf_range(-.6,.6),1.43,rng.randf_range(-57.,57.))
					var lean:=rng.randf_range(-.18,.18)
					m.box(fan,Vector3(.5,.72,.36),NIGHT.lerp(IRON,rng.randf_range(0.,.35)),0,Basis(Vector3.BACK,lean))
					point(m,fan+Vector3(-lean*.4,.55,0.),Vector3(.17,.2,.17),NIGHT,0)
					var hand:=fan+Vector3(rng.randf_range(-.32,.32),.62,.12)
					var tip:=hand+Vector3(rng.randf_range(-.45,.45),rng.randf_range(.55,1.15),.05)
					m.beam(fan+Vector3(0.,.25,0.),hand,.11,NIGHT,0)
					m.beam(hand,tip,.13,[GOLD,RED,ICE,PINK][rng.randi()%4])
			# Speaker cabinets on masts, cones facing the road.
			for j in 3:
				var p:=Vector3(k*17.,-1.,-43.+j*40.)
				m.casing(p,Vector3(2.7,2.87,5.9),INK)
				var face:=Basis.looking_at(Vector3(k,0.,0.),Vector3.UP)
				for c:float in [-1.6,0.,1.6]:
					var cone:=Transform3D(face,p+Vector3(-k*1.37,0.,c))
					ring_at(m,cone,.78,.16,.3,IRON,0,20)
					ring_at(m,cone.translated_local(Vector3(0,0,-.08)),.62,.62,.05,NIGHT,0,20)
					ring_at(m,cone.translated_local(Vector3(0,0,.02)),.2,.2,.18,ALLOY,0,12)
				m.box(p+Vector3(-k*1.38,1.28,0.),Vector3(.08,.14,5.4),PINK,1)
				m.box(p+Vector3(-k*1.38,-1.28,0.),Vector3(.08,.14,5.4),PINK,1)
				m.beam(p+Vector3(0.,1.4,0.),p+Vector3(k*1.,8.,-4.),.42,IRON,0)
				m.beam(p+Vector3(0.,1.4,-1.9),p+Vector3(0.,1.4,1.9),.3,IRON,0)
				for b in 5:
					m.box(p+Vector3(k*1.,8.1+b*.53,-4.),Vector3(1.44,.3,.43),GOLD,1)
		add("roof%d"%i,m)
	var m:=G.new()
	for j in 4:
		var ink:=GOLD if j%2 else RED
		for side:float in SIDES:
			ring(m,Vector3(0,0,-j*3.),26.+j*1.4,.58,.65,ink,1,.052 if side>0 else PI*.56,PI*.42,19)
			for k in 21:
				var a:=k*.069+.06
				var p:=Vector3(side*cos(a),sin(a),0.)
				m.beam(p*27.,p*(28.+4.*cos(6.*a+j)),.32,ink,3)
	add(&"crown",m)
	# A suspended swarm traces the interceptor silhouette above the finish.
	m=G.new()
	var points:=[Vector2(0,25),Vector2(5,14),Vector2(23,5),Vector2(45,14),Vector2(41,-4),Vector2(24,-12),Vector2(11,-11),Vector2(4,-21),Vector2(0,-21)]
	for side:float in SIDES:
		for i in points.size()-1:
			var a:Vector2=points[i]
			var b:Vector2=points[i+1]
			var count:=ceili(a.distance_to(b)/1.7)
			for j in count:
				var pt:=a.lerp(b,float(j)/count)
				for k in 3:
					var p:=Vector3(pt.x*side,pt.y,0.)
					point(m,p*(1.-k*.063),Vector3.ONE*.7,[GOLD,BRASS,PINK][k])
		for k in 6:
			for j in 21-k*2:
				point(m,Vector3((4.+j*1.4)*side,-1.8*k+sin(j*.5)*2.,1.),Vector3.ONE*.48,RED if j%3==2 else BRASS)
	add(&"swarm",m)
