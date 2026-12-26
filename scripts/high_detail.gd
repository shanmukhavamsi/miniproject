extends RefCounted
class_name HighDetail

## The six approved GLBs are imported as Godot PackedScenes.
## Their authored PBR materials and texture maps are retained intact.

const GREEN: String = "res://assets/green_sedan_rigged.glb"
const BLACK: String = "res://assets/black_sedan_rigged.glb"
const MAN: String = "res://assets/casual_man.glb"
const HERO: String = "res://assets/coastline_hero.glb"
const RUNNER: String = "res://assets/street_runner.glb"
const CITY_BUILDING: String = "res://assets/realistic_city_building.glb"
const CORNER_BUILDING: String = "res://assets/city_block_corner_building.glb"

static var model_metrics:Dictionary={}
static var wheel_metrics:Dictionary={}

# Precomputed from the exact v0.10 approved imported geometry. Runtime
# never scans every indexed triangle merely to start a mobile session.
# Desktop regression tests still calculate original bounds independently.
static func seed_mobile_metrics()->void:
	if model_metrics.is_empty():
		model_metrics={
			"green_sedan":{"scale":2.42450329615383,"lower":-0.30329784750938,"compression":Vector3(1.0,1.0,1.0)},
			"black_sedan":{"scale":2.47509258104852,"lower":-0.30797797441483,"compression":Vector3(1.0,1.0,1.0)},
			"silver_sedan_car":{"scale":2.37072660650367,"lower":-0.31258064508438,"compression":Vector3(1.0,1.0,1.0)},
			"black_suv":{"scale":2.6267535376802,"lower":-0.41596674919128,"compression":Vector3(1.0,1.0,1.0)},
			"black_crossover_suv":{"scale":2.47609809128803,"lower":-0.3403163254261,"compression":Vector3(1.0,1.0,1.0)},
			"blue_pickup_truck":{"scale":2.81458290446909,"lower":-0.39357396960258,"compression":Vector3(1.0,1.0,1.0)},
			"yellow_taxi_cab":{"scale":2.39886880077572,"lower":-0.35700005292892,"compression":Vector3(1.0,1.0,1.0)},
			"blue_sport_bike_motorcycle":{"scale":1.17409166385068,"lower":-0.64632874727249,"compression":Vector3(1.0,1.0,1.0)},
			"black_cruiser_motorcycle":{"scale":1.30740059292504,"lower":-0.5354517698288,"compression":Vector3(1.0,1.0,1.0)},
			"cafe_racer_motorcycle":{"scale":1.21093523474872,"lower":-0.57783567905426,"compression":Vector3(1.0,1.0,1.0)},
			"blue_motocross_bike":{"scale":1.20061326483122,"lower":-0.66305530071259,"compression":Vector3(1.0,1.0,1.0)},
			"city_transit_bus":{"scale":5.65052654374498,"lower":-0.35666072368622,"compression":Vector3(1.0,1.0,1.0)},
			"indian_state_transport_bus":{"scale":6.06877122369436,"lower":-0.30763947963715,"compression":Vector3(0.5066129565239,0.45844545960426,1.0)},
			"coach_tour_bus":{"scale":6.32795851491019,"lower":-0.3326667547226,"compression":Vector3(1.0,1.0,1.0)},
			"luxury_sleeper_bus":{"scale":6.49265710952455,"lower":-0.37613990902901,"compression":Vector3(1.0,1.0,1.0)},
		}
	if wheel_metrics.is_empty():
		wheel_metrics={
			"ApprovedPBR_green_sedan/Wheel_FL_Roll":0.1542833596468,
			"ApprovedPBR_green_sedan/Wheel_FR_Roll":0.15429784357548,
			"ApprovedPBR_green_sedan/Wheel_RL_Roll":0.15023270249367,
			"ApprovedPBR_green_sedan/Wheel_RR_Roll":0.15010243654251,
			"ApprovedPBR_black_sedan/Wheel_FL_Roll":0.15566647052765,
			"ApprovedPBR_black_sedan/Wheel_FR_Roll":0.1554998755455,
			"ApprovedPBR_black_sedan/Wheel_RL_Roll":0.15397796034813,
			"ApprovedPBR_black_sedan/Wheel_RR_Roll":0.15362301468849,
			"ApprovedPBR_silver_sedan_car/Wheel_FL_Roll":0.14969876408577,
			"ApprovedPBR_silver_sedan_car/Wheel_FR_Roll":0.15258064866066,
			"ApprovedPBR_silver_sedan_car/Wheel_RL_Roll":0.15101088583469,
			"ApprovedPBR_silver_sedan_car/Wheel_RR_Roll":0.15045331418514,
			"ApprovedPBR_black_suv/Wheel_FL_Roll":0.17937728762627,
			"ApprovedPBR_black_suv/Wheel_FR_Roll":0.17996674776077,
			"ApprovedPBR_black_suv/Wheel_RL_Roll":0.17949947714806,
			"ApprovedPBR_black_suv/Wheel_RR_Roll":0.17947071790695,
			"ApprovedPBR_black_crossover_suv/Wheel_FL_Roll":0.16472004354,
			"ApprovedPBR_black_crossover_suv/Wheel_FR_Roll":0.16531632840633,
			"ApprovedPBR_black_crossover_suv/Wheel_RL_Roll":0.16266913712025,
			"ApprovedPBR_black_crossover_suv/Wheel_RR_Roll":0.1629890948534,
			"ApprovedPBR_blue_pickup_truck/Wheel_FL_Roll":0.17120209336281,
			"ApprovedPBR_blue_pickup_truck/Wheel_FR_Roll":0.17157396674156,
			"ApprovedPBR_blue_pickup_truck/Wheel_RL_Roll":0.16487391293049,
			"ApprovedPBR_blue_pickup_truck/Wheel_RR_Roll":0.16536976397038,
			"ApprovedPBR_yellow_taxi_cab/Wheel_FL_Roll":0.1630000770092,
			"ApprovedPBR_yellow_taxi_cab/Wheel_FR_Roll":0.16184240579605,
			"ApprovedPBR_yellow_taxi_cab/Wheel_RL_Roll":0.16222587227821,
			"ApprovedPBR_yellow_taxi_cab/Wheel_RR_Roll":0.16259488463402,
			"ApprovedPBR_blue_sport_bike_motorcycle/Wheel_F_Roll":0.32181480526924,
			"ApprovedPBR_blue_sport_bike_motorcycle/Wheel_R_Roll":0.32332867383957,
			"ApprovedPBR_black_cruiser_motorcycle/Wheel_F_Roll":0.29023897647858,
			"ApprovedPBR_black_cruiser_motorcycle/Wheel_R_Roll":0.29345178604126,
			"ApprovedPBR_cafe_racer_motorcycle/Wheel_F_Roll":0.31218358874321,
			"ApprovedPBR_cafe_racer_motorcycle/Wheel_R_Roll":0.3128357231617,
			"ApprovedPBR_blue_motocross_bike/Wheel_F_Roll":0.3170553445816,
			"ApprovedPBR_blue_motocross_bike/Wheel_R_Roll":0.31637436151505,
			"ApprovedPBR_city_transit_bus/Wheel_FL_Roll":0.11888781189919,
			"ApprovedPBR_city_transit_bus/Wheel_FR_Roll":0.11928510665894,
			"ApprovedPBR_city_transit_bus/Wheel_RL_Roll":0.11539347469807,
			"ApprovedPBR_city_transit_bus/Wheel_RR_Roll":0.11566074192524,
			"ApprovedPBR_indian_state_transport_bus/Wheel_FL_Roll":0.07068412005901,
			"ApprovedPBR_indian_state_transport_bus/Wheel_FR_Roll":0.07093052566051,
			"ApprovedPBR_indian_state_transport_bus/Wheel_RL_Roll":0.07108162343502,
			"ApprovedPBR_indian_state_transport_bus/Wheel_RR_Roll":0.07041473686695,
			"ApprovedPBR_coach_tour_bus/Wheel_FL_Roll":0.10857920348644,
			"ApprovedPBR_coach_tour_bus/Wheel_FR_Roll":0.10854272544384,
			"ApprovedPBR_coach_tour_bus/Wheel_RL_Roll":0.1086667329073,
			"ApprovedPBR_coach_tour_bus/Wheel_RR_Roll":0.1086667329073,
			"ApprovedPBR_luxury_sleeper_bus/Wheel_FL_Roll":0.11564669013023,
			"ApprovedPBR_luxury_sleeper_bus/Wheel_FR_Roll":0.11605861783028,
			"ApprovedPBR_luxury_sleeper_bus/Wheel_RL_Roll":0.11548227071762,
			"ApprovedPBR_luxury_sleeper_bus/Wheel_RR_Roll":0.11613991856575,
		}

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
	# Normalize the one oversized source coach while keeping each wheel's
	# radial Y/Z scale identical. The visible mesh now fits the catalog hull.
	parent.add_child(model)
	# Bounds are measured once per approved resource, not for every parked
	# or traffic instance; all instances share identical original meshes.
	var metrics:Dictionary=model_metrics.get(key,{})
	if metrics.is_empty():
		var original_bounds:AABB=mesh_bounds_in(model,model)
		var compression:Vector3=Vector3.ONE
		if key=="indian_state_transport_bus":
			var target_factor:float=float(spec["length"])/original_bounds.size.z
			compression=Vector3(float(spec["width"])/(original_bounds.size.x*target_factor),float(spec["height"])/(original_bounds.size.y*target_factor),1.0)
			normalize_bus_shape(model,compression)
		var bounds:AABB=mesh_bounds_in(model,model)
		metrics={"scale":float(spec["length"])/maxf(bounds.size.z,.1),"lower":wheel_contact_y(model),"compression":compression}
		model_metrics[key]=metrics
	elif key=="indian_state_transport_bus":
		normalize_bus_shape(model,metrics["compression"])
	var scale_:float=float(metrics["scale"])
	model.scale=Vector3.ONE*scale_
	model.rotation.y=PI
	model.position=Vector3(0,-float(metrics["lower"])*scale_+.015,0)
	return model

