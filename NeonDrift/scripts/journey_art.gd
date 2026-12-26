extends Node3D
## Scene geometry follows the same centreline cache as the collision bodies.
const G = preload("res://scripts/geometry.gd")
const Book = preload("res://scripts/story.gd")
const Track = preload("res://scripts/track.gd")
const ICE := Color("57edff")
const WHITE := Color("d1f6ff")
const PINK := Color("ff1f7e")
const GOLD := Color("ff8731")
const GRAPE := Color("af40ff")
const DARK := Color("242046")
var city := G.paint(preload("res://shaders/metropolis.gdshader"))
var paint := G.paint(preload("res://shaders/paint.gdshader"))
var showers := G.paint(preload("res://shaders/rain.gdshader"))
var matrix := G.paint(preload("res://shaders/exit_grid.gdshader"))
var panels: Texture2D
var spans: Array[MeshInstance3D] = []
var districts: Array[ArrayMesh] = []
var pylons: Array[ArrayMesh] = []
var finishes: Array[MeshInstance3D] = []
var hoops: Array[MeshInstance3D] = []
var grid: MeshInstance3D
var rain: MeshInstance3D
var previous := -10000
var light := 0.
var last_bolt := -1
var course: Track
var sundial:=preload("res://scripts/sundial.gd").new()
var river:=preload("res://scripts/jialing.gd").new()
var summit:=preload("res://scripts/summit.gd").new()
var rng := RandomNumberGenerator.new()

func setup(road, tex: Texture2D) -> void:
	panels = tex
	course = road.course
	add_child(sundial)
	add_child(river)
	add_child(summit)
	course.skyway=river.skyway
	river.build_roads(road.asphalt)
	road.asphalt.set_shader_parameter("posters",tex)
	city.set_shader_parameter("posters",tex)
	city.set_shader_parameter("bays",preload("res://assets/fleet/bays.png"))
	rng.seed = 737431
	for i in 8: districts.append(_block(i))
	for i in 3: pylons.append(_pylon(i))
	for i in 17: spans.append(G.place(self,"District%02d"%i,districts[i%8]))
	for i in 4: finishes.append(G.place(self,"Horizon%02d"%i,_gate(i)))
	var web := G.new()
	for i in range(-9,10):
		web.box(Vector3(1.65*i,13.,0.),Vector3(.095,26.,.095),PINK)
	for j in range(2,17):
		web.box(Vector3(0.,j*1.55,0.),Vector3(32.,.052,.076),GRAPE)
	grid = G.place(finishes[2],"Shutdown",web.mesh(matrix))
	var disk := G.new()
	const Induction=preload("res://scripts/induction.gd")
	Induction.rotor(disk,Vector3.ZERO,58.,14,3.6)
	var ring_mesh := disk.mesh(Induction.material())
	for i in 4: hoops.append(G.place(self,"TidalRing%02d"%i,ring_mesh))
	var drops := G.new()
	for i in 2920:
		var p := Vector3(rng.randf_range(-20.,20.),rng.randf_range(0.,24.),rng.randf_range(0.,65.))
		drops.quad(p,p+Vector3.RIGHT*.0001,p+Vector3(.0001,.0001,0),p+Vector3.UP*.0001,WHITE)
	rain = G.place(self,"RainVolume",drops.mesh(showers))
	rain.extra_cull_margin = 130.
	hide()

func _ring(m, center: Vector3, radius: float, width: float, color: Color, channel:=1, n:=72, start:=0., end:=TAU) -> void:
	n*=2
	for i in n:
		var a := lerpf(start,end,float(i)/n)
		var b := lerpf(start,end,float(i+1)/n)
		m.beam(center+Vector3(cos(a),sin(a),0.)*radius,center+Vector3(cos(b),sin(b),0.)*radius,width,color,channel)

