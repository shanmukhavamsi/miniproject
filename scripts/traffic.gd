extends Node3D
class_name CityTraffic

# City traffic with a solid body, forward obstruction sensing and braking.
# Player, parked vehicles, other cars and building colliders stop traffic.

var max_speed:float=8.7
var speed:float=0.0
var travel_axis:int=0
var direction_:int=1
var wheel_rig:Dictionary={}
var collider:StaticBody3D
var hull:BoxShape3D
var collision_center:Vector3=Vector3(0,.8,0)
var stationary_time:float=0.0

func _ready()->void:
	name="SolidCityTraffic"
	add_to_group("traffic")
	var asset_path:String=HighDetail.BLACK if int(absf(position.x*17+position.z*23))%2==0 else HighDetail.GREEN
	var visual:Node3D=HighDetail.add_car(self,asset_path)
	wheel_rig=HighDetail.car_wheel_nodes(visual)
	hull=BoxShape3D.new()
	hull.size=Vector3(1.87,1.20,4.20)
	collider=StaticBody3D.new()
	collider.name="TrafficSolidBody"
	collider.collision_layer=1
	collider.collision_mask=1
	collider.position=collision_center
	add_child(collider)
	var shape:=CollisionShape3D.new()
	shape.shape=hull
	collider.add_child(shape)

func _physics_process(delta:float)->void:
	var fwd:Vector3=Vector3(0,0,1) if travel_axis==0 else Vector3(1,0,0)
	fwd*=float(direction_)
	var sensor_distance:float=maxf(8.5,absf(speed)*1.5+4.8)
	var origin:Vector3=global_position+Vector3(0,1.06,0)+fwd*2.12
	var ray:=PhysicsRayQueryParameters3D.create(origin,origin+fwd*sensor_distance,1)
	ray.exclude=[collider.get_rid()]
	var found:Dictionary=get_world_3d().direct_space_state.intersect_ray(ray)
	var desired_speed:float=max_speed
	if not found.is_empty():
		var clearance:float=origin.distance_to(found["position"])
		# Ease off at distance and come to a full stop about 2.0 metres ahead.
		desired_speed=minf(max_speed,maxf(0.0,(clearance-1.9)*2.15))
	var slowing:bool=desired_speed<speed
	speed=move_toward(speed,desired_speed,(16.0 if slowing else 3.5)*delta)
	var intended:Vector3=fwd*speed*delta
	if intended.length_squared()>.00000001:
		var query:=PhysicsShapeQueryParameters3D.new()
		query.shape=hull
		query.transform=Transform3D(global_transform.basis,global_position+collision_center)
		query.motion=intended
		query.collision_mask=1
		query.exclude=[collider.get_rid()]
		var sweep:PackedFloat32Array=get_world_3d().direct_space_state.cast_motion(query)
		if sweep.size()>=1:
			var safe:float=clampf(sweep[0]-.002,0,1)
			global_position+=intended*safe
			if safe<.94:
				speed=0
				stationary_time+=delta
			else:
				stationary_time=0
	HighDetail.animate_wheels(wheel_rig,speed*float(direction_)*delta,0.0,delta)
	# Recycle only outside the playable district, never through a nearby player.
	if travel_axis==0:
		if position.z>185.0:position.z=-185.0
		elif position.z < -185.0:position.z=185.0
	else:
		if position.x>185.0:position.x=-185.0
		elif position.x < -185.0:position.x=185.0

func is_braking_for_obstacle()->bool:
	return speed<max_speed*.7
