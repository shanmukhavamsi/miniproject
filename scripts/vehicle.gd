extends Node3D
class_name CityVehicle

# All 15 verified models share one safe-driving controller but have different
# size, acceleration, steering and collision hulls.
# The original green/black sedans retain their rigged door/wheel structure.

var vehicle_key:String="green_sedan"
var paint_key:String="original"
var vehicle_spec:Dictionary={}
var speed:float=0.0
var brake_hold_wait:float=0.0
const REVERSE_HOLD_DELAY:float=.30
var max_speed:float=27.5
var reverse_speed:float=-9.0
var acceleration:float=14.0
var deceleration:float=22.0
var steering:float=1.34
var driven:bool=false
var body:Node3D
var body_roll:float=0.0
var wheel_rig:Dictionary={}
var visual:Node3D
var driver_door:Node3D
var cabin_detail:Node3D
var engine_audio:VehicleEngineAudio
var door_requested:bool=false
var door_angle:float=0.0
var collider:StaticBody3D
var hull_shape:BoxShape3D
var collision_offset:Vector3=Vector3(0,.82,0)
var stopped_by_solid:bool=false
var npc_driver:VehicleOccupant
var boarding_reserved:bool=false
var stream_mobile:bool=false
var lamp_rig:VehicleLampRig
var night_lamps:bool=false
var brake_lamps:bool=false

func configure_vehicle(key:String,color:String="original")->void:
	vehicle_key=key
	paint_key=color

func get_vehicle_name()->String:
	return str(vehicle_spec.get("name","Coastline Car"))

func kind()->String:
	return str(vehicle_spec.get("kind","car"))

func is_bike()->bool:
	return kind()=="bike"

func _ready()->void:
	vehicle_spec=VehicleCatalog.get_spec(vehicle_key)
	name="Approved_"+vehicle_key
	add_to_group("cars")
	max_speed=float(vehicle_spec["speed"])
	acceleration=float(vehicle_spec["accel"])
	reverse_speed=-minf(9.0,max_speed*.32)
	steering=1.88 if is_bike() else (.54 if kind()=="bus" else 1.26)
	deceleration=26.0 if is_bike() else (18.0 if kind()=="bus" else 22.0)
	body=Node3D.new()
	body.name="VehicleVisual"
	add_child(body)
	if not stream_mobile:ensure_visual()
	_install_collision_hull()
	engine_audio=VehicleEngineAudio.new()
	engine_audio.name="EngineAudio"
	add_child(engine_audio)
	engine_audio.position=Vector3(0,.55,vehicle_length()*.25)
	engine_audio.setup(vehicle_key,kind())

func ensure_visual()->void:
	if is_instance_valid(visual):return
	visual=HighDetail.add_fleet_vehicle(body,vehicle_key)
	if vehicle_key=="green_sedan" or vehicle_key=="black_sedan":
		wheel_rig=HighDetail.car_wheel_nodes(visual)
	else:
		wheel_rig=HighDetail.fleet_wheel_nodes(visual,kind())
	driver_door=HighDetail.find_driver_door(visual)
	_make_cabin_detail()
	set_paint(paint_key)
	lamp_rig=VehicleLampRig.new()
	visual.add_child(lamp_rig)
	var metrics:Dictionary=HighDetail.model_metrics.get(vehicle_key,{})
	var compression:Vector3=metrics.get("compression",Vector3.ONE)
	lamp_rig.setup(vehicle_key,compression)
	lamp_rig.set_state(night_lamps,brake_lamps)
	if driver_door!=null:driver_door.rotation.y=door_angle

func release_visual()->void:
	if not stream_mobile or driven or boarding_reserved or door_requested or absf(door_angle)>.06:return
	if has_npc_driver():npc_driver.set_mobile_visible(false)
	wheel_rig.clear()
	driver_door=null
	if is_instance_valid(cabin_detail):cabin_detail.free()
	cabin_detail=null
	if is_instance_valid(visual):visual.free()
	visual=null
	lamp_rig=null

# Approved source models are exterior shells. Reveal an understated cabin
# seat and floor only with the door open, so closed body appearance is unchanged.
func _make_cabin_detail()->void:
	if driver_door==null:return
	cabin_detail=Node3D.new()
	cabin_detail.name="DriverCabin"
	add_child(cabin_detail)
	cabin_detail.position=to_local(driver_seat_pos())
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=Color("29313b")
	mat.roughness=.83
	CityArt.mesh_box(cabin_detail,Vector3(0,-.16,0),Vector3(.46,.14,.44),mat)
	CityArt.mesh_box(cabin_detail,Vector3(0,.20,.24),Vector3(.46,.53,.12),mat)
	CityArt.mesh_box(cabin_detail,Vector3(0,-.42,-.15),Vector3(.52,.055,.78),mat)
	cabin_detail.visible=false