func _gate(c: int) -> ArrayMesh:
	var m := G.new()
	var accent: Color = [GOLD,ICE,GRAPE,WHITE][c]
	for side: float in [-1.,1.]:
		for k in 4:
			var foot := Vector3(side*(14.4+3.*k),-8.,-k*3.)
			var tip := Vector3(side*(16.+k*6.),32.+float(3-k)*5.,-k*3.)
			m.beam(foot,tip,2.3,DARK,0,3.4)
			m.beam(foot+Vector3.BACK*1.85,tip+Vector3.BACK*1.85,.54,accent if k%2==0 else PINK)
			for j in 9:
				var pos := foot.lerp(tip,.21+j*.08)+Vector3.BACK*1.8
				m.casing(pos-Vector3.BACK*.16,Vector3(3.15,.61,.32),DARK)
				m.box(pos,Vector3(2.95,.15,.14),WHITE,1)
	match c:
		0:
			var p := Vector3(0,12,0)
			_ring(m,p,28.,3.2,DARK,0)
			for j in 4: _ring(m,p+Vector3.BACK*2.,26.6+j,.45,GOLD if j<2 else PINK)
			for i in 13:
				var y := 6.+i*1.48
				var w := sqrt(26.*26.-y*y)*2.
				m.box(p+Vector3(0,y,1),Vector3(w,.26+i*.071,.32),PINK.lerp(Color("ffdf68"),i/12.),1)
			for j in 48:
				var r := Vector3(cos(j*TAU/48.),sin(j*TAU/48.),0.)
				m.beam(p+r*30.,p+r*(32.+(j%3)*1.7),.32,GOLD)
		1:
			for j in 2:
				var p := Vector3(0,8,-j*24.)
				var r := 30.-j*8.
				_ring(m,p,r,3.,DARK,0)
				_ring(m,p+Vector3.BACK*2.,r-.96,.76,ICE)
				_ring(m,p+Vector3.BACK*2.,r+.96,.4,WHITE if j==0 else PINK)
				for k in 24:
					var f := Vector3(cos(k*TAU/24.),sin(k*TAU/24.),0.)
					m.beam(p+f*(r-3.),p+f*(r+4.),.8,PINK if k%4==0 else ICE)
		2:
			for z in [0.,-8.,-16.]:
				for side: float in [1.,-1.]:
					var top := Vector3(0,45,z)
					var foot := Vector3(side*28.,0.,z)
					m.beam(top,foot,3.8,DARK,0)
					m.beam(top+Vector3.BACK*2.,foot+Vector3.BACK*2.,.86,PINK if z==0. else GRAPE)
				m.box(Vector3(0,26,z),Vector3(35,1.45,1.4),WHITE,1)
		3:
			for i in 9:
				for side: float in [-1.,1.]:
					var p := Vector3(side*(22.+i*3.),0.,i*4.)
					m.beam(p,p+Vector3(side*14.,75.-i*5.,-8.),1.3,WHITE if i%2 else GOLD)
			_ring(m,Vector3(0,4.,-18.),42.,1.5,GOLD,1,96,-.05,PI+.05)
			_ring(m,Vector3(0,4.,-18.),45.,.35,WHITE,1,96,-.05,PI+.05)
	return m.mesh(paint)

func _pylon(c: int) -> ArrayMesh:
	var m := G.new()
	for side: float in [-1.,1.]:
		match c:
			0:
				for i in 5:
					var b := Vector3(side*(16.+i*3.),-4.,-i*3.)
					m.beam(b,b+Vector3(side*5.,12.+i*2.,0.),.36,PINK.lerp(GOLD,.25*i))
			1:
				var p := Vector3(side*32.,2.,0)
				const Induction=preload("res://scripts/induction.gd")
				Induction.rotor(m,p,12.8,8,1.04)
				for k in [-1.,1.]:
					var foot:=p+Vector3(k*4.,-14.,0)
					m.beam(foot+Vector3.DOWN*39.,foot+Vector3.UP*3.,1.6,Induction.TITANIUM,0,2.28)
					m.beam(foot,foot+Vector3(k*6.,6.,0),1.18,Induction.GASKET,0)
			2:
				for j in 3:
					var p := Vector3(18*side,0,-j*7.)
					m.beam(p+Vector3(5*side,-3,0),p+Vector3(-5*side,12,0),.58,GRAPE if j%2 else PINK)
					m.beam(p+Vector3(-5*side,12,0),p+Vector3(4*side,26,0),.26,WHITE)
	return m.mesh(preload("res://scripts/induction.gd").material() if c==1 else paint)

func sign_row(index: int, side: float) -> int:
	if side<0.: return 0 if index in [0,1,3,5,6] else -1
	return index%2 if index in [0,2,4,5,7] else -1

func sign_art(index: int, side: float, j: int) -> int:
	return (index+int(side>0)+j*2+int(index>3))%4

