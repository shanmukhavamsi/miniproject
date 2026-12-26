extends Node3D
class_name CityVehicle

# Kinematic model-driven sedan with a collision hull, safe motion sweep,
# four original rigged wheels and a real pivoted source-mesh door.

var speed:float=0.0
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
var door_requested:bool=false
var door_angle:float=0.0
var collider:StaticBody3D
var hull_shape:BoxShape3D
var collision_offset:Vector3=Vector3(0,.82,0)
var stopped_by_solid:bool=false

func _ready()->void:
	name="DetailedDrivableGreenSedan"
	add_to_group("cars")
	body=Node3D.new()
	body.name="VehicleVisual"
	add_child(body)
	visual=HighDetail.add_car(body,HighDetail.GREEN)
	wheel_rig=HighDetail.car_wheel_nodes(visual)
	driver_door=HighDetail.find_driver_door(visual)
	if driver_door==null:
		push_error("Approved rigged sedan driver door missing")
	_install_collision_hull()

func _install_collision_hull()->void:
	collider=StaticBody3D.new()
	collider.name="SolidVehicleBody"
	collider.collision_layer=1
	collider.collision_mask=1
	collider.position=collision_offset
	add_child(collider)
	var shape_node:=CollisionShape3D.new()
	hull_shape=BoxShape3D.new()
	hull_shape.size=Vector3(1.86,1.26,4.18)
	shape_node.shape=hull_shape
	collider.add_child(shape_node)

func set_driver_door_open(open_:bool)->void:
	door_requested=open_

func is_door_open()->bool:
	return absf(door_angle)>1.02

func is_door_closed()->bool:
	return absf(door_angle)<.06

func is_car_stopped()->bool:
	return absf(speed)<.65

func driver_door_stand()->Vector3:
	return global_transform*Vector3(-1.8,.10,-.35)

func driver_seat_pos()->Vector3:
	return global_transform*Vector3(-.49,.60,.20)

func driver_exit_pos()->Vector3:
	return global_transform*Vector3(-2.25,.11,-.30)

func exit_position_is_clear()->bool:
	var query:=PhysicsShapeQueryParameters3D.new()
	var shape:=CapsuleShape3D.new()
	shape.radius=.37
	shape.height=1.72
	query.shape=shape
	query.transform=Transform3D(Basis(),driver_exit_pos()+Vector3(0,.91,0))
	query.collision_mask=1
	query.exclude=[collider.get_rid()]
	var contacts:Array[Dictionary]=get_world_3d().direct_space_state.intersect_shape(query,2)
	return contacts.is_empty()

func _physics_process(delta:float)->void:
	var desired:float=-1.08 if door_requested else 0.0
	door_angle=move_toward(door_angle,desired,delta*2.1)
	if driver_door!=null:
		driver_door.rotation.y=door_angle

func _safe_motion(motion:Vector3)->Vector3:
	if motion.length_squared()<.00000001:
		return Vector3.ZERO
	var query:=PhysicsShapeQueryParameters3D.new()
	query.shape=hull_shape
	query.transform=Transform3D(global_transform.basis,global_position+collision_offset)
	query.motion=motion
	query.collision_mask=1
	query.exclude=[collider.get_rid()]
	var fraction:PackedFloat32Array=get_world_3d().direct_space_state.cast_motion(query)
	if fraction.size()<1:return Vector3.ZERO
	var allowed:float=clampf(fraction[0]-.002,0,1)
	stopped_by_solid=allowed<.94
	return motion*allowed

func tick_drive(delta:float,direction:Vector2,brake:bool)->void:
	if not driven:
		speed=move_toward(speed,0,delta*6.5)
		HighDetail.animate_wheels(wheel_rig,speed*delta,0.0,delta)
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
	if brake:
		speed=move_toward(speed,0,delta*27)
	if absf(speed)>.2:
		rotation.y-=steer*steering*delta*clampf(absf(speed)/13.0,.2,1.0)*signf(speed)
	var forward:Vector3=-global_transform.basis.z
	var motion:Vector3=forward*speed*delta
	if absf((global_position+motion).x)<190.0 and absf((global_position+motion).z)<190.0:
		var safe:Vector3=_safe_motion(motion)
		global_position+=safe
		if stopped_by_solid:
			speed=move_toward(speed,0,delta*42)
	else:
		speed=0
	body_roll=lerpf(body_roll,-steer*clampf(absf(speed)/40,0,.055),delta*5)
	body.rotation.z=body_roll
	HighDetail.animate_wheels(wheel_rig,speed*delta,steer,delta)

func speed_kmh()->int:
	return int(absf(speed)*3.6)
