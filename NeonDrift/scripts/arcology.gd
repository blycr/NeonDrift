extends "res://scripts/geometry.gd"
## Stacked shells and fluted window bays, shared between the two banks.
const SEAL:=Color("15162f")
const RIB:=Color("475483")
const LIP:=Color("8995b9")
const PINK:=Color("ff2685")
const BLUE:=Color("3dd5ff")

func _corner(i:int,count:int) -> Vector3:
	var a:=TAU*i/count
	var v:=Vector3(cos(a),0.,sin(a))
	return v/pow(pow(v.x,4.)+pow(v.z,4.),.25)

func _storey(p:Vector3,q:Vector3,w:float,d:float,taper:float,tint:Color,kind:int,count:int) -> void:
	var edge:=Vector3(w,1.,d)
	var last:=Vector3.RIGHT*w
	for i in range(1,count+1):
		var u:=_corner(i,count)*edge
		quad(p+last,p+u,q+u*taper,q+last*taper,tint,kind)
		last=u

func _roof(p:Vector3,w:float,d:float,stages:int) -> void:
	var v:=Vector3.RIGHT*w
	for i in range(1,stages+1):
		var u:=_corner(i,stages)*Vector3(w,1.,d)
		triangle(p,p+v,p+u,SEAL)
		v=u

func podium(p:Vector3,w:float,d:float,light:Color,n:=24) -> void:
	_storey(p-Vector3.UP*2.8,p-Vector3.UP*.73,w*.94,d*.94,1.1,RIB,0,n)
	_storey(p-Vector3.UP*.73,p+Vector3.UP*.22,w*1.034,d*1.034,1.,SEAL,0,n)
	_storey(p+Vector3.UP*.22,p+Vector3.UP*.5,w*1.034,d*1.034,1.,light,1,n)
	_storey(p+Vector3.UP*.5,p+Vector3.UP*.91,w*1.034,d*1.034,.947,LIP,0,n)
	_roof(p+Vector3.UP*.91,w*.98,d*.98,n)
	_roof(p-Vector3.UP*2.8,w*.94,d*.94,n)

func tower(p:Vector3,w:float,d:float,h:float,style:int,tone:float) -> void:
	# A narrower lantern above a recessed waist. The long spines and
	# stepped crowns read in silhouette even once the glazing fades out.
	var glass:=Color(.12,tone,.83)
	var col:=BLUE if style%2 else PINK
	var top:=p+Vector3.UP*h
	var waist:=top-Vector3.UP*minf(h*.34,12.+style%4*4.)
	_storey(p,waist,w,d,.93,glass,2,12)
	_storey(waist,top,w*.81,d*.81,.96,glass,2,12)
	_storey(waist,waist+Vector3.UP*1.8,w*.94,d*.94,.87,RIB,0,12)
	_storey(top-Vector3.UP*1.2,top,w*.8,d*.8,1.,SEAL,0,12)
	_storey(top,top+Vector3.UP*.55,w*.8,d*.8,1.,col,1,12)
	_roof(top+Vector3.UP*.55,w*.8,d*.8,12)
	for side:float in [-1.,1.]:
		var lower:=waist+Vector3(side*w*.82,-h*.66,d*.82)
		var upper:=waist+Vector3(side*w*.79,0.,d*.79)
		beam(lower,upper,.89,RIB,0)
		beam(upper+Vector3.BACK*.56,lower.lerp(upper,.46)+Vector3.BACK*.56,.22,col)
	if style%3==0:
		var a:=top+Vector3.RIGHT*w*.45
		beam(a,a+Vector3.UP*13.,.61,RIB,0)
		beam(a+Vector3.UP*12.,a+Vector3.UP*16.,.34,PINK)

