extends RefCounted
## Mesh assets are baked with assets/source_models/Surface/fleet.py and converted to indexed Godot resources.
## Vertex RGB carries the material tile, cavity visibility and bevel wear.
const FLEET := {
	&"interceptor":preload("res://assets/fleet/interceptor.res"),
	&"hauler":preload("res://assets/fleet/hauler.res"),
	&"racer":preload("res://assets/fleet/racer.res"),
	&"patrol":preload("res://assets/fleet/patrol.res")
}

static func finish() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader=preload("res://shaders/fleet.gdshader")
	mat.set_shader_parameter("enamel",preload("res://assets/fleet/enamel.png"))
	mat.set_shader_parameter("orm",preload("res://assets/fleet/orm.png"))
	mat.set_shader_parameter("relief",preload("res://assets/fleet/relief.png"))
	mat.set_shader_parameter("markings",preload("res://assets/fleet/markings.png"))
	mat.set_shader_parameter("emit",preload("res://assets/fleet/emit.png"))
	return mat

static func build(mat: ShaderMaterial, design:=&"interceptor") -> ArrayMesh:
	var mesh: ArrayMesh=FLEET[design]
	mesh.surface_set_material(0,mat)
	return mesh
