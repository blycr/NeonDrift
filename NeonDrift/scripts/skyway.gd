extends RefCounted
## Stations stay common to the field. The two outer roads are longer, so
## speed, look-ahead and steering use the metric of the selected ribbon.
const OPEN:=38200.
const FORK:=38550.
const JOIN:=39500.
const CLOSE:=39780.
const INVERT:=38800.
const RETURN:=39300.
const STEP:=2.5
const SAMPLE:=STEP*.5
const COUNT:=int((JOIN-FORK)/SAMPLE)+1

class Lane:
	var poses:Array[Transform3D]=[]
	var delta:=PackedVector3Array()
	var metres:=PackedFloat32Array()
	var turns:=PackedFloat32Array()
	var distance:=PackedFloat32Array([0.])
	var passages:=PackedInt32Array()

var left:=Lane.new()
var right:=Lane.new()

func lane(side:float) -> Lane:
	return right if side>0. else left

static func index(s:float) -> float:
	return clampf((s-FORK)/SAMPLE,0.,COUNT-1.)

# Integrate a smooth angular-velocity ramp over actual road length.
# At constant speed the middle of the roll is steady, including at 90°.
static func _roll(t:float) -> float:
	const RAMP:=.24
	var u:=minf(t,1.-t)
	var a:=clampf(u/RAMP,0.,1.)
	var angle:=PI*(RAMP*a*a*a*(1.-.5*a)+maxf(0.,u-RAMP))/(1.-RAMP)
	return angle if t<=.5 else PI-angle

static func _segment(p:Vector3,a:Vector3,b:Vector3,q:Vector3) -> Curve3D:
	var curve:=Curve3D.new()
	curve.bake_interval=.65
	curve.add_point(p,Vector3.ZERO,a-p)
	curve.add_point(q,b-q)
	return curve

# Match metres per station to the common deck and the inner boulevard
# on either side of the roll. Reverse the same easing for the way out.
static func _along(curve:Curve3D,t:float,len:float,rate:float) -> float:
	return curve.get_baked_length()*smoothstep(0.,1.,t)+len*t*(1.-t)*(1.-t-rate*t)

# The gates sit at the inflections. Straight tangents give each tower a
# through-bore aligned with the hull even at the ends of the aperture.
static func _boulevard(hub:Transform3D,side:float) -> Curve3D:
	var curve:=Curve3D.new()
	curve.bake_interval=.45
	# Quarter-circle corners with a straight 165 m bore between them.
	# Elevation follows x, so the gradient settles exactly at the turns.
	const R:=82.
	const K:=R*.55228475
	var points:=[Vector2(346.,271.),Vector2(264.,189.),Vector2(98.,189.),Vector2(16.,107.),
			Vector2(16.,-107.),Vector2(98.,-189.),Vector2(264.,-189.),Vector2(346.,-271.)]
	var handles:=[Vector2(0.,K),Vector2(K,0.),Vector2(K,0.),Vector2(0.,K),
			Vector2(0.,K),Vector2(-K,0.),Vector2(-K,0.),Vector2(0.,K)]
	for i in points.size():
		var p:Vector2=points[i]
		var v:Vector2=handles[i]
		var handle:=hub.basis*Vector3(v.x*side,v.x*.233,v.y)
		curve.add_point(hub*Vector3(p.x*side,17.+(p.x-16.)*.233,p.y),handle,-handle)
	return curve

