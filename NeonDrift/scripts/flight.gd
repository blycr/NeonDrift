extends Node3D
## Flight lines share track coordinates with moving traffic and the rebased road.
const Geo = preload("res://scripts/geometry.gd")
const Track = preload("res://scripts/track.gd")
const Director = preload("res://scripts/director.gd")
const Dusk = preload("res://scripts/dusk_path.gd")
const Night = preload("res://scripts/night_route.gd")
const DECK := 8.35
const HALF_WIDTH := 3.22
const START := 132.
const GEM_PREVIEW:=212.
const GAP_PREVIEW:=390.
const EXIT := 512.
const GOLD := Color("ffb437")
const MINT := Color("44ffce")
var game
var deck:MeshInstance3D
var gems:Array[MeshInstance3D]=[]
var entry := -INF
var lane := 0.
var express := false
var bridge := -INF
var ramp:MeshInstance3D
var ramp_target := INF
var reach:=80.
var camera_follow := 0.
var collected := 0
var landings := 0
var fast_lanes := 0
var message := ""
var glow := 0.
var arc := -INF
var reached_gem_height:=false
var arc_x := 0.
var shown := 0

func _build_ramp() -> void:
	var g:=Geo.new()
	var w:=Track.RAMP_HALF
	var h:=Track.RAMP_HEIGHT
	var length:=Track.RAMP_LENGTH
	var rot:=Basis(Vector3.RIGHT,atan2(h,length))
	var span:=Vector2(length,h).length()
	var mid:=Vector3(0.,-h*.5,length*.5)
	var panel:=Color("233352")
	g.box(mid-rot.y*.14,Vector3(w*2.,.3,span),panel,0,rot)
	g.box(Vector3(0.,-h*.5,0.),Vector3(2.*w,h,.16),panel)
	for side:float in [-1.,1.]:
		var x:=side*w
		g.triangle(Vector3(x,0.,0.),Vector3(x,-h,0.),Vector3(x,-h,length),panel)
		g.box(mid+rot*Vector3(x*.96,.06,0.),Vector3(.25,.13,span),GOLD,2,rot)
		for i in 6:
			var tip:=mid+rot*Vector3(0.,.09,11.-i*5.)
			g.beam(tip,tip+rot*Vector3(side*2.6,0.,2.2),.36,GOLD,2)
	g.box(Vector3(0.,.04,0.),Vector3(w*2.,.1,.4),GOLD,2)
	ramp=Geo.place(self,"BridgeRamp",g.mesh(game.traffic.art.enamel))

func setup(run) -> void:
	game=run
	_build_ramp()
	var g:=Geo.new()
	for i in 38:
		var t:=START+i*10.
		var a:=height(t)
		var b:=height(t+10.)
		var center:=Vector3(0.,(a+b)*.5-.16,-t-5.)
		var rot:=Basis(Vector3.RIGHT,atan2(b-a,10.))
		g.box(center,Vector3(7.,.3,10.12),Color("263351"),0,rot)
		for side:float in [-1.,1.]:
			g.box(center+rot*Vector3(3.26*side,.16,0.),Vector3(.18,.09,10.1),GOLD,2,rot)
			g.box(center+rot*Vector3(3.39*side,-.38,0.),Vector3(.13,.12,9.6),MINT,2,rot)
			if i%2==0:
				g.beam(center+rot*Vector3(0.,.19,-1.),center+rot*Vector3(1.65*side,.19,1.1),.16,MINT,2)
			if i%4==0 and i<28:
				g.casing(center+Vector3(3.42*side,.5,0.),Vector3(.32,2.14,.56),Color("53435c"))
				g.box(center+Vector3(3.42*side,.73,.3),Vector3(.18,1.56,.1),GOLD,2)
	for side:float in [-1.,1.]:
		g.beam(Vector3(0.,DECK-.15,-START),Vector3(side*3.5,DECK-1.3,-START),.32,GOLD,2)
	deck=Geo.place(self,"Express",g.mesh(game.traffic.art.enamel))
	for i in 20:
		var gem:=Geo.place(self,"AirCell",game.traffic.art.designs[&"cell"])
		gem.scale=Vector3.ONE*1.23
		gems.append(gem)
	reset()

