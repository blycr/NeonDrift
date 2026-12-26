extends Node3D
const Track=preload("res://scripts/track.gd")
const G=preload("res://scripts/geometry.gd")
const Art=preload("res://scripts/horizon_art.gd")
var game
var art:=Art.new()
var wreck:Array[MeshInstance3D]=[]
var arches:Array[MeshInstance3D]=[]
var drums:Array[MeshInstance3D]=[]
var discs:Array[MeshInstance3D]=[]
var spindle:Array[MeshInstance3D]=[]
var roof:Array[MeshInstance3D]=[]
var racers:Array[MeshInstance3D]=[]
var ramps:Array[MeshInstance3D]=[]
var glass:=G.paint(preload("res://shaders/moonglass.gdshader"))
var sea:=G.paint(preload("res://shaders/stratus.gdshader"))
var mist:MeshInstance3D
var phantom:=Node3D.new()
var clock:=0.
var weather:=0.
var eclipse:=0.
var current:=0
var intensity:=0.
var signed_exit:=0
var illuminated:=0
var at_start:=false
var pulse:=0.
var ceiling:=0.
var approach:=0.
var last_voice:=-1

func _batch(list:Array[MeshInstance3D],label:String,mesh:Mesh,n:int,shadow:=false) -> void:
	for i in n:
		var part:=G.place(self,label+str(list.size()),mesh)
		if shadow: part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		list.append(part)

func setup(root) -> void:
	game=root
	_batch(wreck,"Fracture",art.leaf(),36,true)
	_batch(arches,"CrossBrace",art.vault(),8,true)
	for ink in [Art.FIRE,Art.MINT,Art.VIOLET]:
		_batch(drums,"Arcology",art.spindle(ink),5,true)
		_batch(discs,"Iris",art.bearing(15.6,ink,10,.82),4,true)
	_batch(spindle,"Orrery",art.bearing(32.,Art.VIOLET,18,1.38),5,true)
	var panel:=PlaneMesh.new()
	panel.size=Vector2(25.2,50.08)
	panel.material=glass
	glass.set_shader_parameter("film",preload("res://assets/fleet/film.png"))
	_batch(roof,"Zenith",panel,18)
	var girder:=art.underside()
	for p in roof: G.place(p,"Keel",girder)
	for i in 9:
		# Twin 0 follows the pilot. Twins 1..5 follow actual grid slots 0..4.
		var slot:int=i-1 if i>0 and i<=game.traffic.FIELD else i%game.traffic.FIELD
		var paint:Color=game.traffic.COLORS[slot]
		var shell:Mesh=game.traffic.art.GRID[slot] if i>0 else game.traffic.art.designs[&"racer"]
		var craft:=G.place(self,"Twin"+str(i),shell)
		craft.set_instance_shader_parameter("livery",paint)
		G.place(craft,"Jet",game.traffic.art.contrail(paint)).position.z=2.1
		racers.append(craft)
	for side:float in [-1.,1.]: _batch(ramps,"Approach",art.chute(side),1)
	var layer:=PlaneMesh.new()
	layer.size=Vector2(2200.,2200.)
	layer.subdivide_width=232
	layer.subdivide_depth=232
	layer.material=sea
	var field:=FastNoiseLite.new()
	field.noise_type=FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	field.frequency=.017
	field.fractal_octaves=5
	var noise:=field.get_seamless_image(384,384)
	noise.generate_mipmaps()
	sea.set_shader_parameter("density",ImageTexture.create_from_image(noise))
	mist=G.place(self,"Inversion",layer)
	add_child(phantom)
	var skin:ShaderMaterial=game.eclipse.art.hull
	for piece in [preload("res://assets/fleet/carapace.res"),preload("res://assets/fleet/iris.res"),preload("res://assets/fleet/corona.res")]:
		G.place(phantom,"Veil",piece).material_override=skin
	for side:float in [-1.,1.]:
		var arm:=G.place(phantom,"Crescent",preload("res://assets/fleet/pinion.res"))
		arm.material_override=skin
		arm.transform=Transform3D(Basis.IDENTITY.scaled(Vector3(side,1.,1.)),Vector3.ZERO)
	var orb:=SphereMesh.new()
	orb.radius=4.45
	orb.height=8.9
	orb.material=game.eclipse.art.heart
	G.place(phantom,"Eye",orb).position.z=11.
	clear()