func build(trunk:Array[Transform3D],hub:Transform3D,wing:float) -> void:
	for side:float in [-1.,1.]:
		var arm:=lane(side)
		var start:=trunk[0].translated_local(Vector3.RIGHT*wing*side)
		var finish:=trunk[-1].translated_local(Vector3.RIGHT*wing*side)
		var street:=_boulevard(hub,side)
		var first:=street.get_point_position(0)
		var last:=street.get_point_position(7)
		var approach:=_segment(start.origin,start.origin-start.basis.z*(198. if side<0. else 183.),
				first+hub.basis.z*(182. if side<0. else 112.),first)
		var depart:=_segment(last,last-hub.basis.z*157.,finish.origin+finish.basis.z*142.,finish.origin)
		var rate:=street.get_baked_length()/(RETURN-INVERT)
		var points:=PackedVector3Array()
		var rolls:=PackedFloat32Array()
		for i in COUNT:
			var s:=FORK+i*SAMPLE
			if s<INVERT:
				var d:=_along(approach,(s-FORK)/(INVERT-FORK),INVERT-FORK,rate)
				points.append(approach.sample_baked(d,true))
				rolls.append(_roll(d/approach.get_baked_length()))
			elif s>RETURN:
				var d:=_along(depart,(JOIN-s)/(JOIN-RETURN),JOIN-RETURN,rate)
				points.append(depart.sample_baked(depart.get_baked_length()-d,true))
				rolls.append(_roll(d/depart.get_baked_length()))
			else:
				points.append(street.sample_baked((s-INVERT)*rate,true))
				rolls.append(PI)
			if i: arm.distance.append(arm.distance[-1]+points[i].distance_to(points[i-1]))
		for i in COUNT:
			var a:=points[maxi(i-1,0)]
			var b:=points[mini(i+1,COUNT-1)]
			var pose:=Transform3D(Basis.looking_at(b-a,Vector3.UP),points[i])
			pose=pose.rotated_local(Vector3.BACK,-side*rolls[i])
			if i==0: pose=start
			if i==COUNT-1: pose=finish
			arm.poses.append(pose)
			# Two samples per trunk interval, matching Track.frame's interpolation.
			var origin:=trunk[i/2].origin
			if i%2: origin=origin.lerp(trunk[i/2+1].origin,.5)
			arm.delta.append(pose.origin-origin)
			arm.metres.append(a.distance_to(b)/(SAMPLE*(1. if i==0 or i==COUNT-1 else 2.)))
		for gate:int in [1,5]:
			var midpoint:=street.get_point_position(gate).lerp(street.get_point_position(gate+1),.5)
			var offset:=street.get_closest_offset(midpoint)
			arm.passages.append(roundi(index(INVERT+offset/rate)))
		for i in COUNT:
			var s:=FORK+i*SAMPLE
			var deflection:=arm.poses[maxi(i-4,0)].basis.z-arm.poses[mini(i+4,COUNT-1)].basis.z
			var load:=smoothstep(INVERT,INVERT+39.,s)*(1.-smoothstep(RETURN-39.,RETURN,s))
			# The magnetic track carries most of the tight hairpin's load.
			# Preserve a signed outward bias without overpowering the stick.
			var bend:=deflection.dot(arm.poses[i].basis.x)/arm.metres[i]
			arm.turns.append(.00175*tanh(18.*bend)*load)

func ahead(s:float,side:float,lead:float) -> float:
	if side==0. or s>=JOIN or s+lead<=FORK: return s+lead
	var samples:=lane(side).distance
	var k:=index(s)
	var i:=mini(floori(k),COUNT-2)
	var goal:=lerpf(samples[i],samples[i+1],k-i)+minf(0.,s-FORK)+lead
	if goal>=samples[-1]: return JOIN+(goal-samples[-1])
	var j:=maxi(1,samples.bsearch(goal))
	return FORK+(j-1+inverse_lerp(samples[j-1],samples[j],goal))*SAMPLE

func metric(s:float,side:float) -> float:
	var k:=index(s)
	var i:=mini(floori(k),COUNT-2)
	var metres:=lane(side).metres
	return lerpf(metres[i],metres[i+1],k-i)

func apply_route(pose:Transform3D,s:float,x:float,side:float,wing:float) -> Transform3D:
	var k:=index(s)
	var i:=mini(floori(k),COUNT-2)
	var arm:=lane(side)
	pose.basis=arm.poses[i].basis.slerp(arm.poses[i+1].basis,k-i)
	pose.origin+=arm.delta[i].lerp(arm.delta[i+1],k-i)+pose.basis.x*(x-wing*side)
	return pose