func reset() -> void:
	entry=-INF
	arc=-INF
	reached_gem_height=false
	bridge=-INF
	express=false
	ramp_target=INF
	reach=80.
	ramp.hide()
	camera_follow=0.
	collected=0
	landings=0
	fast_lanes=0
	glow=0.
	message=""
	deck.hide()
	for gem in gems: gem.hide()

static func height(d:float) -> float:
	return DECK*(1.-smoothstep(390.,EXIT,d))

func takeoff(e) -> void:
	arc=e.anchor
	reached_gem_height=false
	arc_x=e.x
	if e.express_ramp:
		entry=e.anchor
		lane=e.x
		express=game.speed>=Director.FAST_ENTRY
		if express: game.pilot.supported=true

func lift(s:float) -> float:
	var p=game.pilot
	var u:float=game.road.course.finale(s)
	if u>=0.:
		var race:int=game.road.course.stage()
		var jump:=Night.arc(race,u)
		if jump.y>0. and bridge!=jump.x+Night.START+game.story.offset:
			bridge=jump.x+Night.START+game.story.offset
			Audio.play_once(&"slingshot",-4.)
		return Night.lift(race,u)
	if game.road.course.city==0 and Dusk.airborne(s):
		if bridge!=Dusk.LIP:
			bridge=Dusk.LIP
			Audio.play_once(&"slingshot",-4.)
		return Dusk.height(s)
	if express:
		var d:=s-entry
		if (absf(p.lateral-lane)>HALF_WIDTH and d>=0.) or d>=EXIT:
			express=false
			if d<EXIT:
				p.supported=false
				p.rise=-2.
				p.cleared_jump=false
			return 0.
		if d<START:
			return 2.76*smoothstep(-14.2,-7.,d)+5.59*smoothstep(-7.,105.,d)+1.22*sin(PI*clampf(d/START,0.,1.))
		return height(d)
	if game.story.active and not game.story.link and game.story.chapter==1:
		for hole:float in game.road.GAPS:
			var d:=s-hole+Track.HALF_GAP
			if d<=-Track.RAMP_LENGTH or d>=reach: continue
			if bridge!=hole and absf(p.lateral-Track.ramp_lane(hole))>Track.RAMP_HALF: return 0.
			return Track.ramp_height(d,reach)
	return 0.

func _gem(old:float,at:float,x:float,y:float) -> void:
	var s:float=game.distance
	if old<at and s>=at:
		var hit_x:=lerpf(game.traffic.prev_x,game.pilot.lateral,(at-old)/(s-old))
		var high_enough:bool=game.pilot.air>1. and absf(game.pilot.air+1.-y)<2.55
		if high_enough and at>=arc and at<arc+105.: reached_gem_height=true
		if absf(hit_x-x)<2.05 and high_enough:
			game.arcade.reward(&"air",at,x)
			collected+=1
	if s>=at or at-s>355.: return
	_show_gem(at,x,y)

func _show_gem(at:float,x:float,y:float) -> void:
	if shown>=gems.size(): return
	var gem:=gems[shown]
	shown+=1
	gem.show()
	gem.transform=game.road.course.frame(at,x).translated_local(Vector3.UP*y).rotated_local(Vector3.UP,game.world_time*2.8+at).scaled_local(Vector3.ONE*1.23)

static func arc_height(d:float,high:bool) -> float:
	return 5.55+1.32*sin(PI*d/115.)+(2.4*smoothstep(18.,97.,d) if high else 0.)

