extends Node3D
const G=preload("res://scripts/geometry.gd")
const Forms=preload("res://scripts/night_forms.gd")
const Track=preload("res://scripts/track.gd")
const Route=Track.Night
const MIST:=[Color("873362"),Color("936894"),Color("142a67"),Color("783758"),Color("471552"),Color("392c78"),Color("433476"),Color("992b40"),Color("a23924")]
var n
var g
var f:=Forms.new()
var herd:=preload("res://scripts/night_herd.gd").new()
var space:=preload("res://scripts/night_cosmos.gd").new()
var hangar:=preload("res://scripts/night_hangar.gd").new()
var music:=preload("res://scripts/night_prism.gd").new()
var river:=preload("res://scripts/night_river.gd").new()
var relay:=preload("res://scripts/night_relay.gd").new()
var race:=-1
var pool:Array[MeshInstance3D]=[]
var previous_anim:=PackedVector4Array()
var used:=0
var previous:=0
var points:=PackedVector3Array()
var axes:Array[Basis]=[]
var u:=0.
var clock:=0.
var shade:=0.
var hero:=0.
var density:Texture2D
var tint:=Vector3.ZERO
var tune:=Vector4.ZERO
var line:=Vector4.ZERO
var flight:=0.
var drawn:=false
var camera_swivel:=0.

func setup(night) -> void:
	n=night
	g=n.g
	name="District"
	density=g.events.horizons.sea.get_shader_parameter("density")
	g.sky.dusk.set_shader_parameter("night_clouds",density)
	f.setup(density)

func _reset_sky() -> void:
	g.sky.floor_grid.show()
	for group in [g.sky.towers,g.sky.ridges]:
		for layer in group: layer.show()
	g.sky.dusk.set_shader_parameter("night_sky",Vector4.ZERO)
	g.road.asphalt.set_shader_parameter("finale",Vector4.ZERO)
	g.road.asphalt.set_shader_parameter("night_trace",Vector4.ZERO)

func reset() -> void:
	race=n.race
	_reset_sky()
	used=0
	_end()
	drawn=true
	if race<0 or DisplayServer.get_name()=="headless": return
	f.common()
	if race==0: f.rooftops()
	if race==1: herd.build(f)
	if race==3: hangar.build(f)
	var ink:Color=Route.TINT[race].srgb_to_linear()
	tint=Vector3(ink.r,ink.g,ink.b)*1.43
	var fog:Color=MIST[race].srgb_to_linear()
	f.coat.set_shader_parameter("colour",tint)
	f.coat.set_shader_parameter("mist",Vector3(fog.r,fog.g,fog.b))
	g.road.asphalt.set_shader_parameter("signature",tint)
	if race<8: _survey()
	if race in [1,2,3,7]: _distant_road()
	if race in [2,6,7,8]:
		space.build(self)
		f.stone.set_shader_parameter("colour",tint)
		f.stone.set_shader_parameter("mist",Vector3(fog.r,fog.g,fog.b))
	if race in [4,5]: music.build(self)
	if race==6: river.build(self)
	if race in [7,8]: relay.build(self)
	show()

func _survey() -> void:
	# Index the permanent set as well as the moving road. The far side of
	# the loop is visible long after its station left the live hull cache.
	var count:=int(10200./Track.STEP)+1
	points.resize(count)
	axes.resize(count)
	points[0]=Vector3.ZERO
	axes[0]=Basis.IDENTITY
	for j in range(1,count):
		var s:=j*Track.STEP
		var turn:=Track.Dusk.sample(Route.HEAD[race],Route.local(race,s))
		axes[j]=Route.basis_at(race,s,turn)
		points[j]=points[j-1]-(axes[j].z+axes[j-1].z).normalized()*Track.STEP

func pose(at:float,x:=0.,y:=0.) -> Transform3D:
	var i:=clampi(floori(at/Track.STEP),0,axes.size()-2)
	var a:=clampf(at/Track.STEP-i,0.,1.)
	var base:=Transform3D(axes[i].slerp(axes[i+1],a),points[i].lerp(points[i+1],a))
	return base.translated_local(Vector3(x,y,maxf(0.,-at)))

func _anchor(at:float) -> Transform3D:
	var p:=pose(at)
	p.basis=Basis(Vector3.UP,atan2(p.basis.z.x,p.basis.z.z))
	return p