# Read only actual indexed mesh vertices. The source glTF splits triangles
# sharing attribute accessors, so a naive full accessor AABB can be wrong.
static func mesh_bounds_in(root:Node3D,space:Node3D)->AABB:
	var bounds:=AABB()
	var started:bool=false
	var inverse:Transform3D=space.global_transform.affine_inverse()
	for child:Node in root.find_children("*","MeshInstance3D",true,false):
		var instance:=child as MeshInstance3D
		if instance==null or instance.mesh==null:continue
		var xf:Transform3D=inverse*instance.global_transform
		for surface:int in range(instance.mesh.get_surface_count()):
			var arrays:Array=instance.mesh.surface_get_arrays(surface)
			var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
			var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
			# Godot importer already compacts each surface; use indexed vertices
			# anyway so unused source vertices cannot shift tire ground height.
			if indices.is_empty():
				for v:Vector3 in vertices:
					var p:Vector3=xf*v
					if not started:
						bounds=AABB(p,Vector3.ZERO)
						started=true
					else:bounds=bounds.expand(p)
			else:
				for i:int in indices:
					var p:Vector3=xf*vertices[i]
					if not started:
						bounds=AABB(p,Vector3.ZERO)
						started=true
					else:bounds=bounds.expand(p)
	return bounds

