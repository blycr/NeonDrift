extends "res://scripts/arcology.gd"
## Coordinates are in the local frame of the overhead city. Its +Y points
## down at the river. Each occupied rim turns as a single rigid structure.
const ICE:=Color("5feeff")
const VIOLET:=Color("9438ff")
const AMBER:=Color("ff9531")
const ALTITUDE:=236.
const CENTER:=39075
const Skyway=preload("res://scripts/skyway.gd")

func _meridian(a:float,r:float,y:float) -> Vector3:
	return Vector3(r*cos(a),y,r*sin(a))

func _hoop(r:float,y:float,w:float,d:float,n:int,tint:Color) -> void:
	var section:=[Vector2(-1.,-.63),Vector2(-.87,-1.),Vector2(.87,-1.),Vector2(1.,-.63),
		Vector2(1.,.33),Vector2(.98,.43),Vector2(.98,.56),Vector2(1.,.66),Vector2(.91,1.),
		Vector2(.69,1.),Vector2(.66,.88),Vector2(-.68,.88),Vector2(-.72,1.),Vector2(-.9,1.),
		Vector2(-1.,.64)]
	var prev:=PackedVector3Array()
	for i in n+1:
		var a:=TAU*i/n
		var row:=PackedVector3Array()
		for pt:Vector2 in section:
			row.append(_meridian(a,r+w*pt.x,y+d*pt.y))
		if i:
			for k in row.size():
				var l:=(k+1)%row.size()
				var lit:bool=(k==5 or k==12) and i%12!=0
				var paint:=SEAL if k in [1,3,10,14] else (LIP if k in [7,9,13] else RIB)
				quad(prev[k],prev[l],row[l],row[k],tint if lit else paint,1 if lit else 0)
		prev=row

func district(r:float,count:int,seed_number:int,tint:Color) -> void:
	var rand:=RandomNumberGenerator.new()
	rand.seed=seed_number
	_hoop(r,0.,28.,7.,count*4,tint)
	_hoop(r-23.,13.,2.1,2.2,count*4,ICE)
	for i in count:
		var a:=TAU*i/count
		var p:=_meridian(a,r,5.)
		var h:=rand.randf_range(33.,88.)
		if i%5==0: h=102.
		var w:=rand.randf_range(9.,14.)
		if i%7!=2:
			tower(p,w,w*.9,h,i,rand.randf())
			if h>70.:
				var crown:=p+Vector3.UP*(h-7.)
				podium(crown,w*.93,w*.89,tint,12)
		var q:=_meridian(a+PI/count,r+15.,5.)
		tower(q,6.1,6.1,h*.42,i+2,rand.randf())
		if i%2==0:
			var spoke:=_meridian(a,r-22.,6.)
			beam(spoke,spoke+Vector3.UP*9.,2.,LIP,0)
			beam(spoke+Vector3.UP*9.,p.lerp(p+Vector3.UP*h,.41),1.3,RIB,0)
		if i%7==2:
			beam(p,p+Vector3.UP*19.,.62,ICE)

func spindle() -> void:
	_hoop(84.,13.,23.,13.,96,VIOLET)
	_hoop(67.,35.,9.,5.,96,ICE)
	_hoop(48.,55.,6.,3.,96,PINK)
	_hoop(36.,72.,2.3,2.,72,ICE)
	for i in 16:
		var a:=i*PI/8.
		var p:=_meridian(a,86.,18.)
		var tip:=_meridian(a+.31,32.,91.)
		beam(p,tip,5.,RIB,0,9.)
		beam(p*1.05,tip*1.05,.71,VIOLET)
		var radial:=_meridian(a,1.,0.)
		var tangent:=Vector3.UP.cross(radial)
		var fin:=_meridian(a,84.,34.)
		casing(fin,Vector3(11.,19.,24.),RIB,Basis(tangent,Vector3.UP,radial))
		for k in 3:
			var hot:=fin+radial*12.25+Vector3.UP*(k-1)*3.
			beam(hot-tangent*4.,hot+tangent*4.,.84,AMBER)
	for j in 4:
		var a:=PI*.5*j
		beam(_meridian(a,87.,2.),_meridian(a,280.,-24.),8.,RIB,0,15.)
	_storey(Vector3.ZERO,Vector3.UP*90.,43.,43.,.55,Color(.13,.14,.85),2,36)
	podium(Vector3.UP*91.,26.,26.,VIOLET)
	_storey(Vector3.UP*91.,Vector3.UP*109.,20.,20.,.6,SEAL,0,48)
	for j in 4:
		_hoop(20.7-j*1.9,94.+j*4.,1.42,1.93,48,PINK if j%2 else ICE)
	_hoop(12.,111.,1.9,2.,48,VIOLET)
	for j in 16:
		var a:=j*PI/8.
		var p:=_meridian(a,23.,92.)
		var q:=_meridian(a+.38,16.,109.)
		beam(p,q,2.3,RIB,0)
		beam(p*1.01,q*1.01,.52,ICE if j%2 else AMBER)
	for k in 9:
		var a:=k*PI/18.
		var b:=(k+1)*PI/18.
		var radius:=10.5*cos(a)
		_storey(Vector3.UP*(108.+sin(a)*11.),Vector3.UP*(108.+sin(b)*11.),radius,radius,cos(b)/cos(a),ICE,3,48)

