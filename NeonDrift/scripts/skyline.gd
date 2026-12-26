extends WorldEnvironment
const Geo = preload("res://scripts/geometry.gd")
const Track = preload("res://scripts/track.gd")
var floor_grid: MeshInstance3D
var layers: Array[ShaderMaterial] = []
var last_palette := Vector3.ZERO
var random := RandomNumberGenerator.new()
var dusk := Geo.paint(preload("res://shaders/dusk.gdshader"))
var grid := Geo.paint(preload("res://shaders/grid.gdshader"))
var towers: Array[MeshInstance3D] = []
var ridges: Array[MeshInstance3D] = []

func _ready() -> void:
	random.seed = 81722
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("290f42")
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 4.0
	env.glow_enabled = true
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.glow_intensity = 0.81
	env.glow_strength = 1.0
	env.glow_hdr_threshold = 0.79
	env.glow_hdr_scale = 1.75
	env.glow_bloom = 0.008
	env.glow_normalized = true
	for i in 7:
		env.set_glow_level(i, [0.55,0.85,0.70,0.52,0.34,0.18,0.08][i])
	env.fog_enabled = true
	env.fog_density = 0.0045
	env.fog_light_color = Color("883181")
	env.fog_light_energy = 0.86
	env.fog_sky_affect = 0.0
	environment = env
	var background := QuadMesh.new()
	background.size = Vector2(2,2)
	# Clear the far plane before alpha sprites, even when the eye is far
	# behind the ship and the sky quad has a closer sorting origin.
	dusk.render_priority = -125
	background.material = dusk
	var dome := Geo.place(self, "SolarHorizon",background)
	dome.extra_cull_margin = 1200
	var ground := PlaneMesh.new()
	ground.size = Vector2(4600, 2100)
	ground.material = grid
	floor_grid = Geo.place(self, "Lattice",ground)
	floor_grid.position = Vector3(0,-3.8,-950)
	layers = [grid,dusk]
	for i in 2:
		_build_range(i)
		_build_city(i)
		towers[i].scale = Vector3.ONE*5.8
		ridges[i].scale = Vector3.ONE*2.65

func _build_range(layer: int) -> void:
	var batch := Geo.new()
	var mat := Geo.paint(preload("res://shaders/ridge.gdshader"))
	layers.append(mat)
	mat.set_shader_parameter("layer",float(layer))
	var depth := 455.0+layer*310
	var last := PackedVector3Array()
	for row in 9:
		var points := PackedVector3Array()
		for i in range(-78,79):
			var x := (i+random.randf_range(-.39,.39))*.020
			var z := depth*(1.0-row*.033+random.randf_range(-.013,.013))
			var peaks := .124+.078*sin(x*14+layer*5)+.048*cos(x*37-layer)+random.randf_range(-.033,.036)
			var valley := smoothstep(.064,.49,absf(x))
			var height := (.007+(peaks*.75+layer*.061)*valley+layer*.008)*depth*(1.0-row*.138)
			points.append(Vector3(x*depth,height,-z))
		if row:
			for i in points.size()-1:
				var color := Color(random.randf(),float(row-1)/8.,0)
				batch.triangle(last[i],points[i],points[i+1],color,0,Vector2.ZERO,Vector2.RIGHT,Vector2.DOWN)
				color.r = random.randf()
				batch.triangle(last[i],last[i+1],points[i+1],color,0,Vector2.ZERO,Vector2.RIGHT,Vector2.DOWN)
		last = points
	ridges.append(Geo.place(self,"Range%d" % layer,batch.mesh(mat)))

