extends Node3D
class_name VehicleLampRig

# Original body/paint/normal materials are untouched. Each approved model
# gets two lightweight conforming lamp surfaces, cached per vehicle model.
# They are invisible when off, preserving the original daytime fixtures.
static var mesh_cache:Dictionary={}
static var _front_material:ShaderMaterial
static var _tail_material:ShaderMaterial
static var _brake_material:ShaderMaterial
var front:MeshInstance3D
var rear:MeshInstance3D
var night_on:bool=false
var brake_on:bool=false
var front_anchor:Vector3=Vector3.ZERO
var rear_anchor:Vector3=Vector3.ZERO

static func _material(tint:Color,brightness:float)->ShaderMaterial:
	var m:=ShaderMaterial.new()
	m.shader=preload("res://scripts/vehicle_lamp.gdshader")
	m.set_shader_parameter("lamp_tint",tint)
	m.set_shader_parameter("lamp_brightness",brightness)
	return m

static func _ensure_materials()->void:
	if _front_material!=null:return
	_front_material=_material(Color("fff2d7"),2.6)
	_tail_material=_material(Color("ff2516"),.78)
	_brake_material=_material(Color("ff180c"),2.8)

static func _mesh(data:Array,compression:Vector3)->ArrayMesh:
	# Flat source-calibrated triangle vertices: x, y, z, lens luminance.
	var vertices:=PackedVector3Array()
	var colors:=PackedColorArray()
	for i:int in range(0,data.size(),4):
		vertices.append(Vector3(float(data[i]),float(data[i+1]),float(data[i+2]))*compression)
		var value:float=float(data[i+3])
		colors.append(Color(value,value,value,1.0))
	var mesh:=ArrayMesh.new()
	if not vertices.is_empty():
		var arrays:Array=[]
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=vertices
		arrays[Mesh.ARRAY_COLOR]=colors
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

func setup(key:String,compression:Vector3=Vector3.ONE)->void:
	name="CalibratedVehicleLamps"
	_ensure_materials()
	var layout:Dictionary=VehicleLampLayout.DATA.get(key,{})
	if layout.is_empty():
		push_error("Missing calibrated approved vehicle lamps "+key)
		return
	if not mesh_cache.has(key):
		mesh_cache[key]=[_mesh(layout["front"],compression),_mesh(layout["rear"],compression)]
	var cached:Array=mesh_cache[key]
	front=MeshInstance3D.new()
	front.name="FrontHeadlampLenses"
	front.mesh=cached[0]
	front.material_override=_front_material
	front.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(front)
	rear=MeshInstance3D.new()
	rear.name="RearTailBrakeLenses"
	rear.mesh=cached[1]
	rear.material_override=_tail_material
	rear.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rear)
	var front_point:Array=layout["front_anchor"]
	var rear_point:Array=layout["rear_anchor"]
	front_anchor=Vector3(float(front_point[0]),float(front_point[1]),float(front_point[2]))*compression
	rear_anchor=Vector3(float(rear_point[0]),float(rear_point[1]),float(rear_point[2]))*compression
	set_state(false,false)

func set_state(night:bool,braking:bool)->void:
	night_on=night
	brake_on=braking
	if front!=null:front.visible=night
	if rear!=null:
		rear.visible=night or braking
		rear.material_override=_brake_material if braking else _tail_material

func is_front_lit()->bool:
	return is_instance_valid(front) and front.visible

func is_rear_lit()->bool:
	return is_instance_valid(rear) and rear.visible

func rear_brightness()->float:
	if not is_rear_lit():return 0.0
	return float((rear.material_override as ShaderMaterial).get_shader_parameter("lamp_brightness"))
