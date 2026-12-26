extends CityVehicle
class_name CityTraffic

var travel_axis:int=0
var direction_:int=1
var stationary_time:float=0.0
var autonomous:bool=true

func _ready()->void:
	super._ready()
	name="SolidCityTraffic"
	add_to_group("traffic")
	max_speed=5.7 if kind()=="bus" else 9.1
	occupy_with_npc()

func reserve_boarding()->bool:
	if driven or boarding_reserved:return false
	if not autonomous:return super.reserve_boarding()
	boarding_reserved=true
	return true

func finish_boarding()->void:
	autonomous=false
	remove_from_group("traffic")
	max_speed=float(vehicle_spec["speed"])
	super.finish_boarding()

func _physics_process(delta:float)->void:
	super._physics_process(delta)
	if not autonomous:return
	var fwd:Vector3=Vector3(0,0,1) if travel_axis==0 else Vector3(1,0,0)
	fwd*=float(direction_)
	var sensor_distance:float=maxf(8.5,absf(speed)*1.5+4.8)
	var origin:Vector3=global_position+Vector3(0,1.06,0)+fwd*(vehicle_length()*.5+.05)
	var ray:=PhysicsRayQueryParameters3D.create(origin,origin+fwd*sensor_distance,1)
	ray.exclude=[collider.get_rid()]
	var found:Dictionary=get_world_3d().direct_space_state.intersect_ray(ray)
	var desired_speed:float=0.0 if boarding_reserved or door_requested or not is_door_closed() else max_speed
	if not found.is_empty():
		var clearance:float=origin.distance_to(found["position"])
		desired_speed=minf(desired_speed,maxf(0.0,(clearance-1.9)*2.15))
	var slowing:bool=desired_speed<speed
	speed=move_toward(speed,desired_speed,(16.0 if slowing else 3.5)*delta)
	var intended:Vector3=fwd*speed*delta
	var moved:Vector3=Vector3.ZERO
	if intended.length_squared()>.00000001:
		moved=_safe_motion(intended)
		global_position+=moved
		if stopped_by_solid:
			speed=0
			stationary_time+=delta
		else:stationary_time=0
	HighDetail.animate_wheels(wheel_rig,moved.dot(-global_transform.basis.z.normalized()),0.0,delta,wheel_radius())
	if boarding_reserved:return
	if travel_axis==0:
		if position.z>185.0:position.z=-185.0
		elif position.z < -185.0:position.z=185.0
	else:
		if position.x>185.0:position.x=-185.0
		elif position.x < -185.0:position.x=185.0

func is_braking_for_obstacle()->bool:
	return speed<max_speed*.7
