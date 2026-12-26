extends Node3D
## Surveyed rock faces stay fixed in world space as the road origin moves.
## City blocks beyond the landing are instanced on the local road tangent.
const G=preload("res://scripts/geometry.gd")
const Track=preload("res://scripts/track.gd")
const Path=Track.Dusk
const Lathe=preload("res://scripts/induction.gd")
const COPPER:=Color("ff712d")
const SUN:=Color("ffcc6d")
const ROSE:=Color("ff215c")
const AQUA:=Color("44dfff")
const STEEL:=Color("332c4d")
const INDEX:=3550.
var stone:=G.paint(preload("res://shaders/summit.gdshader"))
var field:=Node3D.new()
var reference:=PackedVector3Array()
var blocks:Array[Mesh]=[]
var streets:Array[MeshInstance3D]=[]
var prev:=-1
var rng:=RandomNumberGenerator.new()
var trains:Array[MeshInstance3D]=[]
var bridge_axis:Transform3D
var veil:MeshInstance3D
var panorama:MeshInstance3D
var vapor:=G.paint(preload("res://shaders/stratus.gdshader"))

func build(tex:Texture2D,noise:Texture2D) -> void:
	rng.seed=51013
	vapor.set_shader_parameter("density",noise)
	stone.set_shader_parameter("density",noise)
	stone.set_shader_parameter("bays",preload("res://assets/fleet/bays.png"))
	stone.set_shader_parameter("posters",tex)
	field.name="Escarpment"
	add_child(field)
	var probe:=Track.new()
	probe.story=true
	probe.set_city(0)
	probe.reset(Track.Book.SEEDS[0],Track.Book.START)
	for i in 56: reference.append(probe.frame(INDEX+i*50.).origin)
	var rock:=G.new()
	var civil:=G.new()
	for side:float in [-1.,1.]:
		_ridge(rock,probe,side)
		_spurs(rock,civil,probe,side)
	_crossing(civil,probe)
	_launch(civil,probe)
	# The lower streets are visible from high above the ordinary draw range.
	# Keep the far bank in view as the driver comes over the first crest.
	var coast:=probe.frame(6200.).origin+Vector3.FORWARD*525.
	var distant:=G.new()
	for row in 3:
		for j in range(-25,26):
			var left:float=j*49.+rng.randf_range(-14.,14.)
			var h:=rng.randf_range(70.,209.)+row*55.+87.*sin(j*.35+row*.6)
			h*=lerpf(.16,1.,smoothstep(90.,465.,absf(left-55.)))
			var p:=coast+Vector3(left,h,-row*102.-rng.randf_range(0.,82.))
			var w:=rng.randf_range(34.,68.)
			var hue:=Color(rng.randf(),rng.randf(),.6)
			distant.box(p-Vector3.UP*530.,Vector3(w,1060.,71.),hue,1)
			distant.box(p+Vector3.UP*9.,Vector3(w*.57,18.,50.),hue,1)
			if j%3==2:
				distant.box(p+Vector3.UP*34.,Vector3(2.,63.,2.),SUN,2)
	panorama=G.place(field,"Horizon",distant.mesh(stone))
	var layer:=PlaneMesh.new()
	layer.size=Vector2(2200.,2200.)
	layer.subdivide_width=132
	layer.subdivide_depth=132
	layer.material=vapor
	veil=G.place(field,"Mist",layer)
	veil.position=probe.frame(5320.).origin+Vector3.DOWN*210.
	G.place(field,"Basalt",rock.mesh(stone))
	G.place(field,"Substructure",civil.mesh(stone))
	for i in 12: blocks.append(_street(i))
	for i in 52: streets.append(G.place(self,"Terrace%02d"%i,blocks[i%12]))
	hide()