func clear() -> void:
	hide()
	if current==game.events.RALLY: game.traffic.close_relay()
	current=0
	weather=0.
	eclipse=0.
	intensity=0.
	pulse=0.
	game.road.asphalt.set_shader_parameter("outlook",Vector4.ZERO)
	game.sky.dusk.set_shader_parameter("weather",Vector2.ZERO)

func begin(e) -> void:
	for batch in [wreck,arches,drums,discs,spindle,roof,racers,ramps]:
		for node in batch: node.hide()
	mist.hide()
	phantom.hide()
	current=e.kind
	clock=0.
	at_start=false
	illuminated=0
	signed_exit=0
	last_voice=-1
	ceiling=0.
	show()

# Stations are relative to the same 50 m rebase as the player's deck.
func _mark(at:float,s:float,x:=0.,arm:=0.,settled:=false) -> Transform3D:
	var pivot:=maxf(at,s-36.)
	var frame:Transform3D=game.road.course.frame(pivot,x,arm,settled)
	return frame.translated_local(Vector3.BACK*(pivot-at))

func step(events,e,old:float,s:float,dt:float) -> void:
	clock+=dt
	var d:float=s-e.start
	approach=d
	var length:float=e.length
	intensity=Track.window(d,-400.,-50.,length-115.,length+53.)
	var entry:=d>=0. and not at_start
	if entry: at_start=true
	if last_voice<0 and d>=-507.:
		Audio.play_once(&"overflight",-7.)
		if current==events.RALLY: game.traffic.open_relay(e)
		last_voice=0
	if entry: Audio.play_once(&"thunder" if current in [events.FALL,events.OMEN] else &"resonate",-4.)
	events.accent=Art.MINT
	match current:
		events.FALL:
			events.accent=Art.FIRE
			events.hint="高架解体  ·  沿青线下潜" if d<0. else "下城  ·  稳住航向"
			_fall(e,d,s)
		events.PLAZA:
			_plaza(events,e,d,old,s,entry)
		events.RALLY:
			events.hint="双侧汇流  ·  中线畅通" if d<0. else "车队交汇  ·  贴尾借流"
			events.matching=game.traffic.draft_source!=null and game.traffic.draft_source in game.traffic.visitors
			for j in 2:
				ramps[j].show()
				ramps[j].transform=_mark(e.start+length*.14,s)
			if d>=-120. and last_voice==0:
				Audio.play_once(&"overflight",1.)
				last_voice=1
		events.MIRROR:
			events.hint="镜像公路  ·  上下同轨"
			_mirror(e,s,d)
		events.CLOUDS:
			events.hint="云海破晓"
			weather=Track.window(d,-200.,length*.31,length*.71,length+42.)
			mist.visible=weather>.001
			mist.position=game.road.center.origin+Vector3(0.,-9.-17.*weather,-220.)
			sea.set_shader_parameter("wind",Vector2(s*.0014,weather))
			_terraces(e,s,d)
		events.OMEN:
			events.hint="蚀日余波  ·  磁场干扰"
			events.accent=Art.ROSE
			_omen(e,d,s,old)
	if d>length-42.: events.hint=""
	game.road.asphalt.set_shader_parameter("outlook",Vector4(current,d,intensity,clock))
	if current in [events.CLOUDS,events.OMEN]: game.sky.dusk.set_shader_parameter("weather",Vector2(weather,eclipse))