func step(old:float,dt:float) -> void:
	var s:float=game.distance
	var p=game.pilot
	camera_follow=move_toward(camera_follow,smoothstep(2.,108.,s-entry) if express else 0.,dt*3.2)
	glow=maxf(0.,glow-dt)
	if p.touchdown:
		landings+=1
		glow=.64
		if game.throttle: game.speed+=minf(14.,maxf(0.,246.-game.speed))
	message="落地加速" if glow>0. and game.throttle else ""
	shown=0
	ramp.hide()
	ramp_target=INF
	if game.road.course.city==0 and s>Dusk.LIP-370. and s<Dusk.BANK:
		if s>=Dusk.LIP: message="空中换线   ·   左右两排蓝钻"
		for k in 7:
			var at:=Dusk.LIP+68.+36.*k
			var x:=2.4+3.*smoothstep(Dusk.LIP+68.,Dusk.LIP+183.,at)
			for side:float in [-1.,1.]:
				_gem(old,at,side*x,1.12+Dusk.height(at))
	if game.boss():
		var fight=game.eclipse
		if fight.wave>=0 and not fight.finish and fight.raid<0. and fight.salvage<0. and fight.beat>=fight.CONTACT:
			for lead:float in fight.PICKUPS:
				var until:float=fight.ring_time-lead-fight.beat
				if until>0.: _show_gem(s+until*59.,fight.gate_x,1.38)
		var remaining:float=2.88-game.eclipse.raid
		if game.eclipse.raid>=0. and remaining>0. and remaining<=2.45:
			var aim:float=game.eclipse.pass_side*4.2
			var at:float=s+remaining*maxf(48.,game.speed)
			for i in 3: _show_gem(at+i*7.,aim,4.82-.34*i)
			message="右侧机翼   ·   空中蓝钻" if aim>0. else "左侧机翼   ·   空中蓝钻"
	if game.story.active and not game.story.link and game.story.chapter==1:
		for hole:float in game.road.GAPS:
			if s<hole-Track.HALF_GAP-800. or s>hole+78.: continue
			var target:=Track.ramp_lane(hole)
			var lip:=hole-Track.HALF_GAP
			if s<lip: ramp_target=target
			if s<hole-GAP_PREVIEW: continue
			if s<lip+24.:
				ramp.show()
				ramp.transform=game.road.course.frame(lip,target).translated_local(Vector3.UP*Track.RAMP_HEIGHT)
			for k in 5:
				var t:=k*17.-29.
				_gem(old,hole+t,target,1.+Track.ramp_height(t+Track.HALF_GAP,reach if bridge==hole else 80.))
	for e in game.traffic.actors:
		if not e.active or not e.ramp_truck or e.launched: continue
		var gap:float=e.anchor-s
		if e.express_ramp and gap>0. and gap<550.:
			entry=e.anchor
			lane=e.x
		if gap>0. and gap<GEM_PREVIEW and p.air<=0. and not p.upper:
			for i in 4:
				var d:=29.+i*23.
				var high:bool=e.express_ramp and game.speed>=Director.FAST_ENTRY
				_show_gem(e.anchor+d,e.x,arc_height(d,high))
		if gap>20. and gap<clampf(game.speed*1.72,211.,353.) and p.air<=0. and not p.upper:
			var ready:bool=absf(p.lateral-e.x)<Director.RAMP_CATCH
			if ready:
				message="跳台已对准   ·   提前喷氮气" if e.express_ramp and game.speed<Director.FAST_ENTRY and game.arcade.mode!=&"manual" else "跳台已对准"
			else: message="向左靠 · 对准跳台" if e.x<p.lateral else "向右靠 · 对准跳台"
			break
	if s-arc<117.:
		for i in 4:
			var d:=29.+i*23.
			_gem(old,arc+d,arc_x,arc_height(d,express))
	var u:=s-entry
	deck.visible=u>=-465. and u<EXIT+32.
	if deck.visible:
		# The whole platform lies on one tangent. Pick a live ribbon knot.
		var at:=maxf(s-20.,entry)
		deck.transform=game.road.course.frame(at,lane).translated_local(Vector3.BACK*(at-entry))
		if express and u>=START:
			if old<entry+START:
				fast_lanes+=1
				Audio.play_once(&"resonate",-2.)
			p.cleared_jump=true
			game.arcade.extend_burst(&"express",.36)
			message="高架捷径"
			# Pay the existing deck bonus by distance on the fast lane.
			# Leaving the deck stops payment, even if still directly below it.
			for k in 13:
				var at_bonus:=entry+START+12.+k*25.
				if old<at_bonus and s>=at_bonus:
					game.arcade.reward(&"air",at_bonus,p.lateral)
					collected+=1
	for i in range(shown,gems.size()): gems[i].hide()
