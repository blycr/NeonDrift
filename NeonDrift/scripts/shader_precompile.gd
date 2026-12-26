extends RefCounted
## Exhaustive frame-sliced shader & Vulkan pipeline precompiler.
## Runs automatically on first launch (or when engine/quality/revision changes),
## on every launch when set to "每次", or on demand from Settings.
const Geo = preload("res://scripts/geometry.gd")
const REVISION := "v2"

func signature(profile) -> String:
	return "%s-q%d-%s" % [Engine.get_version_info().get("string","4.8"),int(profile.settings.quality),REVISION]

func needs_precompile(profile) -> bool:
	return int(profile.settings.get("precompile",0))==1 or profile.shader_cache_sig!=signature(profile)

func _pipe_count() -> int:
	var total := 0
	for k in range(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS,RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION+1):
		total += RenderingServer.get_rendering_info(k)
	return total

func _is_spatial(mat: Variant) -> bool:
	if not (mat is Material): return false
	if mat is ShaderMaterial and mat.shader and mat.shader.get_mode()!=Shader.MODE_SPATIAL: return false
	return true

func _add_entry(mesh: Mesh, mat: Material, cast_shadow: bool, entries: Array, seen: Dictionary) -> void:
	if not mesh or not _is_spatial(mat): return
	var key := [mesh.get_rid(),mat.get_rid()]
	if seen.has(key): return
	seen[key] = mat
	entries.append({"mesh":mesh,"mat":mat,"shadow":cast_shadow})

func _collect_entries(node: Node, entries: Array, seen: Dictionary, multi_mats: Dictionary) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		var sh := mi.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mi.mesh:
			if mi.material_override: _add_entry(mi.mesh,mi.material_override,sh,entries,seen)
			if mi.material_overlay: _add_entry(mi.mesh,mi.material_overlay,sh,entries,seen)
			for s in mi.mesh.get_surface_count():
				var m := mi.mesh.surface_get_material(s)
				if m: _add_entry(mi.mesh,m,sh,entries,seen)
	elif node is MultiMeshInstance3D:
		var mmi := node as MultiMeshInstance3D
		if mmi.multimesh and mmi.multimesh.mesh:
			var mm := mmi.multimesh.mesh
			if mmi.material_override and _is_spatial(mmi.material_override):
				multi_mats[[mm.get_rid(),mmi.material_override.get_rid()]] = {"mesh":mm,"mat":mmi.material_override}
			if mmi.material_overlay and _is_spatial(mmi.material_overlay):
				multi_mats[[mm.get_rid(),mmi.material_overlay.get_rid()]] = {"mesh":mm,"mat":mmi.material_overlay}
			for s in mm.get_surface_count():
				var m := mm.surface_get_material(s)
				if m and _is_spatial(m):
					multi_mats[[mm.get_rid(),m.get_rid()]] = {"mesh":mm,"mat":m}
	for child in node.get_children():
		_collect_entries(child,entries,seen,multi_mats)