# The fixed outer quay faces the rotating bank across the racing street.
# Its foundations and gantries hang above the back of the inverted road.
func quay(side:float) -> void:
	var tint:=ICE if side<0. else PINK
	for i in 12:
		var p:=Vector3(side*(391.+8.*sin(i*1.49)),-3.,(i-5.5)*31.)
		var h:=73.+42.*(.5+.5*cos(2.3*i))
		tower(p,16.,14.,h,i,.19+.55*(i%3)*.5)
		podium(p+Vector3.UP*33.,17.,15.,tint,16)
		if i%3==0:
			tower(p+Vector3.RIGHT*side*53.,26.,26.,h*1.5,i+2,.38)
			var base:=p-Vector3.UP*6.
			beam(base,Vector3(side*166.,-12.,base.z),9.,SEAL,0,14.)
			beam(base,p+Vector3.UP*5.,8.,RIB,0)
		if i%2==0:
			var arm:=p+Vector3.UP*21.
			var tip:=Vector3(side*298.,21.,p.z)
			beam(arm,tip,4.,RIB,0,7.)
			beam(arm+Vector3.UP*4.,tip+Vector3.UP*4.,.66,tint)

# A hollow tower on the street axis. A continuous glass lantern spans
# the two piers above the flight opening. The bulkheads recede into
# the building so the pilot can see daylight all the way through.
func passage(tint:Color,leaving:bool) -> void:
	var accent:=AMBER if leaving else ICE
	var depth:=29. if leaving else 23.
	for side:float in [-1.,1.]:
		var pier:=Vector3(32.*side,-44.,0.)
		tower(pier,15.,depth,102.+side*13.,3 if leaving else 2,.21 if side<0. else .68)
		for j in 3:
			podium(pier+Vector3.UP*(29.+j*23.),15.5,depth+.6,tint if j==1 else VIOLET,24)
		var front:=Vector3(27.5*side,-6.,depth+1.3)
		for k in 5:
			var pin:=front+Vector3.RIGHT*side*k*1.17
			beam(pin,pin+Vector3.UP*(37.-k*1.6),.71,LIP,0,1.3)
			beam(pin+Vector3.BACK*.76,pin+Vector3.BACK*.76+Vector3.UP*(35.-k*1.6),.24,tint)
	var lintel:=Vector3.UP*24.
	podium(lintel,33.,depth+1.3,accent)
	tower(lintel,23.,depth-1.,65. if leaving else 49.,1 if leaving else 4,.46)
	podium(Vector3.DOWN*5.,33.,depth+2.,tint)
	_storey(Vector3.DOWN*41.,Vector3.DOWN*6.,26.,depth-2.,1.,Color(.13,.24,.75),2,32)
	# Bevelled reveal and glass inner walls surround a continuous opening.
	var outline:=[Vector2(-17.,-3.),Vector2(-17.,15.),Vector2(-12.,21.),
			Vector2(12.,21.),Vector2(17.,15.),Vector2(17.,-3.)]
	for i in outline.size()-1:
		var a:=Vector3(outline[i].x,outline[i].y,depth)
		var b:=Vector3(outline[i+1].x,outline[i+1].y,depth)
		var back:=Vector3.FORWARD*depth*2.
		var glass:=i==0 or i==4
		quad(a,b,b+back,a+back,Color(.12,.38,.83) if glass else SEAL,2 if glass else 0)
		for j in 7:
			var u:=a+back*(j/6.)
			var v:=b+back*(j/6.)
			var face:=j==0 or j==6
			var thickness:=1.76 if face else .82
			beam(u,v,thickness,RIB if face else LIP,0)
			var normal:=Vector3(-u.x,9.-u.y,0.).normalized()
			var light:=normal*thickness*.59+Vector3.BACK*thickness*.43
			beam(u+light,v+light,.39 if face else .19,accent if j%3==0 else tint)
	for side:float in [-1.,1.]:
		for k in 3:
			var point:=Vector3((9.-k*1.2)*side,20.34,depth)
			beam(point,point+Vector3.FORWARD*depth*2.,.23,accent if k==0 else tint)
		for j in 8:
			var p:=Vector3(side*15.95,6.,depth*(.88-.25*j))
			for y:float in [-1.,1.]:
				beam(p+Vector3.UP*y*2.,p+Vector3.FORWARD*2.55,.48,accent)