func _ridge(g:G,path:Track,side:float) -> void:
	var last:=PackedVector3Array()
	for i in 105:
		var at:=INDEX+i*25.
		var center:=path.frame(at).origin
		var out:=Track.window(at,3670.,3900.,4260.,4540.)
		var ravine:=Track.window(at,4910.,5330.,5570.,5840.)
		var leave:=smoothstep(5630.,6110.,at)
		var ridge:=.5+.5*sin(at*.009+side*2.)
		var close:=side*sin(at*.005)
		var cut:=smoothstep(-.24,.27,close)
		var width:=22.+36.*ridge+118.*out+138.*ravine+134.*leave+82.*cut
		var peak:=ridge*94.+cut*48.-45.-out*116.-ravine*110.-leave*180.
		var row:=PackedVector3Array()
		for j in 10:
			var x:float=[.66,.82,.96,1.,1.21,1.68,2.14,2.93,4.,6.][j]
			var extra:float=[0.,0.,0.,0.,12.,36.,90.,150.,240.,450.][j]
			var h:float=[-430.,-158.,-47.,0.,7.,26.,68.,116.,63.,4.][j]
			var jitter:=rng.randf_range(-.09,.09)
			var p:=center+Vector3(side*maxf(23.,width*(x+jitter)+extra),peak+h+rng.randf_range(-9.,9.)*(1.+j*.16),rng.randf_range(-6.,6.))
			row.append(p)
			if i>0 and j>0:
				var a:=last[j-1]
				var b:=row[j-1]
				var c:=row[j]
				var d:=last[j]
				if side<0.:
					var temp:=a
					a=c
					c=temp
				g.triangle(a,b,c,Color(rng.randf(),0,0),0,Vector2.ZERO,Vector2.RIGHT,Vector2.DOWN)
				g.triangle(a,c,d,Color(rng.randf(),0,0),0,Vector2.ZERO,Vector2.RIGHT,Vector2.DOWN)
		last=row

# Faulted hexagonal pillars out on the cliff edges, with markers on the crests.
func _spire(g:G,top:Vector3,r:float,lean:float) -> void:
	var ring:=PackedVector3Array()
	for i in 8:
		var a:=TAU*i/8.
		var w:=r*rng.randf_range(.69,1.09)
		ring.append(Vector3(w*cos(a),w*cos(a)*lean+w*sin(a)*.27+rng.randf_range(-.45,.45)*r,w*sin(a)))
	var prev_ring:=ring
	for i in 8:
		var a:=ring[i]
		var b:=ring[(i+1)%8]
		var c:=Color(rng.randf()*.81,0,0)
		g.triangle(top,top+b,top+a,c,0,Vector2.ZERO,Vector2.RIGHT,Vector2.DOWN)
		if r>24.: g.beam(top+a,top+b,.21,COPPER,2)
	for level in 11:
		var row:=PackedVector3Array()
		var depth:=26.*level+12.+(180. if level==10 else 0.)
		for i in 8:
			var p:=ring[i]
			var swell:=rng.randf_range(.83,1.07)
			row.append(Vector3(p.x*swell+lean*level,p.y-depth+rng.randf_range(-5.,5.),p.z*swell))
		for i in 8:
			var j:=(i+1)%8
			var a:=top+prev_ring[i]
			var b:=top+prev_ring[j]
			var c:=top+row[j]
			var d:=top+row[i]
			g.triangle(a,b,d,Color(.23+.7*rng.randf(),.3,0),0,Vector2.ZERO,Vector2.RIGHT,Vector2.DOWN)
			g.triangle(b,c,d,Color(.15+.64*rng.randf(),.3,0),0,Vector2.ZERO,Vector2.RIGHT,Vector2.DOWN)
		prev_ring=row

func _spurs(rock:G,g:G,path:Track,side:float) -> void:
	for i in 36:
		var s:=3580.+i*60.+rng.randf_range(-13.,13.)
		var cut:=Track.window(s,3710.,3900.,4130.,4310.)
		var gap:=Track.window(s,5030.,5310.,5580.,5700.)
		var high:=sin(s*.008+side*1.2)*.5+.5
		var radius:=rng.randf_range(12.,42.)
		var x:=28.+radius+high*18.+cut*84.+gap*92.
		var y:float=high*85.-43.-cut*126.-gap*58.
		if s<3750.: y-=56.
		if i%7==1: y+=50.
		var top:=path.frame(s).origin+Vector3(x*side,y,0)
		_spire(rock,top,radius,side*rng.randf_range(-.5,.38))
		if i%3==1:
			g.box(top,Vector3(1.,37.,1.),STEEL,1)
			g.box(top+Vector3.UP*18.,Vector3(1.2,2.5,1.2),ROSE,2)
			g.box(top+Vector3.UP*11.,Vector3(5.,.4,1.2),SUN,2)
	# Far rim extends down past the lower railway.
	var lip:=path.frame(Path.BANK).origin
	for i in 9:
		var r:=rng.randf_range(12.,38.)
		var spot:=lip+Vector3(side*(29.+r+i*29.),rng.randf_range(-69.,-26.),-r+7.)
		_spire(rock,spot,r,.28*side)