func _block(index: int) -> ArrayMesh:
	var m := G.new()
	var covered := index>=6
	for side: float in [-1.,1.]:
		for j in 2:
			var z := 12.5-25.*j
			var h := rng.randf_range(72.,185.)
			var x := 16.+rng.randf_range(0.,4.)
			var has_sign := j==sign_row(index,side)
			if has_sign: x=28.
			var accent := PINK if (index+j+int(side>0))%2 else ICE
			var other := PINK if accent==ICE else ICE
			var glass := Color(.7 if accent==PINK else .18,rng.randf(),rng.randf())
			m.box(Vector3(side*(x+12.),h*.5-16.,z),Vector3(24.,h,25.),glass)
			for k in 5:
				var ledge := Vector3(side*(x+.68),3.+k*6.,z)
				m.box(ledge,Vector3(2.84,.49,23.4),glass)
				for end in [-1.,1.]:
					m.box(ledge+Vector3(-side*1.38,-.45,end*10.7),Vector3(.26,.63,1.64),glass)
			# Set-back crowns, service shafts, air handlers and vertical curtain wall fins.
			var cornice:=h-16.
			m.box(Vector3(side*(x+14.),cornice+4.,z),Vector3(16.,9.,18.),glass)
			for k in 4:
				var px:=Vector3(side*(x+7.+k*3.51),cornice+9.3,z-5.6+k*3.1)
				m.box(px,Vector3(2.83,2.21,3.6),DARK)
				m.box(px+Vector3.UP*1.163,Vector3(2.97,.17,3.78),other,2)
			var mast:=Vector3(side*(x+11.),cornice+8.,z)
			m.beam(mast,mast+Vector3.UP*21.,.29,DARK,0)
			m.box(mast+Vector3.UP*21.,Vector3(.42,.52,.42),accent,1)
			for k in 11:
				var fin:=Vector3(side*(x-.293),h*.5-16.,z+(k-5)*2.36)
				m.box(fin,Vector3(.65 if k%3 else .97,h,.191),DARK)
				if k%3==0:
					m.box(fin-Vector3.RIGHT*side*.52,Vector3(.088,h,.077),other,2)
			for k in 3:
				var balcony:=Vector3(side*(x-.32),10.+21.*k,z)
				m.box(balcony,Vector3(2.18,1.01,16.),glass)
				m.box(balcony+Vector3.UP*.613,Vector3(2.42,.143,16.43),DARK)
				for unit in 6:
					m.box(balcony+Vector3(-side*.66,1.53,(unit-2.5)*2.19),Vector3(1.34,1.43,1.79),DARK)
			m.box(Vector3(side*54.,74.,z),Vector3(28,190,27),glass)
			m.box(Vector3(side*(x-.4),5.,z),Vector3(.95,12.,24.5),DARK)
			for strip in 3:
				var a := side*(x-1.15)
				m.box(Vector3(a,24+strip*21,z+10.-strip*1.25),Vector3(.37,56.+strip*16,.41),accent,2)
				m.box(Vector3(a,1.6+strip*.94,z),Vector3(.23,.18,24.7),accent if strip==0 else other,1)
			for f in 6:
				var y := 7.+f*12.
				m.box(Vector3(side*(x+2.),y,z),Vector3(6.6,.75,24.9),DARK)
				m.box(Vector3(side*(x-1.42),y+.2,z),Vector3(.35,.098,24.9),other,1)
			var sign := sign_art(index,side,j)
			if has_sign:
				var center := Vector3(side*20.6,12.7+(index%3)*2.6,z-1.)
				var right := Vector3(1.,0.,side*.70).normalized()
				var up := Vector3.UP
				var r := 8.25-.85*(index%3)
				var a := center-right*r-up*r
				var b := center+right*r-up*r
				var c := center+right*r+up*r
				var d := center-right*r+up*r
				# Leave a recess behind the panel; its front always faces traffic.
				a.x -= side*2.35
				b.x -= side*2.35
				c.x -= side*2.35
				d.x -= side*2.35
				m.quad(a,b,c,d,Color(float(sign%2),float(sign/2),.7),3)
				m.beam(a,b,.23,accent)
				m.beam(c,d,.19,other)
				m.beam(d,a,.16,accent)
				m.beam(b,c,.16,other)
			elif not covered:
				var p := Vector3(side*14.2,20.,z)
				m.box(p,Vector3(.74,27.,3.2),DARK)
				for k in 9:
					m.box(p+Vector3(-side*.43,2.7*k-10.,0.),Vector3(.19,1.7,2.3 if k%3 else 1.1),accent,2)
	if covered or index%3==1:
		var y := 19. if covered else 29.+index*3.
		m.box(Vector3(0.,y,0.),Vector3(66.,11.,50.2 if covered else 10.),Color(.25,.84,.7))
		m.box(Vector3(0.,y-5.6,4.),Vector3(42.,.26,1.),ICE,1)
		m.box(Vector3(0.,y-4.4,5.15),Vector3(44.,.18,.32),PINK,1)
	if covered:
		for j in 4:
			var z := 19.-j*12.5
			m.beam(Vector3(-13.,13.,z),Vector3(13.,13.,z),.48,WHITE)
			for side: float in [-1.,1.]:
				m.beam(Vector3(side*(Track.HALF+1.5),-.4,z),Vector3(side*(Track.HALF+1.5),13.,z),.43,ICE if j%2 else PINK)
				m.beam(Vector3(side*(Track.HALF+1.5),8.,z),Vector3(side*6.,13.,z),.23,PINK)
				m.box(Vector3(side*4.,13.15,0),Vector3(.31,.25,50.),ICE,1)
		if index==6:
			m.box(Vector3(0,49.,20.),Vector3(64.,70.,10.),Color(.73,.64,.5))
			for i in 8: m.box(Vector3(0,16.+i*.71,25.2),Vector3(48.-i*2.,.21,.3),PINK if i%3 else WHITE,1)
	return m.mesh(city)