func _fall(e,d:float,s:float) -> void:
	var track=game.road.course
	var total:float=e.length
	if d>total*.34 and last_voice==0:
		game.pilot.spring_speed=-1.7
		Audio.play_once(&"landing",-1.)
		last_voice=1
	for i in wreck.size():
		var side:=1. if i%2 else -1.
		var section:=floori(i*.5)
		var at:float=e.start+section*25.+13.
		var part:=wreck[i]
		part.visible=at>s-25. and at<s+541. and at<e.end()-15.
		if not part.visible: continue
		var drop:=1.-smoothstep(4.,155.,at-s+sin(i*8.4)*23.)
		var age:=drop*drop
		var frame:=_mark(at,s)
		var distance:=side*(16.8+age*(13.+sin(i*9.)*6.))
		var height:float=-track.level(at)
		frame.origin.y+=7.+height*.36-32.*age+sin(i*4.)*drop*9.
		part.transform=Transform3D(Basis.from_euler(Vector3(.65*drop*cos(i),side*.32*age,side*drop*(2.1+.8*sin(i)))),frame.origin+Vector3.RIGHT*distance)
	for j in arches.size():
		var at:float=e.start+e.length*(.27+.055*j)
		arches[j].visible=at>s-24. and at<s+510.
		if arches[j].visible: arches[j].transform=_mark(at,s,0.,0.,true)
	_terraces(e,s,d)

func _terraces(e,s:float,d:float) -> void:
	for i in drums.size():
		var side:=1. if i%2 else -1.
		var pos:float=e.start+e.length*(.04+i*.065)
		var part:=drums[i]
		part.visible=pos>s-42. and pos<s+608.
		if not part.visible: continue
		var h:=14.+26.*sin(i*9.)
		var flank:=51.+23.*(i%3)
		if current==game.events.CLOUDS:
			h-=34.
			flank+=35.
		if current==game.events.PLAZA:
			var span:Vector4=game.road.course.joint(pos,true)
			flank+=absf(span.x)+38.
			h+=span.y*.35
		var p:=_mark(pos,s,side*flank,0.,true).origin
		part.position=p+Vector3.UP*h
		part.rotation.y=clock*.063*(1. if i%2 else -1.)
		part.scale=Vector3.ONE*(.89+.15*(i%3))

func _plaza(events,e,d:float,old:float,s:float,entry:bool) -> void:
	var course=game.road.course
	var x:float=game.pilot.lateral
	var arm:float=course.branch(s,x)
	if entry:
		signed_exit=int(arm)
		game.arcade.event.emit(&"scene",[&"left",&"middle",&"right"][signed_exit+1],s,x,0.)
		Audio.play_once(&"slingshot",-3.)
	var labels:=["云顶环廊  ·  加速","中层  ·  直穿天井","下城船坞  ·  补给"]
	events.hint="左上升   ·   中直行   ·   右下潜" if d<0. else labels[signed_exit+1]
	events.accent=[Art.FIRE,Art.VIOLET,Art.MINT][signed_exit+1] if d>=0. else Art.MINT
	# Two counter-rotating raceways encircle the middle route. The outer
	# decks clear the rim even on the shorter endless configuration.
	for j in spindle.size():
		var ring:=spindle[j]
		var pos:float=e.start+e.length*(.42+.04*j)
		ring.visible=pos>s-53. and pos<s+612.
		if ring.visible:
			var sign_z:=1. if j%2 else -1.
			ring.transform=_mark(pos,s).rotated_local(Vector3.UP,sign_z*.48).rotated_local(Vector3.BACK,clock*sign_z*.35+j)
	for i in discs.size():
		var gate:=discs[i]
		var side:=float([-1,1,0][i/4])
		var at:float=e.start+e.length*[.067,.37,.62,.915][i%4]
		gate.visible=at>s-27. and at<s+604.
		if not gate.visible: continue
		var pose:=_mark(at,s,side*Track.WING,side,true)
		gate.transform=pose.translated_local(Vector3.UP*2.4).rotated_local(Vector3.BACK,clock*.27+float(i))
		if arm!=side or old>=at or s<at: continue
		illuminated+=1
		game.arcade.reward(&"gate" if arm<0. and i%4!=3 else &"cell",s,x)
		if arm>0.: game.arcade.energy=minf(100.,game.arcade.energy+14.)
	_terraces(e,s,d)