func run(game) -> void:
	if DisplayServer.get_name()=="headless" or game.precompiling: return
	game.precompiling = true
	game.precompile_progress = 0.0
	game.precompile_detail = "正在扫描着色器与渲染管线..."
	var prev_ui_vis: bool = game.ui.visible
	var prev_hud_vis: bool = game.hud.visible
	var prev_veil_vis: bool = game.ui.veil.visible
	var prev_pause_mix = game.ui.shade.get_shader_parameter("pause_mix")
	game.ui.show()
	game.ui.queue_redraw()
	await game.get_tree().process_frame

	var start_ms := Time.get_ticks_msec()
	var start_pipes := _pipe_count()
	var entries: Array = []
	var seen: Dictionary = {}
	var multi_mats: Dictionary = {}
	_collect_entries(game,entries,seen,multi_mats)

	var geo_builder := Geo.new()
	geo_builder.box(Vector3.ZERO,Vector3(.08,.08,.08),Color.WHITE)
	var geo_box := geo_builder.mesh(null)
	var std_box := BoxMesh.new()
	std_box.size = Vector3(.08,.08,.08)

	var night_rock_mat := Geo.paint(preload("res://shaders/night_rock.gdshader"))
	var lazy_mats := [
		game.road.skylight, game.road.deck_finish,
		game.traffic.art.launch_surface, game.traffic.art.field, game.traffic.art.beam,
		game.night.art.f.coat, game.night.art.f.echo, game.night.art.f.fire,
		game.night.art.herd.flesh,
		game.night.art.space.core, game.night.art.space.bolt,
		game.night.art.music.synth, game.night.art.music.pane, game.night.art.music.mirror, game.night.art.music.clone,
		game.night.art.river.current, game.night.art.river.medusa, game.night.art.river.waterfront,
		game.night.art.relay.meteor, game.night.art.relay.jets, game.night.art.relay.wake,
		night_rock_mat,
	]
	for lazy_mat in lazy_mats:
		if not _is_spatial(lazy_mat): continue
		_add_entry(geo_box,lazy_mat,true,entries,seen)
		_add_entry(std_box,lazy_mat,true,entries,seen)

	for d in game.traffic.art.designs.values():
		if d is Mesh:
			for s in d.get_surface_count():
				var m: Material = d.surface_get_material(s)
				if m: _add_entry(d,m,true,entries,seen)
	for gmesh in game.traffic.art.GRID:
		if gmesh is Mesh:
			for s in gmesh.get_surface_count():
				var m: Material = gmesh.surface_get_material(s)
				if m: _add_entry(gmesh,m,true,entries,seen)

	var unique_by_rid: Dictionary = {}
	for e in entries:
		var m: Material = e["mat"]
		unique_by_rid[m.get_rid()] = m
	for e in multi_mats.values():
		var m: Material = e["mat"]
		unique_by_rid[m.get_rid()] = m
	var unique_mats := unique_by_rid.values()

	var warmer := Node3D.new()
	warmer.position = Vector3(0.,0.,-8.)
	game.camera.add_child(warmer)

	# Stage 1: Real mesh vertex formats + opaque + directional shadows.
	var total_e := maxi(1,entries.size())
	var batch_size := 10
	for i in range(0,entries.size(),batch_size):
		var batch: Array[Node] = []
		var end := mini(i+batch_size,entries.size())
		for j in range(i,end):
			var e: Dictionary = entries[j]
			var mi := MeshInstance3D.new()
			mi.mesh = e["mesh"]
			mi.material_override = e["mat"]
			mi.extra_cull_margin = 16384.
			mi.scale = Vector3.ONE*.05
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
			warmer.add_child(mi)
			mi.force_update_transform()
			batch.append(mi)
		RenderingServer.force_draw(false,0.)
		for node in batch:
			warmer.remove_child(node)
			node.free()
		game.precompile_progress = lerpf(.05,.55,float(end)/float(total_e))
		game.precompile_detail = "编译 3D 着色器与网格管线 (%d/%d)" % [end,entries.size()]
		game.ui.queue_redraw()
		await game.get_tree().process_frame

	# Stage 2: Shadow-casting SpotLight + OmniLight + dynamic transparency variants.
	var spot := SpotLight3D.new()
	spot.shadow_enabled = true
	spot.spot_range = 30.
	spot.light_energy = 8.
	spot.position = Vector3(0.,2.,4.)
	spot.basis = Basis.looking_at(Vector3(0.,-2.,-4.),Vector3.UP)
	warmer.add_child(spot)
	spot.force_update_transform()
	var omni := OmniLight3D.new()
	omni.omni_range = 20.
	omni.light_energy = 4.
	omni.position = Vector3(2.,1.5,3.)
	warmer.add_child(omni)
	omni.force_update_transform()

	var total_u := maxi(1,unique_mats.size())
	var u_batch := 12
	for i in range(0,unique_mats.size(),u_batch):
		var batch: Array[Node] = []
		var end := mini(i+u_batch,unique_mats.size())
		for j in range(i,end):
			var mat: Material = unique_mats[j]
			for alpha_pass in [0.,0.45]:
				var mi := MeshInstance3D.new()
				mi.mesh = geo_box
				mi.material_override = mat
				mi.transparency = alpha_pass
				mi.extra_cull_margin = 16384.
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
				warmer.add_child(mi)
				mi.force_update_transform()
				batch.append(mi)
		RenderingServer.force_draw(false,0.)
		for node in batch:
			warmer.remove_child(node)
			node.free()
		game.precompile_progress = lerpf(.55,.85,float(end)/float(total_u))
		game.precompile_detail = "编译光照与半透明管线变体 (%d/%d)" % [end,unique_mats.size()]
		game.ui.queue_redraw()
		await game.get_tree().process_frame

	warmer.remove_child(spot)
	spot.free()
	warmer.remove_child(omni)
	omni.free()

	# Stage 3: MultiMesh instancing + CanvasItem post-process shaders.
	var mm_list := multi_mats.values()
	var total_m := maxi(1,mm_list.size())
	for i in mm_list.size():
		var e: Dictionary = mm_list[i]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.instance_count = 1
		mm.visible_instance_count = 1
		mm.mesh = e["mesh"]
		mm.set_instance_transform(0,Transform3D.IDENTITY)
		mm.set_instance_custom_data(0,Color.WHITE)
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = e["mat"]
		mmi.extra_cull_margin = 16384.
		warmer.add_child(mmi)
		mmi.force_update_transform()
		RenderingServer.force_draw(false,0.)
		warmer.remove_child(mmi)
		mmi.free()
		game.precompile_progress = lerpf(.85,.95,float(i+1)/float(total_m))
		game.precompile_detail = "编译实例化着色器 (%d/%d)" % [i+1,mm_list.size()]
		game.ui.queue_redraw()
		await game.get_tree().process_frame

	game.camera.remove_child(warmer)
	warmer.free()

	game.precompile_detail = "编译后处理着色器..."
	game.hud.show()
	game.ui.veil.show()
	game.ui.shade.set_shader_parameter("pause_mix",0.0)
	RenderingServer.force_draw(false,0.)
	game.ui.shade.set_shader_parameter("pause_mix",1.0)
	RenderingServer.force_draw(false,0.)
	game.hud.visible = prev_hud_vis
	game.ui.visible = prev_ui_vis
	game.ui.veil.visible = prev_veil_vis
	game.ui.shade.set_shader_parameter("pause_mix",prev_pause_mix)

	var sig := signature(game.profile)
	game.profile.shader_cache_sig = sig
	if game.ui.gallery.playing and game.ui.gallery.campaign:
		game.ui.gallery.campaign.shader_cache_sig = sig
		game.profile.save_ok = game.ui.gallery.campaign.save()
	else:
		game.profile.save()

	game.precompile_progress = 1.0
	game.precompile_detail = "着色器与管线编译完成"
	game.ui.queue_redraw()
	await game.get_tree().process_frame
	print("PRECOMPILE done | entries=%d | unique=%d | multi=%d | pipelines %d -> %d | ms=%d" % [
		entries.size(),unique_mats.size(),mm_list.size(),start_pipes,_pipe_count(),Time.get_ticks_msec()-start_ms])
	game.precompiling = false
	game.ui.queue_redraw()