func _build_city(layer: int) -> void:
	var batch := Geo.new()
	var mat := Geo.paint(preload("res://shaders/metro.gdshader"))
	mat.set_shader_parameter("bays",preload("res://assets/fleet/bays.png"))
	layers.append(mat)
	for side in [-1.0,1.0]:
		for i in 115:
			var depth := random.randf_range(133,192)+layer*120
			var angle := random.randf_range(.048,1.53)
			var x: float = angle*depth*side
			var size := random.randf_range(2.0,7.0)
			var height := depth*random.randf_range(.034,.178)*smoothstep(.08,.38,angle)
			height = height*(.59+.37*cos(angle*13.0+layer*2.0+side)) + 5.0
			var color := Color(random.randf(),random.randf(),0)
			batch.box(Vector3(x,height*.5-2,-depth),Vector3(size,height+4,size),color)
			if height>7.5:
				if i%3==0:
					for j in 3:
						var tier := size*(1.11-j*.053)
						batch.box(Vector3(x,height*(.84+.057*j),-depth),Vector3(tier,.27,tier),color)
				var extent:=Vector3(size*.76,1.21+size*.25,size*.71)
				batch.box(Vector3(x,height+extent.y*.41,-depth),extent,color)
				var crown:=Vector3(x+size*.06,height+extent.y-.16,-depth)
				batch.box(crown,Vector3(size*.455,1.79,size*.51),color)
				batch.box(crown+Vector3.UP*.961,Vector3(.7,.29,.78),color)
				if i%4==2:
					batch.box(crown+Vector3.UP*1.92,Vector3(.093,3.39,.093),color)
					batch.box(crown+Vector3.UP*3.67,Vector3(.149,.179,.149),color,1)
				for k in [-1.,1.]:
					batch.box(Vector3(x+size*.43*k,height*.5,-depth+size*.504),Vector3(.16,height,.21),color)
				batch.box(Vector3(x,height*.77,-depth),Vector3(size*1.07,.16,size*1.07),color)
			if height > 11.0 and i%3 == 0:
				batch.box(Vector3(x,height,-depth),Vector3(size*.45,3,size*.53),color)
				batch.box(Vector3(x,height+3,-depth),Vector3(.22,5,.22),color,1)
				batch.box(Vector3(x,height+5.65,-depth),Vector3(.46,.44,.46),Color.RED,1)
				batch.box(Vector3(x-size*.34,height*.73,-depth+size*.5),Vector3(.31,height*.44,.22),color,1)
	towers.append(Geo.place(self,"District%d" % layer,batch.mesh(mat)))

func advance(distance: float, elapsed: float, fov: float, course: Track, center: Transform3D) -> void:
	var color := course.colors(distance)
	var tunnel := course.light(distance)
	var abyss := course.depth(distance)
	var yaw := -center.basis.z.x
	if color != last_palette:
		for layer in layers:
			layer.set_shader_parameter("palette",color)
		environment.fog_light_color = Color("883181")*color.x+Color("17206f")*color.y+Color("7026be")*color.z
		last_palette = color
	environment.glow_intensity = color.dot(Vector3(.71,.69,.73))+tunnel*.04
	environment.fog_density = color.dot(Vector3(.0045,.0031,.0048))+tunnel*.0021
	environment.tonemap_exposure = 1.-tunnel*.26-.127*color.y
	floor_grid.position.y = course.sea_height(distance,center.origin.y)-abyss*46.
	var valley:=Track.window(distance,3300.,3540.,5630.,6960.) if course.city==0 else 0.
	valley=maxf(valley,smoothstep(-980.,160.,course.finale(distance)))
	floor_grid.position.y-=valley*1060.
	environment.fog_density*=1.-.47*valley
	grid.set_shader_parameter("phase",course.ground_phase(center.origin))
	grid.set_shader_parameter("abyss",abyss)
	grid.set_shader_parameter("clock",elapsed)
	dusk.set_shader_parameter("parallax",yaw*.15)
	dusk.set_shader_parameter("clock",elapsed)
	dusk.set_shader_parameter("zoom",lerpf(1.0,tan(deg_to_rad(fov)*.5)/.85,.67))
	for i in 2:
		var phase := distance * (.0028-i*.0012)
		var clouds:=course.level(distance,true)/46. if course.delta>0. else 0.
		# The summit faces down into the valley. Keep the original horizon
		# meshes below its cloud floor until the cockpit levels out in town.
		towers[i].position.y=-clouds*218.-valley*1320.
		ridges[i].position.y=-clouds*326.-valley*1510.
		towers[i].position.z = (1.0-cos(phase))*(33.0-i*14)
		towers[i].position.x = sin(phase)*23.+yaw*123.
		ridges[i].position.z = (1.0-cos(phase*.6))*26.0
		ridges[i].position.x = sin(phase*.68)*15.+yaw*163.

func storm(water: float, light: float, s: float, river_view:=true) -> void:
	dusk.set_shader_parameter("storm",water)
	dusk.set_shader_parameter("bolt",light)
	dusk.set_shader_parameter("reveal",smoothstep(39400.,39850.,s))
	var base := Color("883181")*last_palette.x+Color("17206f")*last_palette.y+Color("7026be")*last_palette.z
	environment.fog_light_color = base.lerp(Color("123061").lerp(Color("dceeff"),minf(1.,light)),water)
	var river:=Track.window(s,34800.,35150.,39300.,39650.) if river_view else 0.
	grid.set_shader_parameter("river",river)
	dusk.set_shader_parameter("river",river)
	environment.fog_light_color=environment.fog_light_color.lerp(Color("432385"),river*.68*(1.-minf(1.,light)))
	for i in 2:
		ridges[i].scale.y=lerpf(2.65,1.08,river)
		towers[i].scale.y=lerpf(5.8,4.45,river)
	environment.fog_density = lerpf(environment.fog_density,lerpf(.0085,.0036,river),water)
	environment.tonemap_exposure += light*.09
