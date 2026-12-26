extends RefCounted
## Final 8.85 km. Centreline distances are shared by the hull, the opponents,
## every attached prop, the camera, the ghost and the road meshes.
const Survey=preload("res://scripts/dusk_path.gd")
const START:=26200.
const LOOP_IN:=3000.
const LOOP_OUT:=4900.
const REPEAT:=3000.
const ECHO_IN:=950.
const ECHO_MID:=ECHO_IN+REPEAT
const ECHO_OUT:=ECHO_MID+REPEAT
const TITLES:=["满城焰火","云鲸迁徙","月面回环","母舰弹射","击碎静默","追上自己","江底追雷","星落接力","黎明齐射"]
const TINT:=[Color("ffbc63"),Color("52f6df"),Color("70bfff"),Color("ffd960"),Color("fc62ea"),Color("90faff"),Color("57f4ff"),Color("ff9369"),Color("ffe198")]
const SKY:=1
const PORT:=3
const ECHO:=5
# Clear the roof and nearby towers for the early fly-bys, leaving the
# actual race lanes, encounters and scripted junctions in place.
const VISTAS:=[
	[],
	[Vector2(650,3350),Vector2(12700,15650),Vector2(21800,24800)],
	[Vector2(600,2850),Vector2(9500,12400)],
	[Vector2(200,3600),Vector2(8150,11800),Vector2(16500,20600)],
	[Vector2(700,3700),Vector2(12400,17200),Vector2(21600,24600)],
	[Vector2(1550,3850),Vector2(12400,17200),Vector2(21600,24600)],
	[Vector2(1200,4300),Vector2(10200,13700),Vector2(19550,24650)],
	[Vector2(450,4700),Vector2(8700,13900),Vector2(18600,24600)]]

static func vista(id:int,x:float) -> float:
	if id<1 or id>=8: return 0.
	for gap:Vector2 in VISTAS[id]:
		if x>gap.x and x<gap.y:
			return smoothstep(0.,610.,minf(x-gap.x,gap.y-x))
	return 0.
# Lip, length, extra height. The path itself already follows the ballistic
# arc. The small lift eases the suspension and lets the craft clear the lip.
const FLIGHTS:=[
	[],[Vector3(1450,650,8),Vector3(5600,900,13)],[],
	[Vector3(5150,750,11)],[],[],[Vector3(6700,500,8)],[]]
# One cubic per pair, level straights in the hangar and through the loop.
# Both runs inside the prism have exactly the same curvature and grade.
const HEAD:=[
	[Vector2(0,0),Vector2(560,39),Vector2(820,39),Vector2(1590,-36),Vector2(2080,2),Vector2(2340,2),Vector2(2860,48),Vector2(3140,48),Vector2(4020,-39),Vector2(4350,-7),Vector2(4830,-45),Vector2(5610,31),Vector2(5800,31),Vector2(6500,-28),Vector2(7180,40),Vector2(7840,-18),Vector2(8250,0)],
	[Vector2(0,0),Vector2(460,-29),Vector2(970,0),Vector2(2230,0),Vector2(2980,53),Vector2(3150,53),Vector2(4110,-44),Vector2(4550,-44),Vector2(5180,0),Vector2(6610,0),Vector2(7210,-33),Vector2(7780,20),Vector2(8320,0)],
	[Vector2(0,0),Vector2(460,-36),Vector2(1140,31),Vector2(1840,-25),Vector2(2480,0),Vector2(5290,0),Vector2(5980,50),Vector2(6310,50),Vector2(7120,-35),Vector2(7640,17),Vector2(8230,0)],
	[Vector2(0,0),Vector2(650,37),Vector2(1470,-33),Vector2(1890,0),Vector2(6260,0),Vector2(6920,39),Vector2(7640,-36),Vector2(8300,0)],
	[Vector2(0,0),Vector2(610,-46),Vector2(1260,15),Vector2(1580,15),Vector2(2130,-20),Vector2(2510,15),Vector2(2970,-25),Vector2(3640,25),Vector2(4070,25),Vector2(4790,-36),Vector2(5300,12),Vector2(5850,-39),Vector2(6180,-12),Vector2(6640,-45),Vector2(7430,31),Vector2(8060,0)],
	[Vector2(0,0),Vector2(510,32),Vector2(1270,-41),Vector2(1480,-41),Vector2(2210,34),Vector2(2750,0),Vector2(REPEAT,0)],
	[Vector2(0,0),Vector2(520,36),Vector2(1110,0),Vector2(1850,0),Vector2(2540,-45),Vector2(2820,-45),Vector2(3450,16),Vector2(3880,-18),Vector2(4630,52),Vector2(4930,52),Vector2(5780,-32),Vector2(6310,0),Vector2(7310,0),Vector2(7710,28),Vector2(8370,0)],
	[Vector2(0,0),Vector2(590,44),Vector2(1280,-21),Vector2(1870,-21),Vector2(2590,33),Vector2(3070,33),Vector2(3910,-42),Vector2(4480,6),Vector2(4970,6),Vector2(5530,40),Vector2(6270,-31),Vector2(6670,-31),Vector2(7410,8),Vector2(7820,0)]]
