extends CityVehicle
class_name CityTraffic

# Continuous right-hand loops use the inside lane of checkerboard districts.
# Opposite corners at diagonal junctions never cross, and vehicles never wrap
# from one end of a visible road to the other.
const LOOP_HALF:float=34.5
const TURN_RADIUS:float=8.0
const STRAIGHT:float=2.0*(LOOP_HALF-TURN_RADIUS)
const QUARTER_ARC:float=PI*.5*TURN_RADIUS
const QUARTER:float=STRAIGHT+QUARTER_ARC
const LOOP_LENGTH:float=4.0*QUARTER
var route_enabled:bool=false
var route_center:Vector3=Vector3.ZERO
var route_distance:float=0.0
var distance_travelled:float=0.0
# The axis mode is retained for isolated physics regression tests.
var travel_axis:int=0
var direction_:int=1
var stationary_time:float=0.0
var autonomous:bool=true
# Cached safety look-ahead. Collision hull casts still run at EVERY physics
# step, so close obstacles still stop the body even between sensor updates.
var sensor_timer:float=0.0
var sensor_clearance:float=0.0
var sensor_distance_cached:float=0.0
var sensor_valid:bool=false
var sensor_probe_calls:int=0
var sensor_interval_scale:float=1.0
var far_sim_accumulator:float=0.0
var far_sim_steps:int=0
var full_sim_steps:int=0


func configure_loop(center:Vector3,initial_distance:float)->void:
	route_enabled=true
	route_center=center
	route_distance=fposmod(initial_distance,LOOP_LENGTH)
	sensor_timer=fposmod(initial_distance*.017,.10)
	position=route_point(route_distance)
	rotation.y=_heading_for(route_distance)

func route_point(distance_:float)->Vector3:
	var s:float=fposmod(distance_,LOOP_LENGTH)
	var segment:int=int(s/QUARTER)
	var local:float=s-float(segment)*QUARTER
	var p:Vector2
	if local<STRAIGHT:
		p=Vector2(-LOOP_HALF+TURN_RADIUS+local,-LOOP_HALF)
	else:
		var a:float=-PI*.5+(local-STRAIGHT)/TURN_RADIUS
		p=Vector2(LOOP_HALF-TURN_RADIUS,-LOOP_HALF+TURN_RADIUS)+Vector2(cos(a),sin(a))*TURN_RADIUS
	for i in range(segment):
		p=Vector2(-p.y,p.x)
	return route_center+Vector3(p.x,0.0,p.y)

func _heading_for(distance_:float)->float:
	var tangent:Vector3=(route_point(distance_+.05)-route_point(distance_-.05)).normalized()
	return atan2(-tangent.x,-tangent.z)

func _ready()->void:
	super._ready()
	name="SolidCityTraffic"
	add_to_group("traffic")
	max_speed=5.7 if kind()=="bus" else (8.3 if is_bike() else 8.6)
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

func _forward()->Vector3:
	if route_enabled:return -global_transform.basis.z.normalized()
	var fwd:Vector3=Vector3(0,0,1) if travel_axis==0 else Vector3(1,0,0)
	return fwd*float(direction_)

func _clearance(fwd:Vector3,max_distance:float)->float:
	sensor_probe_calls+=1
	var state:=get_world_3d().direct_space_state
	var origin:Vector3=global_position+Vector3(0,.72,0)+fwd*(vehicle_length()*.5+.05)
	if not route_enabled:
		var ray:=PhysicsRayQueryParameters3D.create(origin,origin+fwd*max_distance,1)
		ray.exclude=[collider.get_rid()]
		var hit:Dictionary=state.intersect_ray(ray)
		return max_distance if hit.is_empty() else origin.distance_to(hit["position"])
	# Probe upcoming lane rather than reading irrelevant furniture across a curve.
	var start:float=route_distance+vehicle_length()*.5
	var traversed:float=0.0
	var previous:Vector3=route_point(start)+Vector3.UP*.72
	while traversed<max_distance:
		var next_distance:float=minf(traversed+3.2,max_distance)
		var next:Vector3=route_point(start+next_distance)+Vector3.UP*.72
		var ray:=PhysicsRayQueryParameters3D.create(previous,next,1)
		ray.exclude=[collider.get_rid()]
		var hit:Dictionary=state.intersect_ray(ray)
		if not hit.is_empty():
			return traversed+previous.distance_to(hit["position"])
		previous=next
		traversed=next_distance
	return max_distance

