extends RefCounted
## A 5 m recording, resampled in time for the ship and by distance for the
## stopwatch. Stopping for a minute never grows the recording.
const Route=preload("res://scripts/night_route.gd")
const SAMPLE:=5.
const COUNT:=601
var ticks:=PackedFloat32Array()
var poses:=PackedVector3Array()
var count:=0
var first:=-1.
var second:=-1.
var split:=0.
var delta:=0.
var complete:=false
var distance:=0.
var pose:=Vector3.ZERO
var index:=0
var previous:=Vector3.ZERO

func _init() -> void:
	ticks.resize(COUNT)
	poses.resize(COUNT)

func reset() -> void:
	count=0
	first=-1.
	second=-1.
	split=0.
	delta=0.
	complete=false
	pose=Vector3.ZERO
	previous=Vector3.ZERO
	distance=0.
	index=0

func step(old:float,u:float,now:float,dt:float,p) -> void:
	if complete: return
	var body:=Vector3(p.lateral,p.air,p.shell.rotation.z)
	if first<0. and old>Route.ECHO_IN: return
	var span:=maxf(.00001,u-old)
	while count<COUNT:
		var at:=Route.ECHO_IN+SAMPLE*count
		if at>u: break
		var k:=clampf((at-old)/span,0.,1.)
		var instant:=now-dt*(1.-k)
		if count==0:first=instant
		ticks[count]=instant-first
		poses[count]=previous.lerp(body,k)
		count+=1
	previous=body
	if count<COUNT: return
	if second<0.:
		split=ticks[COUNT-1]
		second=first+split
	var run:=now-second
	if u>=Route.ECHO_OUT:
		run-=(u-Route.ECHO_OUT)/span*dt
		complete=true
	var k:=clampf((u-Route.ECHO_MID)/SAMPLE,0.,COUNT-1.)
	var lo:=mini(floori(k),COUNT-2)
	delta=lerpf(ticks[lo],ticks[lo+1],k-lo)-run
	while index<COUNT-2 and ticks[index+1]<run: index+=1
	var blend:=clampf((run-ticks[index])/maxf(.00001,ticks[index+1]-ticks[index]),0.,1.)
	distance=Route.ECHO_MID+SAMPLE*(index+blend)+maxf(0.,run-split)*maxf(35.,SAMPLE/maxf(.001,ticks[COUNT-1]-ticks[COUNT-2]))
	pose=poses[index].lerp(poses[index+1],blend)

func result() -> String:
	if not complete: return "首段计时  %.2f 秒"%split
	if absf(delta)<.005: return "与自己同时冲线"
	return ("快了 %.2f 秒" if delta>0. else "慢了 %.2f 秒")%absf(delta)