func set_paint(new_color:String)->void:
	if not (new_color in VehicleCatalog.COLOR_KEYS):return
	paint_key=new_color
	if visual!=null:
		HighDetail.paint_vehicle(visual,vehicle_key,paint_key)

func next_paint()->String:
	var next:String=VehicleCatalog.paint_next(paint_key)
	set_paint(next)
	return next

func wheel_radius()->float:
	if is_bike():return .36
	if kind()=="bus":return .68
	return .36

func vehicle_width()->float:
	return float(vehicle_spec.get("width",1.9))

func vehicle_length()->float:
	return float(vehicle_spec.get("length",4.6))

func vehicle_height()->float:
	return float(vehicle_spec.get("height",1.5))

func _install_collision_hull()->void:
	collider=StaticBody3D.new()
	collider.name="SolidVehicleBody"
	collider.collision_layer=1
	collider.collision_mask=1
	var width_:float=vehicle_width()*(.78 if is_bike() else .89)
	var length_:float=vehicle_length()*.88
	var height_:float=vehicle_height()*(.60 if is_bike() else .79)
	collision_offset=Vector3(0,height_*.50+.10,0)
	collider.position=collision_offset
	add_child(collider)
	var shape_node:=CollisionShape3D.new()
	hull_shape=BoxShape3D.new()
	hull_shape.size=Vector3(width_,height_,length_)
	shape_node.shape=hull_shape
	collider.add_child(shape_node)

func set_driver_door_open(open_:bool)->void:
	door_requested=open_

func is_door_open()->bool:
	return is_bike() or (driver_door!=null and absf(door_angle)>1.20)

func is_door_closed()->bool:
	return driver_door==null or absf(door_angle)<.06

func is_car_stopped()->bool:
	return absf(speed)<.65

func driver_door_stand()->Vector3:
	var p:Vector3
	if is_bike():
		p=Vector3(-vehicle_width()*1.08,.08,0)
	elif kind()=="bus":
		p=Vector3(-vehicle_width()*.77,.09,-vehicle_length()*.31)
	else:
		p=Vector3(-vehicle_width()*.95,.09,-.35)
	if driver_door!=null and not is_bike():
		p.z=to_local(driver_door.global_position).z+vehicle_length()*(.08 if kind()=="bus" else .12)
	return global_transform*p

# Landmarks measured from the four approved CC0 mesh coordinate plots:
# source +Z points toward the front; imported visual rotation maps it to -Z.
# Saddle point is surface; wrist/ankle use real grip/peg center with anatomy offset.
const BIKE_SEATING:Dictionary={
	"blue_sport_bike_motorcycle":{"saddle":Vector3(0,.215,-.29),"grip":Vector3(.35,.40,.40),"peg":Vector3(.22,-.27,-.25),"lean":.92},
	"black_cruiser_motorcycle":{"saddle":Vector3(0,.055,-.33),"grip":Vector3(.36,.40,.18),"peg":Vector3(.27,-.32,.04),"lean":.42},
	"cafe_racer_motorcycle":{"saddle":Vector3(0,.18,-.29),"grip":Vector3(.36,.48,.35),"peg":Vector3(.20,-.28,-.18),"lean":.75},
	"blue_motocross_bike":{"saddle":Vector3(0,.34,-.19),"grip":Vector3(.35,.62,.18),"peg":Vector3(.20,-.10,-.10),"lean":.30},
}

# Measured chassis/floor and roof at driver coordinates (meters).
const CAR_CABIN_HEIGHTS:Dictionary={
	"green_sedan":Vector2(.55,.36),"black_sedan":Vector2(.55,.36),
	"silver_sedan_car":Vector2(.55,.35),"black_suv":Vector2(.81,.60),
	"black_crossover_suv":Vector2(.61,.41),"blue_pickup_truck":Vector2(1.00,.82),
	"yellow_taxi_cab":Vector2(.60,.36),
}
func driver_body_scale()->float:
	if is_bike():return 1.0
	return .85 if kind()=="car" and vehicle_height()<1.75 else .95

func driver_torso_lean()->float:
	if is_bike():return float(BIKE_SEATING[vehicle_key]["lean"])
	return .04 if kind()=="bus" else -.10

func driver_seat_pos()->Vector3:
	if is_bike():
		var saddle:Vector3=BIKE_SEATING[vehicle_key]["saddle"]
		return visual.to_global(saddle)+body.global_basis.y.normalized()*.10
	var pos:=Vector3(-vehicle_width()*.255,maxf(.42,vehicle_height()*.32),-vehicle_length()*.055)
	if kind()=="car":pos.y=(CAR_CABIN_HEIGHTS[vehicle_key] as Vector2).x
	if kind()=="bus":pos=Vector3(-vehicle_width()*.27,vehicle_height()*.36,-vehicle_length()*.33)
	return body.to_global(pos)

