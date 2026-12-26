extends RefCounted
class_name HighDetail

## The six approved GLBs are imported as Godot PackedScenes.
## Their authored PBR materials and texture maps are retained intact.

const GREEN: String = "res://assets/green_sedan_rigged.glb"
const BLACK: String = "res://assets/black_sedan_rigged.glb"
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

static func add_fleet_vehicle(parent:Node3D,key:String)->Node3D:
	# Builds every approved vehicle at metre scale. Original PBR metallic,
	# roughness and normal maps remain supplied by the imported GLB.
	var spec:Dictionary=VehicleCatalog.get_spec(key)
	var path:String=VehicleCatalog.model_path(key)
	var model:Node3D=imported_model(path)
	model.name="ApprovedPBR_"+key
	var source_length:float=1.9
	var desired_length:float=float(spec["length"])
	var scale_:float=desired_length/source_length
	model.scale=Vector3.ONE*scale_
	model.rotation.y=PI
	var lower:float=float(VehicleCatalog.MIN_Y.get(key,-.3))
	model.position=Vector3(0,-lower*scale_+.03,0)
	parent.add_child(model)
	return model

static func paint_vehicle(visual:Node3D,key:String,color:String)->void:
	# "original" returns original diffuse material. Other colors replace
	# only the atlas albedo, not its normal or roughness texture.
	for child:Node in visual.find_children("*","MeshInstance3D",true,false):
		var instance:MeshInstance3D=child as MeshInstance3D
		if instance==null or instance.mesh==null:continue
		for surface:int in range(instance.mesh.get_surface_count()):
			var original:Material=instance.mesh.surface_get_material(surface)
			if original==null:
				original=instance.get_active_material(surface)
			if original==null:continue
			if color=="original":
				instance.set_surface_override_material(surface,null)
			elif original is BaseMaterial3D:
				var texture_path:String=VehicleCatalog.paint_path(key,color)
				if not ResourceLoader.exists(texture_path):
					push_error("Approved paint map missing: "+texture_path)
					continue
				var new_material:BaseMaterial3D=original.duplicate() as BaseMaterial3D
				new_material.albedo_texture=load(texture_path)
				instance.set_surface_override_material(surface,new_material)

# The original CC0 sedans had all 4 wheels fused into one mesh.
# The build step splits the ORIGINAL triangles into named wheel pivots; UVs,
# normals, geometry and the approved textures remain unchanged.
static func fleet_wheel_nodes(visual:Node3D,kind:String)->Dictionary:
	var nodes:Dictionary={}
	var names:Array[String]=["Wheel_F","Wheel_R"]
	if kind!="bike":
		names=["Wheel_FL","Wheel_FR","Wheel_RL","Wheel_RR"]
	for name:String in names:
		var pivot:Node3D=visual.find_child(name,true,false) as Node3D
		var rolling:Node3D=visual.find_child(name+"_Roll",true,false) as Node3D
		if pivot!=null and rolling!=null:
			nodes[name]={"steering_pivot":pivot,"roll_pivot":rolling}
		else:
			push_error("Approved fleet wheel rig missing: "+name)
	return nodes

static func car_wheel_nodes(visual:Node3D)->Dictionary:
	var wheels:Dictionary={}
	for name:String in ["Wheel_FL","Wheel_FR","Wheel_RL","Wheel_RR"]:
		var pivot:Node3D=visual.find_child(name,true,false) as Node3D
		if pivot==null:
			push_error("Missing original sedan wheel: "+name)
			continue
		var roll:Node3D=visual.find_child(name+"_Roll",true,false) as Node3D
		if roll==null:
			push_error("Missing rolling wheel pivot: "+name)
			continue
		wheels[name]={"steering_pivot":pivot,"roll_pivot":roll}
	return wheels

static func animate_wheels(wheels:Dictionary,travel_m:float,steer:float,delta:float,radius:float=.339)->void:
	# Each category's real wheel radius affects rotation speed.
	var radians:float=travel_m/maxf(radius,.10)
	for wheel:String in wheels.keys():
		var data:Dictionary=wheels[wheel]
		var pivot:Node3D=data["steering_pivot"] as Node3D
		var roll:Node3D=data["roll_pivot"] as Node3D
		if pivot==null or roll==null:
			continue
		roll.rotate_x(radians)
		var target:float=-steer*.40 if wheel.ends_with("FL") or wheel.ends_with("FR") or wheel=="Wheel_F" else 0.0
		pivot.rotation.y=lerp_angle(pivot.rotation.y,target,clampf(delta*12.0,0.0,1.0))

# Driver front door is Door_R in the source vehicle coordinates.
# The GLB vehicle mesh itself is rotated PI so source +X faces game left.
static func find_driver_door(visual:Node3D)->Node3D:
	return visual.find_child("Door_R",true,false) as Node3D

static func has_valid_door_rig(visual:Node3D)->bool:
	return visual.find_child("Door_R",true,false)!=null and visual.find_child("Door_L",true,false)!=null

static func add_character(parent:Node3D,path:String)->Dictionary:
	var visual:Node3D=imported_model(path)
	visual.name="ImportedRiggedHuman"
	# Site specifies metres, ground at Y=0, face +Z.
	# Godot gameplay uses -Z as character forward.
	visual.rotation.y=PI
	parent.add_child(visual)
	var animator:AnimationPlayer=visual.find_child("AnimationPlayer",true,false) as AnimationPlayer
	# glTF imports do not necessarily mark Idle/Walk/Run as looping.
	# Without this, Run finishes after 0.7 seconds and freezes the last pose.
	if animator!=null:
		for animation_name:String in animator.get_animation_list():
			var short_name:String=animation_name.get_slice("/",animation_name.get_slice_count("/")-1)
			if short_name.to_lower() in ["idle","walk","run","jog","sprint"]:
				var clip:Animation=animator.get_animation(animation_name)
				if clip!=null:
					clip.loop_mode=Animation.LOOP_LINEAR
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
	var resource:Animation=anim.get_animation(chosen)
	if resource!=null and resource.loop_mode!=Animation.LOOP_LINEAR:
		resource.loop_mode=Animation.LOOP_LINEAR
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

static func forward_for_yaw(yaw:float)->Vector3:
	return Vector3(-sin(yaw),0,-cos(yaw))

static func right_for_yaw(yaw:float)->Vector3:
	return Vector3(cos(yaw),0,-sin(yaw))