func terrace(style:int,accent:Color) -> void:
	var glass:=Color(.18,.18+.21*style,.73)
	var h:float=[142.,177.,126.,103.][style]
	var drift:=Vector3(6.-style*3.,0.,-2.)
	var core:=Vector3(0.,-64.,-5.)
	_storey(core-Vector3.UP*167.,core,10.,11.,1.,SEAL,0,16)
	for j in 4:
		var w:=16.-j*1.11
		var d:=14.-j*.47
		var p:=core+Vector3.UP*j*h*.25+drift*j
		var q:=p+Vector3.UP*h*.25+drift
		_storey(p,q,w,d,.944,glass,2,32)
		for i in 16:
			var v:=_corner(i,16)*Vector3(w,1.,d)
			var normal:=v.normalized()
			var a:=p+v
			var b:=q+v*.944
			var thickness:=.37 if i%4 else 1.15
			beam(a,b,thickness,RIB,0,thickness*1.4)
			if i%4==0:
				var r:=normal*.94
				beam(a+r,b+r,.23,accent)
		for k in range(1,4):
			var at:=p.lerp(q,k*.25)
			var scale:=1.023-.056*k*.25
			_storey(at-Vector3.UP*.57,at,w*scale,d*scale,1.,RIB,0,24)
			_storey(at,at+Vector3.UP*.17,w*scale,d*scale,.954,LIP,0,24)
		podium(q,w*1.06,d*1.07,accent)
	# A free-form double ribbon winds up the front of the recessed volume.
	# Its two edges cross in perspective as the rider sweeps past.
	for strand in 2:
		var last:Vector3
		var back:Vector3
		for k in 65:
			var t:=k/64.
			var a:=PI*strand+(1.24+style*.26)*TAU*t
			var root:=core+Vector3.UP*(h*(.14+.7*t))+drift*(.56+2.8*t)
			var direction:=Vector3(sin(a),0.,cos(a))
			var p:=root+Vector3.BACK*18.+direction*5.3
			var q:=p+direction*2.4+Vector3.UP*1.63
			if k:
				quad(last,p,q,back,LIP)
				quad(last-Vector3.UP*.59,p-Vector3.UP*.59,p,last,SEAL)
				beam(back,q,.34,accent if strand else BLUE)
				if k%16==0: beam(root,p,1.16,RIB,0)
			last=p
			back=q

# Swaged cable ends. Keep physical collar widths independent of stay length.
func socket(root:Vector3,head:Vector3,tint:Color) -> void:
	var axis:=(head-root).normalized()
	var x:=axis.cross(Vector3.RIGHT).normalized()
	var z:=axis.cross(x)
	var rim:=[Vector2(-.7,1.09),Vector2(.71,1.09),Vector2(.9,.84),Vector2(1.04,.84),
		Vector2(1.2,.68),Vector2(4.4,.55),Vector2(4.51,.64),Vector2(4.85,.64),
		Vector2(4.96,.45),Vector2(5.86,.36),Vector2(6.12,.19)]
	for i in 12:
		var u:=x*cos(i*PI/6.)+z*sin(i*PI/6.)
		var v:=x*cos((i+1)*PI/6.)+z*sin((i+1)*PI/6.)
		for j in rim.size()-1:
			var a:Vector2=rim[j]
			var b:Vector2=rim[j+1]
			var p:=root+axis*a.x
			var q:=root+axis*b.x
			var c:=LIP if j in [1,3,7] or (i%3==1 and j==4) else RIB
			var lit:=j==2 or j==6
			quad(p+u*a.y,p+v*a.y,q+v*b.y,q+u*b.y,tint if lit else c,1 if lit else 0)

