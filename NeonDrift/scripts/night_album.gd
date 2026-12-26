extends RefCounted
## Only the game's own viewport is sampled, once per finish. The wide crop
## omits the instruments without hiding them for a frame during play.
const DIR:="user://night_album"
const WIDTH:=1536
const SPOTS:=[0.,5950.,3870.,1880.,0.,4580.,3510.,8150.,0.]
var photos:={}
var temporary:={}
var current:={}
var journey:={}
var image:Image
var serial:=0
var pending:=false
var loaded:=false
var status:=""
var race:=-1
var enabled:=true

func reset(id:int) -> void:
	serial+=1
	race=id
	pending=false
	current={}
	image=null
	status=""

func _ready_for(n) -> bool:
	match race:
		0: return (n.hit_id>=1 and n.pulse>.34 and n.pulse<.61) or n.u>=8150.
		# At contact the chase camera is only a few frames behind the shards.
		4: return (n.hit_id>=0 and n.pulse>.94 and n.pulse<.985) or n.u>=7810.
		8: return n.g.eclipse.finish and n.g.eclipse.pierce>=.089
	return n.u>=SPOTS[race]

func watch(n) -> void:
	if not enabled or race<0 or pending or image!=null or not current.is_empty():return
	var game=n.g
	if game.phase!=game.Phase.RUNNING or not _ready_for(n) or DisplayServer.get_name()=="headless":return
	pending=true
	RenderingServer.frame_post_draw.connect(_expose.bind(game,serial),CONNECT_ONE_SHOT)

func _expose(game,which:int) -> void:
	if which!=serial:return
	pending=false
	if not is_instance_valid(game) or game.phase!=game.Phase.RUNNING:return
	var src:Image=game.get_viewport().get_texture().get_image()
	if not src or src.is_empty():return
	var w:=src.get_width()
	var h:=src.get_height()
	var width:=mini(w,roundi(h*16./9.))
	var height:=mini(h,roundi(w*9./16.))
	var start:=.188 if race==5 else .146
	var crop:=Rect2i((w-width)/2,(h-height)/2+roundi(height*start),width,roundi(height*.632))
	image=src.get_region(crop)

func _file(id:int,side:int) -> String:
	return DIR+"/%02d"%(id+1)+("_b" if side else "")

func _read(id:int,side:int) -> Dictionary:
	var file:=_file(id,side)
	if not FileAccess.file_exists(file+".json") or not FileAccess.file_exists(file+".jpg"):return {}
	var data:=FileAccess.open(file+".json",FileAccess.READ)
	if not data or data.get_length()>2048:return {}
	var entry=JSON.parse_string(data.get_as_text())
	if typeof(entry)!=TYPE_DICTIONARY or not entry.has_all(["hits","total","clock","peak","rank","bonus","sha"]):return {}
	if typeof(entry.sha)!=TYPE_STRING or entry.sha.length()!=64:return {}
	entry.erase("picture")
	entry["revision"]=entry.get("revision",0)
	for key in ["hits","total","clock","peak","rank","bonus","revision"]:
		if typeof(entry[key]) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(entry[key]) or entry[key]<0. or entry[key]>9999999.:return {}
	if entry.total<1 or entry.total>10 or entry.hits>entry.total:return {}
	var jpg:=FileAccess.open(file+".jpg",FileAccess.READ)
	if not jpg or jpg.get_length()>3000000 or FileAccess.get_sha256(file+".jpg")!=entry.sha:return {}
	entry["side"]=side
	return entry

func load_book() -> void:
	if loaded: return
	loaded=true
	for id in 9:
		for side in 2:
			var entry:=_read(id,side)
			if entry.is_empty():continue
			if not photos.has(id) or entry.revision>photos[id].revision:photos[id]=entry

func earned_stars() -> int:
	load_book()
	var mask:=0
	for i in 8:
		if photos.has(i) and photos[i].hits>=ceili(photos[i].total*.6):mask|=1<<i
	return mask

func _replace(file:String,contents:PackedByteArray) -> bool:
	var tmp:=file+".new"
	var out:=FileAccess.open(tmp,FileAccess.WRITE)
	if not out:return false
	out.store_buffer(contents)
	out.flush()
	var ok:=out.get_error()==OK
	out.close()
	if not ok:return false
	return DirAccess.rename_absolute(tmp,file)==OK

func _save(id:int,entry:Dictionary) -> bool:
	if DirAccess.make_dir_recursive_absolute(DIR)!=OK:return false
	# Write to the older of two slots. A crash or a full disk between the
	# image and the metadata leaves the previously committed pair intact.
	entry["side"]=1-int(photos[id].side) if photos.has(id) else 0
	entry["revision"]=int(photos[id].revision)+1 if photos.has(id) else 1
	var path:=_file(id,entry.side)
	var jpg:=image.save_jpg_to_buffer(.93)
	if jpg.is_empty() or not _replace(path+".jpg",jpg): return false
	var meta:=entry.duplicate()
	meta.erase("picture")
	meta["sha"]=FileAccess.get_sha256(path+".jpg")
	if meta.sha.length()!=64:return false
	return _replace(path+".json",JSON.stringify(meta).to_utf8_buffer())

func finish(n) -> void:
	if image==null:return
	var g=n.g
	load_book()
	if image.get_width()>WIDTH: image.resize(WIDTH,roundi(WIDTH*image.get_height()/float(image.get_width())),Image.INTERPOLATE_BILINEAR)
	current={"hits":n.hits,"total":n.target_count(),"clock":g.elapsed,"peak":roundi(g.arcade.peak_speed*3.6),
		"rank":0 if race==8 else g.traffic.rank,"bonus":n.gained,"picture":ImageTexture.create_from_image(image)}
	# Credits reflect this drive, even if the saved best is an older photo.
	journey[race]=current
	if g.demo or g.story.auto or g.story.preview>0. or not g.check_id.is_empty():
		if not photos.has(race): temporary[race]=current
		status="仅本次试玩" if not g.demo else "自动驾驶"
	elif photos.has(race) and photos[race].hits>n.hits:
		status="已保留命中更多的一张"
	elif _save(race,current):
		photos[race]=current
		temporary.erase(race)
		status="已收录"
	else:
		temporary[race]=current
		status="照片保存失败"
		push_warning("Could not save the race photo for course %d"%(race+1))
	print("PHOTO race=",race," ",status," size=",image.get_size())
	image=null

func get_photo(id:int,live:=false) -> Dictionary:
	if live and race==id and not current.is_empty():return current
	if temporary.has(id):return temporary[id]
	if not photos.has(id):return {}
	var card:Dictionary=photos[id]
	if not card.has("picture"):
		var pic:=Image.load_from_file(_file(id,card.side)+".jpg")
		if not pic or pic.is_empty():
			photos.erase(id)
			return {}
		card.picture=ImageTexture.create_from_image(pic)
	return card

func available() -> int:
	var count:=0
	for i in 9:
		if photos.has(i) or temporary.has(i):count+=1
	return count