static func wheel_contact_y(model:Node3D)->float:
	var lower:float=INF
	for name:String in ["Wheel_FL","Wheel_FR","Wheel_RL","Wheel_RR","Wheel_F","Wheel_R"]:
		var roll:=model.find_child(name+"_Roll",true,false) as Node3D
		if roll==null:continue
		var bounds:AABB=mesh_bounds_in(roll,model)
		lower=minf(lower,bounds.position.y)
	return lower if lower!=INF else mesh_bounds_in(model,model).position.y

static func normalize_bus_shape(model:Node3D,compression:Vector3)->void:
	# Source bus body has an abnormally large width/height. Compress those
	# static surfaces around original origin, but scale tire radial Y and Z
	# equally around its own axle so tires remain round. Hinges stay at their
	# corrected body position with the door surface compressed identically.
	for part:Node in model.get_children():
		var node:=part as Node3D
		if node==null:continue
		var pivot:Vector3=node.position
		node.position=pivot*compression
		if node is MeshInstance3D:
			node.scale*=compression
			continue
		var factors:Vector3=compression
		if str(node.name).begins_with("Wheel_"):
			factors.z=compression.y
		for descendant:Node in node.find_children("*","MeshInstance3D",true,false):
			var mesh:=descendant as MeshInstance3D
			mesh.scale*=factors
			mesh.position*=factors

static func wheel_data(pivot:Node3D,roll:Node3D)->Dictionary:
	var metric_key:String=str(pivot.get_parent().name)+"/"+str(roll.name)
	if not wheel_metrics.has(metric_key):
		var bounds:AABB=mesh_bounds_in(roll,roll)
		wheel_metrics[metric_key]=maxf(-bounds.position.y,.02)
	var true_radius:float=float(wheel_metrics[metric_key])*roll.global_transform.basis.x.length()
	return {"steering_pivot":pivot,"roll_pivot":roll,"radius_m":true_radius,"angle":0.0}

static func paint_vehicle(visual:Node3D,key:String,color:String)->void:
	# "original" returns original diffuse material. Other colors replace
	# only the atlas albedo, not its normal or roughness texture.
	var paint_texture:Texture2D
	var overrides:Dictionary={}
	if color!="original":
		var texture_path:String=VehicleCatalog.paint_path(key,color)
		if not ResourceLoader.exists(texture_path):
			push_error("Approved paint map missing: "+texture_path)
			return
		paint_texture=load(texture_path) as Texture2D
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
				var id:int=original.get_instance_id()
				if not overrides.has(id):
					var new_material:BaseMaterial3D=original.duplicate() as BaseMaterial3D
					new_material.albedo_texture=paint_texture
					overrides[id]=new_material
				instance.set_surface_override_material(surface,overrides[id])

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
			nodes[name]=wheel_data(pivot,rolling)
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
		wheels[name]=wheel_data(pivot,roll)
	return wheels

static func animate_wheels(wheels:Dictionary,travel_m:float,steer:float,delta:float,radius:float=.339)->void:
	# Each category's real wheel radius affects rotation speed.
	for wheel:String in wheels.keys():
		var data:Dictionary=wheels[wheel]
		var pivot:Node3D=data["steering_pivot"] as Node3D
		var roll:Node3D=data["roll_pivot"] as Node3D
		if pivot==null or roll==null:
			continue
		var radians:float=travel_m/maxf(float(data.get("radius_m",radius)),.05)
		data["angle"]=fposmod(float(data.get("angle",0.0))+radians+PI,TAU)-PI
		roll.rotation=Vector3(float(data["angle"]),0,0)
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
	visual.set_meta("character_asset",path)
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