func _crossing(g:G,path:Track) -> void:
	bridge_axis=Transform3D(Basis(Vector3.UP,-.29),path.frame(5535.).origin+Vector3.DOWN*92.)
	for i in 23:
		var p:=bridge_axis*Vector3((i-11)*34.,0,0)
		var b:=bridge_axis.basis
		g.box(p,Vector3(34.1,5.,21.),STEEL,1,b)
		for edge:float in [-1.,1.]:
			g.box(p+b*Vector3(0.,1.7,edge*10.6),Vector3(34.,.67,.46),COPPER,2,b)
			g.box(p+b*Vector3(0.,2.7,edge*6.),Vector3(34.,.24,.23),AQUA,2,b)
		if i%2==0:
			g.box(p+Vector3.DOWN*132.,Vector3(8.,260.,12.),STEEL,1,b)
			for direction:float in [-1.,1.]:
				g.beam(p+Vector3.DOWN*39.,p+b*Vector3(32.*direction,-2.,0.),4.,STEEL,1,8.)
	var train:=G.new()
	for i in 11:
		var p:=Vector3((i-5)*18.,0.,0.)
		train.box(p,Vector3(17.7,4.5,5.),Color(.18,.5,.4),1)
		train.box(p+Vector3.UP*2.25,Vector3(16.,.33,3.),SUN,2)
		for side:float in [-1.,1.]:
			train.box(p+Vector3(0.,.3,side*2.52),Vector3(16.,1.47,.1),AQUA,2)
	var shape:=train.mesh(stone)
	for i in 2: trains.append(G.place(field,"Maglev",shape))

func _launch(g:G,path:Track) -> void:
	var brace:=G.new()
	for at:float in [Path.LIP,Path.BANK]:
		var f:=path.frame(at)
		g.box(f*Vector3(0.,-3.,0.),Vector3(29.,5.8,.65),STEEL,1,f.basis)
		for k in 15:
			g.box(f*Vector3((k-7)*1.85,-.56,.43),Vector3(1.66,.88,.24),SUN,2,f.basis)
		for side:float in [-1.,1.]:
			var foot:=f*Vector3(side*12.8,-2.8,0.)
			g.box(foot+Vector3.DOWN*145.,Vector3(4.5,290.,7.),STEEL,1)
			g.box(foot+Vector3(0.,-64.,3.7),Vector3(.42,127.,.29),ROSE,2)
			for j in 5:
				var p:=f*Vector3(side*(14.8+1.44*j),0.,0.)
				var end:=p+Vector3(side*9.,14.+8.*j,0.)
				g.beam(p+Vector3.DOWN*24.,end,1.09,STEEL,1,2.)
				g.beam(p+Vector3.BACK*1.08,end+Vector3.BACK*1.08,.39,SUN if j%2 else ROSE,2)
	# A segmented heliostat frames the far bank. The air lane remains open.
	var axis:=path.frame(Path.BANK+48.).origin+Vector3.UP*4.
	for k in 12:
		var a:=TAU*k/12.
		var stop:=a+TAU/12.-.021
		Lathe.arc(brace,axis,48.,a,stop,12,2.5,COPPER)
		var v:=Vector3(cos(a),sin(a),0.)
		var tip:=axis+v*48.
		g.beam(tip+v*2.,tip+v*(12. if k%3==0 else 6.),1.4,SUN,2)
		for j in 10:
			var angle:=a+j*.052
			var q:=Vector3(cos(angle),sin(angle),0.)
			var arm:=axis+q*42.
			g.beam(arm,arm+q*(3.1 if j%5==0 else 1.44),.42,SUN if j%5==0 else COPPER,2)
		for j in 14:
			var a0:=lerpf(a,stop,j/14.)
			var a1:=lerpf(a,stop,(j+1)/14.)
			g.beam(axis+Vector3(cos(a0),sin(a0),.059)*47.,axis+Vector3(cos(a1),sin(a1),.059)*47.,1.04,SUN,2)
	G.place(field,"Sunwheel",brace.mesh(Lathe.material()))