func _mirror(e,s:float,d:float) -> void:
	var track=game.road.course
	var line:=13.6
	ceiling=Track.window(d,-265.,-24.,e.length-76.,e.length+40.)
	for i in roof.size():
		var at:float=e.start+25.+50.*i
		var slab:=roof[i]
		slab.visible=at>s-46. and at<s+645. and at<e.end()
		if slab.visible:
			slab.transform=_mark(at,s).translated_local(Vector3.UP*line).rotated_local(Vector3.BACK,PI)
			slab.set_instance_shader_parameter("along",at-s)
	var lights:=PackedVector4Array()
	for i in racers.size():
		var at:=s
		var x:float=game.pilot.lateral
		var live:=true
		if i>0 and i<=5:
			var racer=game.traffic.rivals[i-1]
			at=racer.s
			x=racer.x
			live=racer.active and racer.live
		elif i>5:
			at=s+lerpf(20.,160.,(i-6)*.5)-d*.19
			x=sin(clock*.84+i*4.)*4.+(i-7)*4.44
		var twin:=racers[i]
		twin.visible=live and at>maxf(s-15.,e.start) and at<minf(s+440.,e.end())
		lights.append(Vector4(x,at-s,1. if twin.visible else 0.,float(i%2)))
		if not twin.visible: continue
		var base:=_mark(at,s,x)
		twin.transform=base.translated_local(Vector3.UP*(line-1.04)).rotated_local(Vector3.BACK,PI)
		twin.rotation.z+=.06*sin(clock+i)
	glass.set_shader_parameter("jets",lights)
	glass.set_shader_parameter("tick",clock)

func _omen(e,d:float,s:float,old:float) -> void:
	eclipse=Track.window(d,-350.,e.length*.19,e.length*.74,e.length+54.)
	var u:float=clampf(d/e.length,0.,1.)
	var pos:=_mark(s,s)
	var size:=.12+1.39*eclipse
	phantom.visible=eclipse>.04
	var ahead:=Vector3(-pos.basis.z.x,0.,-pos.basis.z.z).normalized()
	pos.basis=Basis.looking_at(ahead)
	phantom.transform=pos.translated_local(Vector3(e.side*(u-.5)*108.,28.+24.*(1.-eclipse),-151.)).rotated_local(Vector3.BACK,.085*sin(clock*.54)).scaled_local(Vector3.ONE*size)
	pulse=0.
	for v in [.23,.52,.81]:
		var site:float=e.start+v*e.length
		pulse=maxf(pulse,1.-smoothstep(0.,49.,absf(site-s)))
		if old<site and s>=site:
			Audio.play_once(&"resonate",-3.)
			illuminated+=1
			if absf(game.pilot.lateral)<3.1: game.arcade.reward(&"cell",s,game.pilot.lateral)
			game.arcade.event.emit(&"scene",&"omen" if absf(game.pilot.lateral)<3.1 else &"offomen",s,game.pilot.lateral,0.)
	if pulse>.05:
		game.events.hint="余波  ·  沿中线回能"
		game.events.matching=absf(game.pilot.lateral)<3.1 and game.speed>0.
	game.eclipse.art.hull.set_shader_parameter("clock",clock)
	game.eclipse.art.heart.set_shader_parameter("clock",clock)

func lamps(rig,s:float) -> void:
	if intensity<=.002: return
	var tint:Color=game.events.accent
	var power:=intensity*(.62+.37*cos(approach*.135))
	if current==game.events.OMEN: power=pulse
	if current==game.events.MIRROR: power=ceiling
	var pose:Transform3D=game.road.global_transform*game.road.course.frame(s,game.pilot.lateral)
	if current==game.events.RALLY:
		for visitor in game.traffic.visitors:
			if not visitor.live or not visitor.active or visitor.s-s>86.: continue
			rig._lamp(visitor.root.global_transform,Vector3(0.,-.36,2.),visitor.livery,5.6,6.5,.36)
			rig._image(visitor.x,visitor.s-s-2.,1.22,-(1.+(visitor.serial%5)))
	if current==game.events.PLAZA:
		for gate in discs:
			if gate.visible and gate.global_position.distance_squared_to(pose.origin)<400.:
				rig._lamp(pose,Vector3(0.,4.,-3.),tint,32.,14.,.41)
	for side:float in [-1.,1.]:
		rig._lamp(pose,Vector3(side*5.,4.,-6.),tint,power*12.,13.,.22)