# Inverted canyons below the sweep of the rotating districts. The opening
# between the two flights of towers deliberately frames the main road.
func canyon(side:float) -> void:
	var tint:=ICE if side<0. else PINK
	for bank:float in [-1.,1.]:
		var girder:=Vector3(side*55.,0.,bank*189.)
		beam(girder,Vector3(side*392.,0.,girder.z),8.,SEAL,0,24.)
		for i in 4:
			var x:float=[96.,123.,241.,285.][i]
			for row:float in [-1.,1.]:
				var p:=Vector3(side*x,0.,girder.z+bank*row*(46.+i*2.))
				var h:=85.+27.*sin(x*bank+row*1.6)+i*7.
				tower(p,11.+i,12.+i,h,i,.46+bank*row*.29)
				podium(p+Vector3.UP*h*.66,13.+i,14.+i,tint if i%2 else VIOLET,16)
				beam(p,Vector3(p.x,0.,girder.z),6.,RIB,0,9.)
				if i==1 or i==2:
					var fin:=p+Vector3.RIGHT*side*8.
					beam(fin,fin+Vector3.UP*(h+9.),1.4,LIP,0)
					beam(fin+Vector3.UP*h,fin+Vector3.UP*(h+9.),.58,AMBER)
		for i in 3:
			var p:=Vector3(side*(55.+17.*i),0.,bank*(44.-15.*i))
			tower(p,10.,12.,104.+i*14.,i+1,.52+bank*.23)
			podium(p+Vector3.UP*77.,11.,13.,tint,16)
			beam(p,Vector3(p.x,0.,girder.z),6.,RIB,0,10.)

# The deck uses the same centre, tangent and bank samples as steering,
# camera, traffic and collision. Six strips reduce twisting at the rails.
func road(arm:Skyway.Lane,half:float,asphalt:Material,tint:Color) -> ArrayMesh:
	var poses:=arm.poses
	var portals:=Vector2(arm.distance[arm.passages[0]],arm.distance[arm.passages[1]])
	var offset:=PackedVector2Array()
	var strip:=PackedVector3Array()
	var n:=PackedVector3Array()
	var tangents:=PackedFloat32Array()
	var tex:=PackedVector2Array()
	var order:=PackedInt32Array()
	const SLICES:=6
	for i in poses.size():
		var f:=poses[i]
		for j in SLICES+1:
			var x:=lerpf(-half,half,j/float(SLICES))
			var k:=strip.size()
			strip.append(f*Vector3(x,0.,0.))
			n.append(f.basis.y)
			var r:=f.basis.x
			tangents.append_array([r.x,r.y,r.z,1.])
			tex.append(Vector2(x,i*Skyway.SAMPLE))
			offset.append(Vector2.ONE*arm.distance[i]-portals)
			if i and j:
				var a:=k-SLICES-2
				order.append_array([a,k-1,k,a,k,a+1])
		if i==0: continue
		var last:=poses[i-1]
		for edge:float in [-1.,1.]:
			var rim:=Vector3(edge*half,0.,0.)
			var lower:=rim+Vector3(-edge*.64,-1.77,0.)
			quad(last*rim,f*rim,f*lower,last*lower,RIB)
			var lip:=rim+Vector3.UP*.38
			beam(last*lip,f*lip,.77,SEAL,0)
			var led:=lip+Vector3(-edge*.34,.42,0.)
			beam(last*led,f*led,.14,tint)
			if i%8==0:
				beam(f*lower,f*lip,.8,LIP,0)
				if i%24==0 and i>32 and i<poses.size()-32:
					var top:=rim+Vector3(edge*1.88,5.1,0.)
					beam(f*lip,f*top,.63,RIB,0)
					beam(f*(top-Vector3.UP*.94),f*top,.72,ICE)
		var base:=Vector3(half-.64,-1.77,0.)
		var far_edge:=Vector3(-base.x,base.y,0.)
		quad(last*base,last*far_edge,f*far_edge,f*base,SEAL)
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=strip
	arrays[Mesh.ARRAY_NORMAL]=n
	arrays[Mesh.ARRAY_TANGENT]=tangents
	arrays[Mesh.ARRAY_TEX_UV]=tex
	arrays[Mesh.ARRAY_TEX_UV2]=offset
	arrays[Mesh.ARRAY_INDEX]=order
	var deck:=ArrayMesh.new()
	deck.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	deck.surface_set_material(0,asphalt)
	return deck
