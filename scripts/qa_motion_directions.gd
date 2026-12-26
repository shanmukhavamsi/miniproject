extends SceneTree

func _initialize()->void:
	call_deferred("_run")

func fail(message:String)->void:
	push_error("MOTION QA FAILED: "+message)
	quit(1)

func _run()->void:
	var holder:=Node3D.new()
	get_root().add_child(holder)
	for angle:float in [0.0, PI*.5, PI, -PI*.5, .62]:
		var orientation:=Basis(Vector3.UP,angle)
		var forward:Vector3=HighDetail.forward_for_yaw(angle)
		if forward.distance_to(orientation*Vector3.FORWARD)>.0001 or HighDetail.right_for_yaw(angle).distance_to(orientation*Vector3.RIGHT)>.0001:
			fail("Camera/player heading mismatch at "+str(angle))
			return
	for spec:Dictionary in VehicleCatalog.all_specs():
		var key:String=str(spec["key"])
		var car:=CityVehicle.new()
		car.configure_vehicle(key,"original")
		car.rotation.y=.62
		holder.add_child(car)
		var forward:Vector3=-car.global_transform.basis.z.normalized()
		var right:Vector3=car.global_transform.basis.x.normalized()
		var before:Dictionary={}
		for wheel:String in car.wheel_rig:
			var roll:Node3D=car.wheel_rig[wheel]["roll_pivot"] as Node3D
			before[wheel]=roll.global_transform.basis.y.normalized()
		HighDetail.animate_wheels(car.wheel_rig,.12,0.0,.1,car.wheel_radius())
		for wheel:String in car.wheel_rig:
			var roll:Node3D=car.wheel_rig[wheel]["roll_pivot"] as Node3D
			var top_delta:Vector3=roll.global_transform.basis.y.normalized()-before[wheel]
			if top_delta.dot(forward)<=.05:
				fail(key+" "+wheel+" spins backwards in forward drive")
				return
		HighDetail.animate_wheels(car.wheel_rig,-.12,0.0,.1,car.wheel_radius())
		for wheel:String in car.wheel_rig:
			var roll:Node3D=car.wheel_rig[wheel]["roll_pivot"] as Node3D
			if roll.global_transform.basis.y.normalized().distance_to(before[wheel])>.001:
				fail(key+" "+wheel+" reverse fails to unwind forward rotation")
				return
		HighDetail.animate_wheels(car.wheel_rig,0.0,1.0,.1,car.wheel_radius())
		for wheel:String in car.wheel_rig:
			var pivot:Node3D=car.wheel_rig[wheel]["steering_pivot"] as Node3D
			if wheel.begins_with("Wheel_F") and pivot.global_transform.basis.z.normalized().dot(right)<=.1:
				fail(key+" "+wheel+" steers opposite the right-turn input")
				return
			var roll:Node3D=car.wheel_rig[wheel]["roll_pivot"] as Node3D
			if absf(roll.rotation.x)>.001:
				fail(key+" "+wheel+" rolls when stationary")
				return
		HighDetail.animate_wheels(car.wheel_rig,0.0,-1.0,.1,car.wheel_radius())
		for wheel:String in car.wheel_rig:
			var pivot:Node3D=car.wheel_rig[wheel]["steering_pivot"] as Node3D
			if wheel.begins_with("Wheel_F") and pivot.global_transform.basis.z.normalized().dot(right)>=-.1:
				fail(key+" "+wheel+" steers opposite the left-turn input")
				return
		print("MOTION QA PASS: ",key," forward, reverse and steering")
		car.queue_free()
		await process_frame
	print("MOTION QA PASSED: all approved vehicle wheel directions and camera heading")
	quit(0)