func driver_wrist_target(side:float)->Vector3:
	if is_bike():
		var grip:Vector3=BIKE_SEATING[vehicle_key]["grip"]
		grip.x*=-side
		return visual.to_global(grip)+body.global_basis.z.normalized()*.055+body.global_basis.y.normalized()*.025
	var local:Vector3=body.to_local(driver_seat_pos())
	return body.to_global(local+Vector3(side*.178,.30,-.45))

func driver_ankle_target(side:float)->Vector3:
	if is_bike():
		var peg:Vector3=BIKE_SEATING[vehicle_key]["peg"]
		peg.x*=-side
		return visual.to_global(peg)+body.global_basis.y.normalized()*.075+body.global_basis.z.normalized()*.04
	var local:Vector3=body.to_local(driver_seat_pos())
	return body.to_global(Vector3(local.x+side*.13,(CAR_CABIN_HEIGHTS[vehicle_key] as Vector2).y if kind()=="car" else maxf(.45,local.y-.42),local.z-.44))

func driver_exit_pos()->Vector3:
	if not is_bike():return driver_door_stand()-global_transform.basis.x*.65
	return global_transform*Vector3(-vehicle_width()*1.40,.08,0)

func exit_position_is_clear()->bool:
	var query:=PhysicsShapeQueryParameters3D.new()
	var shape:=CapsuleShape3D.new()
	shape.radius=.37
	shape.height=1.72
	query.shape=shape
	query.transform=Transform3D(Basis(),driver_exit_pos()+Vector3(0,.91,0))
	query.collision_mask=1
	query.exclude=[collider.get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(query,2).is_empty()

func set_vehicle_night_level(level:float)->void:
	var enabled:bool=level>.12
	if enabled==night_lamps:return
	night_lamps=enabled
	if is_instance_valid(lamp_rig):lamp_rig.set_state(night_lamps,brake_lamps)

func set_brake_lamps(active:bool)->void:
	if active==brake_lamps:return
	brake_lamps=active
	if is_instance_valid(lamp_rig):lamp_rig.set_state(night_lamps,brake_lamps)

func vehicle_is_braking()->bool:
	return brake_lamps

func vehicle_light_anchor(front_:bool)->Vector3:
	if is_instance_valid(lamp_rig):
		var point:Vector3=lamp_rig.front_anchor if front_ else lamp_rig.rear_anchor
		return to_local(lamp_rig.to_global(point))
	return Vector3(0,clampf(vehicle_height()*.40,.45,1.4),vehicle_length()*( -.48 if front_ else .48))

func _physics_process(delta:float)->void:
	if not driven and not is_in_group("traffic"):set_brake_lamps(false)
	var desired:float=-1.26 if door_requested else 0.0
	door_angle=move_toward(door_angle,desired,delta*2.1)
	if driver_door!=null:
		driver_door.rotation.y=door_angle
	if cabin_detail!=null:cabin_detail.visible=absf(door_angle)>.12
	if engine_audio!=null:
		var cam:Camera3D=get_viewport().get_camera_3d()
		var dist:float=global_position.distance_to(cam.global_position) if cam!=null else 0.0
		engine_audio.update_engine(delta,driven or has_npc_driver(),driven,speed,max_speed,dist)

func _safe_motion(motion:Vector3)->Vector3:
	if motion.length_squared()<.00000001:
		return Vector3.ZERO
	var query:=PhysicsShapeQueryParameters3D.new()
	query.shape=hull_shape
	query.transform=Transform3D(global_transform.basis,global_position+collision_offset)
	query.motion=motion
	query.collision_mask=1
	query.exclude=[collider.get_rid()]
	var fractions:PackedFloat32Array=get_world_3d().direct_space_state.cast_motion(query)
	if fractions.is_empty():return Vector3.ZERO
	var allowed:float=clampf(fractions[0]-.002,0,1)
	stopped_by_solid=allowed<.94
	return motion*allowed

# One pedal behaves like an automatic: brake until stopped, then reverse
# after a deliberate hold. Gas always requests forward; simultaneous brake
# and accelerator input gives brake priority.
func brake_reverse_ready()->bool:
	return brake_hold_wait>=REVERSE_HOLD_DELAY

func tick_pedal_drive(delta:float,direction:Vector2,brake:bool)->void:
	# Reflect the actual DOWN input even while held through stop/reverse.
	set_brake_lamps(brake and driven)
	if not driven or door_requested or not is_door_closed():
		brake_hold_wait=0.0
		tick_drive(delta,Vector2.ZERO,false)
		return
	if not brake:
		brake_hold_wait=0.0
		tick_drive(delta,direction,false)
		return
	if speed>.08:
		brake_hold_wait=0.0
		tick_drive(delta,Vector2(direction.x,0),true)
		return
	if speed>=-.08:
		speed=0.0
		brake_hold_wait=minf(REVERSE_HOLD_DELAY,brake_hold_wait+delta)
	if speed<-.08 or brake_reverse_ready():
		brake_hold_wait=REVERSE_HOLD_DELAY
		tick_drive(delta,Vector2(direction.x,1),false)
	else:
		tick_drive(delta,Vector2(direction.x,0),true)

func tick_drive(delta:float,direction:Vector2,brake:bool)->void:
	if not driven:
		brake_hold_wait=0.0
		speed=move_toward(speed,0,delta*6.5)
		HighDetail.animate_wheels(wheel_rig,0.0,0.0,delta,wheel_radius())
		return
	if door_requested or not is_door_closed():
		speed=0
		return
	var throttle:float=-direction.y
	var steer:float=direction.x
	if throttle>.08:
		speed=move_toward(speed,max_speed*throttle,acceleration*delta)
	elif throttle<-.08:
		speed=move_toward(speed,reverse_speed*-throttle,deceleration*delta)
	else:
		speed=move_toward(speed,0,delta*4.6)
	if brake:speed=move_toward(speed,0,delta*deceleration)
	if absf(speed)>.2:
		rotation.y-=steer*steering*delta*clampf(absf(speed)/13.0,.17,1.0)*signf(speed)
	var fwd:Vector3=-global_transform.basis.z
	var motion:Vector3=fwd*speed*delta
	var travel_m:float=0.0
	if absf((global_position+motion).x)<410 and absf((global_position+motion).z)<410:
		var safe:Vector3=_safe_motion(motion)
		global_position+=safe
		travel_m=safe.dot(fwd.normalized())
		if stopped_by_solid:speed=move_toward(speed,0,delta*42)
	else:speed=0
	# Gentle visible motorcycle leaning and realistic bus weight response.
	var bank:float=.14 if is_bike() else (.014 if kind()=="bus" else .055)
	body_roll=lerpf(body_roll,-steer*clampf(absf(speed)/40,0,bank),delta*(5.0 if kind()!="bus" else 2.0))
	body.rotation.z=body_roll
	HighDetail.animate_wheels(wheel_rig,travel_m,steer,delta,wheel_radius())

func speed_kmh()->int:
	return int(absf(speed)*3.6)

func reserve_boarding()->bool:
	if driven or boarding_reserved or not is_car_stopped():return false
	boarding_reserved=true
	return true

func cancel_boarding()->void:
	boarding_reserved=false

func occupy_with_npc()->void:
	if is_instance_valid(npc_driver):return
	npc_driver=VehicleOccupant.new()
	var index:int=0
	var specs:Array[Dictionary]=VehicleCatalog.all_specs()
	for i:int in range(specs.size()):
		if str(specs[i]["key"])==vehicle_key:
			index=i
			break
	npc_driver.character_asset=NPCatalog.driver_path(index,kind())
	npc_driver.stream_mobile=stream_mobile
	add_child(npc_driver)
	npc_driver.sit_in(self)

func has_npc_driver()->bool:
	return is_instance_valid(npc_driver)

func request_npc_exit()->bool:
	if not has_npc_driver():return true
	ensure_visual()
	npc_driver.set_mobile_visible(true)
	var candidate:Vector3=driver_door_stand()-global_transform.basis.x*1.6+global_transform.basis.z*1.5
	var query:=PhysicsShapeQueryParameters3D.new()
	var shape:=CapsuleShape3D.new()
	shape.radius=.36
	shape.height=1.75
	query.shape=shape
	query.transform=Transform3D(Basis(),candidate+Vector3(0,.9,0))
	query.collision_mask=1
	query.exclude=[collider.get_rid()]
	if not get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():return false
	npc_driver.begin_step_out(candidate)
	return true

func npc_exit_complete()->bool:
	if not has_npc_driver():return true
	if not npc_driver.walking:return false
	var npc:=CityPedestrian.new()
	npc.character_asset=npc_driver.character_asset
	npc.stream_mobile=stream_mobile
	npc.position=(get_parent() as Node3D).to_local(npc_driver.global_position)
	get_parent().add_child(npc)
	npc_driver.queue_free()
	npc_driver=null
	return true

func finish_boarding()->void:
	set_brake_lamps(false)
	boarding_reserved=false
	driven=true

func driver_seated_root()->Vector3:
	return driver_seat_pos()
