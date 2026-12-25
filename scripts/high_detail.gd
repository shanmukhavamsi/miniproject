extends RefCounted
class_name HighDetail

## The six approved GLBs are imported as Godot PackedScenes.
## Their authored PBR materials and texture maps are retained intact.

const GREEN: String = "res://assets/green_sedan.glb"
const BLACK: String = "res://assets/black_sedan.glb"
const MAN: String = "res://assets/casual_man.glb"
const RUNNER: String = "res://assets/street_runner.glb"
const CITY_BUILDING: String = "res://assets/realistic_city_building.glb"
const CORNER_BUILDING: String = "res://assets/city_block_corner_building.glb"

static func imported_model(path:String)->Node3D:
	var model_resource:Resource=load(path)
	if model_resource is PackedScene:
		var instance:Node= (model_resource as PackedScene).instantiate()
		if instance is Node3D:
			return instance as Node3D
	push_error("Approved 3D model missing or invalid: "+path)
	return Node3D.new()

static func add_car(parent:Node3D,path:String)->Node3D:
	var visual:Node3D=imported_model(path)
	visual.name="ImportedPBRCar"
	# Original GLB bounds approximately 0.82 x 0.61 x 1.9 m.
	# 2.42x gives a 4.59 m long real-size sedan, ~1.99 m width, 1.47 m high.
	# The imported model is centered on origin, so raise it to road level.
	visual.scale=Vector3.ONE*2.42
	# The approved sedan GLBs have bright headlamps at +Z and red tail lamps at -Z.
	# Godot car physics advances along -Z; rotate mesh so the front faces -Z.
	visual.rotation.y=PI
	visual.position=Vector3(0,.735,0)
	parent.add_child(visual)
	return visual

static func add_character(parent:Node3D,path:String)->Dictionary:
	var visual:Node3D=imported_model(path)
	visual.name="ImportedRiggedHuman"
	# Site specifies metres, ground at Y=0, face +Z.
	# Godot gameplay uses -Z as character forward.
	visual.rotation.y=PI
	parent.add_child(visual)
	var animator:AnimationPlayer=visual.find_child("AnimationPlayer",true,false) as AnimationPlayer
	return {"visual":visual,"animator":animator,"last_clip":""}

static func play_clip(state:Dictionary,clip:String,blend:float=.18)->void:
	var anim:AnimationPlayer=state.get("animator") as AnimationPlayer
	if anim==null:return
	if state.get("last_clip","")==clip:return
	var chosen:String=""
	for name:String in anim.get_animation_list():
		var last:String=name.get_slice("/",name.get_slice_count("/")-1)
		if last.to_lower()==clip.to_lower():
			chosen=name
			break
	if chosen=="":
		push_warning("Animated human clip missing: "+clip)
		return
	anim.play(chosen,blend)
	state["last_clip"]=clip

static func add_building(parent:Node3D,path:String,height:float)->Node3D:
	var visual:Node3D=imported_model(path)
	visual.name="ImportedArchitecturalPBRFacade"
	# Source building model bounds are ~1.9 m high, centered at Y=0.
	var factor:float=height/1.90
	visual.scale=Vector3.ONE*factor
	visual.position=Vector3(0,height*.50,0)
	parent.add_child(visual)
	return visual