func _street(id:int) -> Mesh:
	var g:=G.new()
	for side:float in [-1.,1.]:
		for layer in 3:
			var w:=rng.randf_range(13.,24.)+layer*13.
			var d:=rng.randf_range(21.,42.)
			var x:=side*(20.+w*.5+layer*39.+rng.randf_range(0.,8.))
			var z:=rng.randf_range(-6.,6.)
			var h:=rng.randf_range(20.,115.)+layer*33.
			var c:=Color(rng.randf(),rng.randf(),.3)
			var neon:=AQUA if c.g<.28 else (SUN if c.g>.75 else ROSE)
			var p:=Vector3(x,h,z)
			g.box(p-Vector3.UP*(h+235.)*.5,Vector3(w,h+235.,d),c,1)
			for tier in 3:
				var frac:=.88-tier*.21
				g.box(p+Vector3.UP*(tier*4.+1.83),Vector3(w*frac,4.,d*frac),c,1)
				g.box(p+Vector3.UP*(tier*4.+3.86),Vector3(w*frac+.24,.35,d*frac+.24),neon,2)
			if layer==1:
				g.box(p+Vector3.UP*25.,Vector3(.7,30.,.7),STEEL,1)
				g.box(p+Vector3.UP*40.,Vector3(.88,2.64,.88),ROSE,2)
			for j in 3:
				var fin:=p+Vector3(-side*(.5*w-j*1.24),(24.-h)*.5,d*.5+.19)
				fin.y-=24.
				g.box(fin,Vector3(.29 if j else .68,h+24.,.46),neon if j==0 else COPPER,2)
			for j in 4:
				g.box(Vector3(x,4.+j*7.,z),Vector3(w+.86,.69,d+.87),c,1)
				g.box(Vector3(x,4.45+j*7.,z),Vector3(w+.98,.11,d+.99),SUN,2)
			if layer==0 and id%3!=1 and side==(-1. if id%2 else 1.):
				var a:=Vector3(x-side*(w*.5+1.),6.,z+d*.5+1.)
				var b:=a+Vector3(side*minf(w,17.),0.,6.)
				var high:=Vector3.UP*minf(w,17.)
				var poster:=id%4
				g.quad(a,b,b+high,a+high,Color(float(poster%2),float(poster/2),0.),3)
				g.beam(a,b,.49,neon,2)
				g.beam(a+high,b+high,.33,SUN,2)
		if id%4==2:
			g.box(Vector3(side*31.,9.,0.),Vector3(8.,71.,7.),STEEL,1)
	if id%4==2:
		g.box(Vector3(0.,39.,0.),Vector3(125.,6.,11.),Color(.42,.69,.8),1)
		for j in 3: g.box(Vector3(0.,36.+.44*j,5.65),Vector3(112.,.26,.34),SUN if j==0 else ROSE,2)
	return g.mesh(stone)

func advance(path:Track,s:float,time:float) -> void:
	visible=path.city==0
	if not visible:
		prev=-1
		return
	stone.set_shader_parameter("clock",time)
	field.visible=s>=INDEX and s<6220.
	if field.visible:
		# Let the foreground streets take over before the distant mesh leaves view.
		panorama.position.y=-520.*smoothstep(Path.LIP,6050.,s)
		vapor.set_shader_parameter("wind",Vector2(.007*time,.91*(1.-smoothstep(5630.,5970.,s))))
		veil.visible=s<5970.
		for i in 2:
			var x:=fposmod(time*110.+i*207.,780.)-390.
			trains[i].transform=bridge_axis.translated_local(Vector3(x if i else -x,5.,4.6 if i else -4.6))
	var base:=floori(s/50.)
	if prev==base: return
	prev=base
	if field.visible:
		var at:=base*50.
		field.position=path.frame(at).origin-reference[roundi((at-INDEX)/50.)]-Vector3.UP*path.level(at)
	for i in streets.size():
		var block:=streets[i]
		var idx:=base+i-2
		var at:=idx*50.+25.
		# A broad vista at the three-way split, the high bridges and the finish.
		var horizon:=maxf(1180.,6200.-s)
		block.visible=at>=Path.CITY and at<25900. and at-s<horizon and not path.split(at) and at>=path.anchor*Track.STEP and path.kind(at)==Track.OPEN
		if not block.visible: continue
		var f:=path.frame(at)
		f.basis=Basis(Vector3.UP,atan2(f.basis.z.x,f.basis.z.z))
		var setback:=maxf(path.fan(at),Track.window(at,5750.,5780.,6260.,6690.))
		if path.atrium and at>=7300. and at<8200.: setback=1.7
		# Set back the towers above the canal and the final elevated turn.
		var canal:=Track.window(at,10900.,11400.,12900.,13400.)
		var skyline:=Track.window(at,22600.,23600.,24750.,25500.)
		f.basis.x*=1.+2.5*setback+canal*1.5+skyline*2.4
		# Cross-street bridges sit 36 m above the deck. Never lower a
		# crossing through the flight corridor as the roofs fall away.
		var variant:=posmod(idx*5+idx/12,12)
		if variant%4==2 and (canal>0. or skyline>0. or setback>.1): variant-=1
		f.origin.y-=canal*(58.+22.*sin(at*.01))+skyline*115.
		block.transform=f
		block.mesh=blocks[variant]