func _physics_process(delta:float)->void:
	# Unrendered distant traffic still circulates, collides and brakes. Its
	# swept hull moves at 15Hz instead of spending 60 physics ticks per second
	# on models outside the full-detail residency radius. Near/visible and
	# boardable vehicles always retain the original 60Hz simulation.
	var camera_:Camera3D=get_viewport().get_camera_3d()
	var far:bool=stream_mobile and autonomous and not boarding_reserved and not driven and not is_instance_valid(visual) and is_instance_valid(camera_) and global_position.distance_squared_to(camera_.global_position)>150.0*150.0
	if far:
		far_sim_accumulator+=delta
		if far_sim_accumulator<.066:return
		delta=far_sim_accumulator
		far_sim_accumulator=0.0
		far_sim_steps+=1
	else:
		delta+=far_sim_accumulator
		far_sim_accumulator=0.0
		full_sim_steps+=1
	super._physics_process(delta)
	if not autonomous:return
	var fwd:Vector3=_forward()
	var sensor_distance:float=maxf(8.5,absf(speed)*1.15+4.0)
	var desired_speed:float=0.0 if boarding_reserved or door_requested or not is_door_closed() else max_speed
	if desired_speed>0:
		# Refresh near traffic at ~12.5Hz and distant at ~6.25Hz, with
		# staggered phases. Deduct actual travel between probes to stay conservative.
		sensor_timer-=delta
		var cam:Camera3D=get_viewport().get_camera_3d()
		var close:bool=cam==null or global_position.distance_squared_to(cam.global_position)<60.0*60.0
		if not sensor_valid or sensor_timer<=0.0 or sensor_distance>sensor_distance_cached+1.5:
			sensor_clearance=_clearance(fwd,sensor_distance)
			sensor_distance_cached=sensor_distance
			sensor_timer=(.08 if close else .16)*sensor_interval_scale
			sensor_valid=true
		var clearance:float=sensor_clearance
		desired_speed=minf(desired_speed,maxf(0.0,(clearance-1.8)*2.0))
		if route_enabled and fposmod(route_distance,QUARTER)>STRAIGHT-7.0:
			desired_speed=minf(desired_speed,4.1 if kind()=="bus" else 5.8)
	var ai_braking:bool=desired_speed<speed-.025 or desired_speed<.025
	speed=move_toward(speed,desired_speed,(16.0 if desired_speed<speed else 3.5)*delta)
	var advance:float=maxf(speed*delta,0.0)
	var moved:Vector3=Vector3.ZERO
	var steer_input:float=0.0
	if advance>.00001:
		if route_enabled:
			var old_yaw:float=rotation.y
			var next_yaw:float=_heading_for(route_distance+advance)
			var target:Vector3=route_point(route_distance+advance)
			var intended:Vector3=target-global_position
			var turn:float=wrapf(next_yaw-old_yaw,-PI,PI)
			# Check the new orientation before sweeping the hull so longer buses
			# cannot rotate through a nearby object.
			var rotation_clear:bool=true
			if absf(turn)>.00001:
				var query:=PhysicsShapeQueryParameters3D.new()
				query.shape=hull_shape
				query.transform=Transform3D(Basis(Vector3.UP,next_yaw),global_position+collision_offset)
				query.collision_mask=1
				query.exclude=[collider.get_rid()]
				rotation_clear=get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()
			if rotation_clear:
				rotation.y=next_yaw
				moved=_safe_motion(intended)
				if moved.length_squared()>.00000001:
					var fraction:float=clampf(moved.length()/maxf(intended.length(),.00001),0.0,1.0)
					route_distance=fposmod(route_distance+advance*fraction,LOOP_LENGTH)
					global_position+=moved
					rotation.y=_heading_for(route_distance)
					steer_input=clampf(-turn/maxf(advance,.001)*5.0,-1.0,1.0)
				else:rotation.y=old_yaw
			else:
				stopped_by_solid=true
		else:
			moved=_safe_motion(fwd*advance)
			global_position+=moved
		if stopped_by_solid:
			speed=0.0
			sensor_timer=0.0
			ai_braking=true
	set_brake_lamps(ai_braking)
	if moved.length_squared()>.000001:
		sensor_clearance=maxf(0.0,sensor_clearance-moved.length())
		distance_travelled+=moved.length()
		stationary_time=0.0
	else:
		stationary_time+=delta
	HighDetail.animate_wheels(wheel_rig,moved.dot(-global_transform.basis.z.normalized()),steer_input,delta,wheel_radius())

func is_braking_for_obstacle()->bool:
	return speed<max_speed*.7