# A coarse continuation below the streamed driving surface keeps the next
# rise in silhouette even when the full-detail deck is a kilometre away.
func _distant_road() -> void:
	var key:="horizon%d_"%race
	if f.batch.has(key+"0"):return
	for i in 101:
		var m:=G.new()
		for j in 10:
			var s:=100.*i+10.*j
			if Route.arc(race,s+5.).y>0.:continue
			var p:=pose(s,0.,-1.1)
			var q:=pose(s+10.,0.,-1.1)
			var r:=p.basis.x*Route.width(race,s)
			var w:=q.basis.x*Route.width(race,s+10.)
			m.quad(p.origin-r,p.origin+r,q.origin+w,q.origin-w,Forms.IRON,0)
			for side:float in Forms.SIDES:
				m.beam(p.origin+r*side,q.origin+w*side,.64,Route.TINT[race],1)
		if not m.vertices.is_empty():f.add(key+str(i),m)

func _distance() -> void:
	var key:="horizon%d_"%race
	for j in range(maxi(0,floori((u+870.)/100.)),mini(101,ceili((u+3510.)/100.))):
		var id:=key+str(j)
		if f.batch.has(id): place(id,Transform3D.IDENTITY)

func place(id:StringName,at:Transform3D,animation:=Vector4.ZERO,override:Material=null) -> MeshInstance3D:
	if used>=pool.size():
		var part:=MeshInstance3D.new()
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(part)
		pool.append(part)
		previous_anim.append(Vector4.ZERO)
	var m:=pool[used]
	used+=1
	if m.mesh!=f.batch[id]: m.mesh=f.batch[id]
	if m.material_override!=override: m.material_override=override
	m.transform=at
	if previous_anim[used-1]!=animation:
		m.set_instance_shader_parameter("anim",animation)
		previous_anim[used-1]=animation
	m.show()
	return m

func _end() -> void:
	for i in range(used,previous): pool[i].hide()
	previous=used

func _signals() -> void:
	line=Vector4.ZERO
	var marks:Array=n.BEATS[n.mode]
	if n.cursor>=marks.size(): return
	var k:int=n.cursor
	var mark:Vector3=marks[k]
	if n.timed(): return
	var gap:=mark.x-u
	if gap-mark.z>1140.: return
	line=Vector4(gap,mark.y,mark.z,1. if k%2==0 else -1.)
	if race==0:
		place(&"fuse",pose(mark.x,mark.y).rotated_local(Vector3.UP,.21*sin(clock*5.)))
	if race==2:
		place(&"minus" if mark.y<0. else &"plus",pose(mark.x,mark.y))
	if mark.z>0. and race!=7:
		var first:=maxi(0,ceili((u-(mark.x-mark.z)-8.)/31.))
		for j in range(first,ceili(mark.z/31.)):
			var s:=mark.x-mark.z+31.*j
			if s-u>430.: break
			var y:=Route.lift(race,s)
			var x:float=n.line(mark,s,k)
			var v:=pose(s,x,y+.16)
			place(&"dart",v)

func _launches() -> void:
	for jump:Vector3 in Route.FLIGHTS[race]:
		if u<jump.x-980. or u>jump.x+jump.y+25.: continue
		if u<jump.x+30.: place(&"lip",pose(jump.x-9.,0,.13))
		place(&"lip",pose(jump.x+jump.y+9.,0,.13))
		for i in 2:
			var axis:=pose(jump.x+jump.y+26.+i*12.,0,-.2)
			place(&"aura",axis.scaled_local(Vector3(18.,15.,7.)))

func _sky() -> void:
	shade=smoothstep(-1160.,70.,u)
	if race<8:
		var strength:=shade
		if race in [2,3,7]: strength=maxf(strength,.36*smoothstep(-26000.,-21400.,u))
		g.sky.dusk.set_shader_parameter("night_sky",Vector4(race+1,u,strength,n.pulse))
		var open:=shade<.92
		if drawn!=open or u<0.:
			drawn=open
			g.sky.floor_grid.visible=open
			for group in [g.sky.towers,g.sky.ridges]:
				for layer in group: layer.visible=open
		if race==2: g.sky.environment.fog_density*=1.-.69*shade
		if race==6 and u>800.:
			var immersion:=Track.window(u,970.,1840.,5930.,6650.)
			g.vistas.rain.visible=immersion<.84
			g.hud.lens.set_shader_parameter("rainfall",1.-immersion)
			var depth:=Track.window(u,1790.,3280.,5360.,6270.)
			g.sky.environment.fog_light_color=Color("462464").lerp(Color("1c1759"),depth).lerp(Color("0fddec"),n.pulse*.21)
			g.sky.environment.fog_density=.0016+.0023*immersion
		if race==4: g.sky.environment.fog_density*=1.-.47*shade
	else: shade=1. if n.special else 0.
	hero=n.pulse
	tune=g.halo.response if g.halo.enabled and g.halo.live else Vector4.ZERO
	f.coat.set_shader_parameter("beat",tune)
	f.coat.set_shader_parameter("showtime",Vector4(clock,u,n.pulse,race))
	f.echo.set_shader_parameter("clock",clock)
	g.road.asphalt.set_shader_parameter("finale",Vector4(race+1,u,shade,n.pulse))