# Curved heat exchangers wrap the outside of the transit bore. Recessed
# diodes show between the blades when approached from below.
func _radiator(p:Vector3,side:float,tint:Color) -> void:
	casing(p,Vector3(55.,48.,8.),SEAL)
	for i in 9:
		var last:=PackedVector3Array()
		for j in 25:
			var t:=j/12.-1.
			var width:=24.-maxf(0.,absf(i-4.)-2.)*2.
			var swell:=1.-t*t
			var tip:=p+Vector3(width*t,4.66*(i-4)+swell*1.6+t*side*1.75,4.28)
			var reach:=Vector3.BACK*(1.1+4.3*swell)
			var row:=PackedVector3Array([tip-Vector3.UP*1.5,tip+reach-Vector3.UP*.93,
				tip+reach*1.06-Vector3.UP*.48,tip+reach*.99+Vector3.UP*.23,
				tip+Vector3.UP*1.72])
			if j:
				for k in 4:
					var lit:=k==2 and i%3==1 and j%6!=0
					var col:=LIP if k==1 else (RIB if k==3 else SEAL)
					quad(last[k],last[k+1],row[k+1],row[k],tint if lit else col,1 if lit else 0)
			if j==0 or j==24:
				for k in range(1,4): triangle(row[0],row[k],row[k+1],RIB)
			last=row

func dock(p:Vector3,side:float,tint:Color) -> void:
	for d:float in [-1.,1.]:
		var a:=p+Vector3.UP*d*24.
		var b:=p+Vector3.UP*d*144.
		var glass:=Color(.2,.54-side*.31,.82)
		_storey(a,b,28.,42.,.87,glass,2,32)
		podium(a,29.,43.2,tint)
		for k in 12:
			var v:=_corner(k,12)*Vector3(28.,1.,42.)
			beam(a+v,b+v*.87,1.32,RIB,0,1.73)
		for k in range(1,7):
			var shelf:=a.lerp(b,k/7.)
			var scale:=1.02-.13*k/7.
			_storey(shelf,shelf+Vector3.UP*.97,28.*scale,42.*scale,1.,RIB,0,32)
			_storey(shelf+Vector3.UP*.97,shelf+Vector3.UP*1.4,28.*scale,42.*scale,.958,LIP,0,32)
		_roof(b,24.36,36.54,32)
		var hinge:=p+Vector3(0.,0.,d*39.2)
		if d>0.: _radiator(hinge,side,tint)
		else: casing(hinge,Vector3(55.,48.,8.),RIB)
	# Revolved port shroud and overlapping locking teeth. The actual throat
	# remains wider than the wings inside the tower.
	var rim:=Vector3(side*59.,0.,0.)
	var section:=[Vector2(-3.,.904),Vector2(-3.,.982),Vector2(-2.25,1.027),Vector2(-2.25,1.085),
		Vector2(-3.2,1.105),Vector2(-3.2,1.16),Vector2(-2.4,1.2),Vector2(2.,1.22),
		Vector2(5.,1.11),Vector2(4.,.917),Vector2(2.,.89),Vector2(-2.5,.89)]
	for i in 96:
		var a:=TAU*i/96.
		var b:=TAU*(i+1)/96.
		var u:=Vector3(0.,22.*cos(a),34.*sin(a))
		var v:=Vector3(0.,22.*cos(b),34.*sin(b))
		for k in section.size():
			var j:=(k+1)%section.size()
			var f:Vector3=rim+Vector3.RIGHT*side*section[k].x
			var g:Vector3=rim+Vector3.RIGHT*side*section[j].x
			var col:=LIP if k in [0,1,5,6,11] else SEAL
			var diode:=k==2 and i%8<6
			quad(f+u*section[k].y,f+v*section[k].y,g+v*section[j].y,g+u*section[j].y,tint if diode else col,1 if diode else 0)
		if i%4==0:
			var spoke:=u.normalized()
			var axis:=Vector3.RIGHT*side
			var frame:=Basis(spoke,axis.cross(spoke),axis)
			casing(rim+u*1.108-axis*3.75,Vector3(4.1,2.9,2.65),RIB,frame)
			var led:=rim+u*1.108-axis*5.12
			beam(led-spoke*1.15,led+spoke*1.15,.27,tint)
		for j in 6:
			var f:=rim+Vector3.RIGHT*side*(3.+9.5*j)
			var g:=f+Vector3.RIGHT*side*9.5
			quad(f+u,f+v,g+v,g+u,RIB if i%8==0 else SEAL)
			beam(f+u*.96,f+v*.96,.64,LIP,0)
			if i%6<5: beam(f+u*.939,f+v*.939,.38,tint)