const GRADE:=[
	[Vector2(0,0),Vector2(390,15),Vector2(982,17),Vector2(1310,0),Vector2(1580,-17),Vector2(2150,-4),Vector2(2790,11),Vector2(3350,13),Vector2(3830,-13),Vector2(4130,1),Vector2(5110,-10),Vector2(5690,14),Vector2(6370,5),Vector2(6840,20),Vector2(7290,18),Vector2(7650,-23),Vector2(8160,-17),Vector2(8520,0)],
	[Vector2(0,0),Vector2(370,13),Vector2(880,-15),Vector2(1140,-10),Vector2(1450,14),Vector2(2100,-18),Vector2(2630,0),Vector2(3370,16),Vector2(4200,4),Vector2(4940,-24),Vector2(5350,-12),Vector2(5600,18),Vector2(6500,-24),Vector2(6980,1),Vector2(7240,11),Vector2(8040,-9),Vector2(8380,0)],
	[Vector2(0,0),Vector2(600,-11),Vector2(1330,11),Vector2(2160,0),Vector2(5100,0),Vector2(5990,21),Vector2(6500,15),Vector2(7110,-27),Vector2(7530,-16),Vector2(7940,4),Vector2(8300,0)],
	[Vector2(0,0),Vector2(500,19),Vector2(1100,19),Vector2(1760,0),Vector2(4770,0),Vector2(5150,12),Vector2(5900,-23),Vector2(6330,-7),Vector2(6960,7),Vector2(7630,-9),Vector2(8280,0)],
	[Vector2(0,0),Vector2(470,-17),Vector2(1170,12),Vector2(1740,0),Vector2(2360,-7),Vector2(2920,8),Vector2(3580,-12),Vector2(3970,1),Vector2(4410,0),Vector2(5100,16),Vector2(5820,-5),Vector2(6160,-19),Vector2(6690,12),Vector2(7320,22),Vector2(7910,-10),Vector2(8290,0)],
	[Vector2(0,0),Vector2(480,15),Vector2(970,-6),Vector2(1480,-17),Vector2(2000,0),Vector2(2380,11),Vector2(2840,0),Vector2(REPEAT,0)],
	[Vector2(0,0),Vector2(440,12),Vector2(790,5),Vector2(1160,-26),Vector2(1610,-22),Vector2(2020,0),Vector2(2680,4),Vector2(3450,-9),Vector2(4110,4),Vector2(5030,-7),Vector2(5670,7),Vector2(6130,23),Vector2(6700,13),Vector2(7200,-11),Vector2(7850,-4),Vector2(8200,0)],
	[Vector2(0,0),Vector2(480,12),Vector2(1310,-16),Vector2(1720,-8),Vector2(2340,11),Vector2(2850,-4),Vector2(3940,13),Vector2(4320,0),Vector2(5080,-8),Vector2(5930,15),Vector2(6290,19),Vector2(7040,-20),Vector2(7540,-9),Vector2(8250,0)]]

static func local(id:int,u:float) -> float:
	if id!=ECHO: return u
	return fposmod(u-ECHO_IN,REPEAT) if u>=ECHO_IN and u<ECHO_OUT else 0.

static func arc(id:int,u:float) -> Vector3:
	if id>=0 and id<8 and u>=0.:
		for skip:Vector3 in FLIGHTS[id]:
			if u>=skip.x and u<skip.x+skip.y: return skip
	return Vector3.ZERO

static func lift(id:int,u:float) -> float:
	var skip:=arc(id,u)
	if skip.y==0.: return 0.
	return skip.z*pow(sin(PI*(u-skip.x)/skip.y),2.)

static func angle(id:int,u:float) -> float:
	var x:=local(id,u)
	var segment:=arc(id,u)
	if segment.y>0.:
		var k:float=(u-segment.x)/segment.y
		return lerpf(Survey.sample(GRADE[id],segment.x).x,Survey.sample(GRADE[id],segment.x+segment.y).x,k)
	return Survey.sample(GRADE[id],x).x

static func basis_at(id:int,u:float,turn:Vector2) -> Basis:
	if id==2 and u>=LOOP_IN and u<=LOOP_OUT:
		# A rising 300 m radius loop. Pitch and lateral excursion are
		# independent so the exit misses the entrance by over 150 metres.
		var a:=TAU*(u-LOOP_IN)/(LOOP_OUT-LOOP_IN)
		return Basis(Vector3.RIGHT,a)*Basis(Vector3.UP,-.089*(1.-cos(a)))
	var roll:=-turn.y*93.
	if id==5:
		roll+=sin(TAU*local(id,u)/REPEAT)*.22
	if id==2: roll*=1.45
	if id==7: roll*=1.32
	return Basis.from_euler(Vector3(angle(id,u),-turn.x,roll))

static func width(id:int,u:float) -> float:
	var w:=12.6
	if id==3: w+=4.2*smoothstep(1780.,2280.,u)*(1.-smoothstep(4510.,4890.,u))
	if id==7: w+=2.6*smoothstep(300.,820.,u)*(1.-smoothstep(7480.,8020.,u))
	if id==4: w-=1.5*smoothstep(930.,1730.,u)*(1.-smoothstep(5760.,6440.,u))
	return w