func advance() -> void:
	if race<0 or DisplayServer.get_name()=="headless": return
	used=0
	u=n.u if is_finite(n.u) else -1.
	clock=g.world_time
	line=Vector4.ZERO
	_sky()
	if race<8 and u>=-1400.:
		position=g.road.course.frame(n.origin).origin if u<0. else g.road.center.origin-pose(u).origin
		_launches()
		_signals()
		if race in [1,2,3,7]: _distance()
		match race:
			0: _stadium()
			1: herd.advance(self)
			2: space.advance(self)
			3: hangar.advance(self)
			4: music.concert(self)
			5: music.corridor(self)
			6: river.advance(self)
			7: relay.advance(self)
	elif race==8:
		position=g.road.center.origin
		relay.combat(self)
	elif race==0:
		position=Vector3.ZERO
		_prologue(g.distance)
	elif race==1:
		position=Vector3.ZERO
		herd.hint(self,g.distance)
	elif race==2:
		position=Vector3.ZERO
		space.hint(self,g.distance)
	elif race==3:
		position=Vector3.ZERO
		hangar.hint(self,g.distance)
	elif race in [4,5]:
		position=Vector3.ZERO
		music.hint(self,g.distance)
	elif race==6:
		position=Vector3.ZERO
		river.hint(self,g.distance)
	elif race==7:
		position=Vector3.ZERO
		relay.hint(self,g.distance)
	g.road.asphalt.set_shader_parameter("night_trace",line)
	_end()

func _fire(p:Vector3,t:float,r:float,blue:=0.) -> void:
	if t<=0. or t>1.23: return
	place(&"fire",Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*r),p),Vector4(t,1.2,1.08,blue))

const DISPLAYS:=[10395.,16280.,23400.]

func fireworks_in_view(s:float) -> bool:
	for mark:float in DISPLAYS:
		if mark-s<100. or mark-s>720.: continue
		for k in 4:
			var age:=fposmod(clock*.72-.18*k,2.89)
			if age>.08 and age<1.12: return true
	return false

func _prologue(s:float) -> void:
	for i in DISPLAYS.size():
		var mark:float=DISPLAYS[i]
		var gap:=mark-s
		if gap< -115. or gap>1120.:continue
		var center:Transform3D=g.road.course.frame(mark+147.)
		var side:=1. if i==1 else -1.
		var arch:=center.translated_local(Vector3(37.*side,62.,0.))
		place(&"swarm",arch.rotated_local(Vector3.UP,.36*sin(clock*.73)))
		if gap>720.: continue
		for k in 4:
			var offset:=Vector3(side*(71.+k*32.),86.+k*19.,-k*44.)
			_fire(center*offset,fposmod(clock*.72-.18*k,2.89),47.+k*7.,1. if k==1 else .0)

func _stadium() -> void:
	var start:=maxi(0,floori((u-345.)/125.))
	for i in range(start,mini(77,ceili((u+1230.)/125.))):
		var at:=i*125.+53.
		var mid:=_anchor(at)
		place("roof%d"%(i%4),mid)
		if i%6==0 and i>0 and at<8250.: place(&"crown",pose(at,0,-.85))
	if n.pulse>0. and n.hit_id>=0:
		var age:float=(1.-n.pulse)/.58
		var launch:=int(n.hit_id)
		var lateral:float=signf(n.BEATS[0][launch].y)
		if lateral==0.: lateral=1.
		for k in 6:
			var local:=float(n.BEATS[0][launch].x)+251.+47.*k
			var side:=(-1. if k%2 else 1.)*lateral
			var p:=pose(local,side*(70.+k*14.),65.+k*7.).origin
			_fire(p,age-.087*k,63.+6.2*k,1. if (launch+k)%4==3 else 0.)
	for j in 2:
		var at:=4170.+j*4190.
		if at-u>1220. or at-u< -230.: continue
		var frame:=_anchor(at)
		var lev:=66.+9.*sin(clock*1.23)
		var turn:=.34*sin(clock*.75)
		var scale_ship:=1.3+.24*hero+.14*tune.x
		place(&"swarm",frame.translated_local(Vector3(0,lev,0)).rotated_local(Vector3.UP,turn).scaled_local(Vector3.ONE*scale_ship))
	for j in 6:
		var at:=8180.+j*183.
		if at-u<30. or at-u>1140.: continue
		var side:=1. if j%2==0 else -1.
		_fire(pose(at,side*(104.+sin(j*5.)*24.),84.+j*13.).origin,fposmod(clock*.79+j*.333,1.64),59.+j*7.,.26 if j%2 else 0.)