func _layout(s: float) -> void:
	var base := floori(s/50.)-1
	if base==previous: return
	previous = base
	for j in spans.size():
		var span := spans[j]
		var idx := base+j
		var at := idx*50.+25.
		var chapter := course.link if course.link>=0 else course.city
		var x := at if course.link>=0 else at-chapter*Book.LENGTH
		span.hide()
		if get_parent().get_parent().events.protected_at(at): continue
		if chapter<0 or chapter==4 or course.custom_span(at) or course.city==0: continue
		if chapter==3:
			if x>=Book.FINISH-250. or j>12: continue
			var part := posmod(idx,6)
			span.mesh = districts[part]
		else:
			if course.kind(at)==Track.TUNNEL or x>Book.FINISH-300. or idx%(3 if chapter==0 else 2)!=0: continue
			span.mesh = pylons[chapter]
		var t := course.frame(at)
		t.basis = Basis(Vector3.UP,atan2(t.basis.z.x,t.basis.z.z))
		if chapter!=3: t.basis.x*=maxf(1.,course.half_width(at)/Track.HALF)
		span.transform = t
		span.show()

func prime() -> void:
	show()
	spans[0].transform = course.frame(1015.)
	rain.transform = course.frame(966.)
	finishes[2].transform = course.frame(1030.)
	for part in [spans[0],rain,finishes[2],grid]: part.force_update_transform()

func reset_view() -> void:
	hide()
	previous = -10000
	last_bolt = -1
	light = 0.

func advance(s: float, speed: float, time: float, hud, sky, road) -> void:
	show()
	_layout(s)
	sundial.advance(course,s,time)
	summit.advance(course,s,time)
	for i in finishes.size():
		var at := Book.FINISH if course.link>=0 else Book.LENGTH*i+Book.FINISH
		var gap := at-s
		finishes[i].visible = i==maxi(course.city,course.link) and gap>-45. and gap<825.
		if finishes[i].visible: finishes[i].transform = course.frame(at)
	var scene_s:=course.scenery(s)
	matrix.set_shader_parameter("lit",1.-smoothstep(29828.,29851.,scene_s))
	for i in hoops.size():
		var pos := floori(s/405.)+i
		var at := float(pos)*405.+140.
		var gap := at-s
		var hoop := hoops[i]
		hoop.visible = course.city==1 and at>=14600. and at<19200. and gap> -25. and gap<765. and not course.custom_span(at)
		if hoop.visible:
			var rise := smoothstep(32.,356.,gap)
			var f := course.frame(at)
			var side := -1. if pos%2==0 else 1.
			hoop.transform = f.translated_local(Vector3(side*rise*83.,68.-rise*112.+sin(time)*3.,0.)).rotated_local(Vector3.RIGHT,.43*side).rotated_local(Vector3.BACK,time*.27)
	var water := Book.storm(scene_s)
	var thunder_time := time+2.5
	var pulse := fmod(thunder_time,8.4)
	light = water*(exp(-pulse*9.)+.82*exp(-absf(pulse-.21)*32.)+.34*exp(-absf(pulse-.52)*21.))
	if course.freight and course.moving(s): light*=.13
	var cycle := floori(thunder_time/8.4)
	if water>.25 and pulse>.34 and pulse<.6 and cycle!=last_bolt:
		last_bolt = cycle
		Audio.play_once(&"thunder")
	road.asphalt.set_shader_parameter("wet",water)
	road.asphalt.set_shader_parameter("bolt",light)
	sky.storm(water,light,scene_s,course.city==3 and s<course.outer_start)
	var haze:Color=sky.environment.fog_light_color.srgb_to_linear()*sky.environment.fog_light_energy
	city.set_shader_parameter("haze",Vector3(haze.r,haze.g,haze.b))
	river.advance(course,s,sky,road.center.origin,light,time)
	var shelter := Track.window(scene_s,37054.,37080.,37120.,37147.)
	hud.lens.set_shader_parameter("rainfall",water*(1.-.78*shelter))
	hud.lens.set_shader_parameter("bolt",light)
	rain.visible = water>.001
	if not rain.visible: return
	city.set_shader_parameter("clock",time)
	city.set_shader_parameter("thunder",light)
	rain.transform = course.frame(s)
	showers.set_shader_parameter("travel",fposmod(s,65.))
	showers.set_shader_parameter("clock",time)
	showers.set_shader_parameter("speed",speed/142.)
	showers.set_shader_parameter("density",water*(1.-.9*shelter))
	showers.set_shader_parameter("lightning",light)
