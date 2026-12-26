extends RefCounted
## The first city only. Stations are measured along the road, not projected
## onto the valley floor. Angles in the survey are in degrees.
const LIP := 5300.
const BANK := 5650.
const CREST := 3750.
const CITY := 5800.
const HEADINGS := [
	Vector2(5650,0),Vector2(6040,-16),Vector2(6230,-16),Vector2(6680,24),
	Vector2(6790,24),Vector2(7200,0),Vector2(9450,0),
	# Sweep around the terminal, then cross the roofs to the first ramp.
	Vector2(10050,-43),Vector2(10200,-43),Vector2(10950,22),Vector2(11200,17),
	Vector2(11600,17),Vector2(12150,-20),Vector2(12260,-20),Vector2(12850,31),
	Vector2(13080,22),Vector2(13600,22),Vector2(14150,-33),Vector2(14600,-10),
	# A short reversal beneath the station followed by a long left bank.
	Vector2(14900,21),Vector2(15190,21),Vector2(15490,-11),Vector2(15780,16),
	Vector2(16520,-45),Vector2(17120,-45),Vector2(17820,25),Vector2(17920,25),
	Vector2(18260,-12),Vector2(18575,24),Vector2(19080,24),
	# Exit the gallery on a broad climbing turn. Leave both landings clear.
	Vector2(19940,-37),Vector2(20200,-25),Vector2(20690,-25),Vector2(21350,39),
	Vector2(21400,39),Vector2(21850,-13),Vector2(22180,18),Vector2(22390,18),
	Vector2(22800,-25),Vector2(23500,37),Vector2(23800,20),Vector2(24290,20),
	# Descend the far side of the ridge into one last bank and the finish.
	Vector2(24950,-48),Vector2(25080,-48),Vector2(25650,0)
]
const GRADES := [
	Vector2(3700,0),Vector2(3890,-20),Vector2(4210,-28),Vector2(4460,-14),
	Vector2(4600,-10),Vector2(4920,-25),Vector2(5050,-25),Vector2(5290,6),
	Vector2(LIP,6),Vector2(BANK,-24),Vector2(5810,-8),Vector2(5960,0),
	Vector2(6770,0),Vector2(6960,-11),Vector2(7240,0),Vector2(9490,0),
	Vector2(9780,12),Vector2(10250,12),Vector2(10620,-15),Vector2(10980,0),
	Vector2(11600,0),Vector2(11760,-11),Vector2(12460,-6),Vector2(12840,0),
	Vector2(13600,0),Vector2(13790,8),Vector2(14280,0),Vector2(15480,0),
	Vector2(15800,14),Vector2(16130,14),Vector2(16530,0),Vector2(17120,0),
	Vector2(17320,-18),Vector2(17700,-8),Vector2(18100,0),Vector2(18850,0),
	Vector2(19170,13),Vector2(19780,8),Vector2(20090,0),Vector2(20690,0),
	Vector2(20920,-17),Vector2(21200,-17),Vector2(21550,0),Vector2(22400,0),
	Vector2(22640,10),Vector2(23200,14),Vector2(23750,0),Vector2(24290,0),
	Vector2(24550,-23),Vector2(24950,-18),Vector2(25440,0)
]

# Return angle and derivative together so AI preview, bank and steering
# sample the same turn even when a rival is outside the live ribbon.
static func sample(keys:Array,s:float) -> Vector2:
	var lo:=0
	var hi:=keys.size()-1
	if s<=keys[lo].x or s>=keys[hi].x: return Vector2.ZERO
	while hi-lo>1:
		var middle:=(hi+lo)>>1
		if keys[middle].x<=s: lo=middle
		else: hi=middle
	var a:Vector2=keys[lo]
	var b:Vector2=keys[hi]
	var u:=(s-a.x)/(b.x-a.x)
	var slope:=(b.y-a.y)/(b.x-a.x)
	return Vector2(deg_to_rad(lerpf(a.y,b.y,u*u*(3.-2.*u))),deg_to_rad(6.*u*(1.-u)*slope))

static func pitch(s:float) -> float:
	# The missing deck follows a continuous arc tangent to both rims.
	if s>=LIP and s<=BANK: return deg_to_rad(lerpf(6.,-24.,(s-LIP)/(BANK-LIP)))
	return sample(GRADES,s).x

static func airborne(s:float) -> bool:
	return s>=LIP and s<BANK

static func height(s:float) -> float:
	if not airborne(s): return 0.
	var u:=(s-LIP)/(BANK-LIP)
	return 7.*pow(sin(PI*u),2.)

static func sector(s:float) -> int:
	# Recessed railway galleries, exposed viaducts and the market district.
	if (s>=13700. and s<14600.) or (s>=18000. and s<18800.) or (s>=21600. and s<22250.): return 1
	if (s>=9700. and s<10900.) or (s>=15500. and s<16400.) or (s>=18900. and s<20000.) or (s>=22350. and s<23600.): return 2
	return 0

static func downhill(s:float) -> float:
	# Only the steep chutes pull the craft beyond cruise speed.
	return 43.*smoothstep(.18,.48,-pitch(s))
