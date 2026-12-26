extends SceneTree

func _initialize()->void:
	call_deferred("_run")

func fail(message:String)->void:
	push_error("WHEEL GEOMETRY QA FAILED: "+message)
	quit(1)

func _run()->void:
	var holder:=Node3D.new()
	root.add_child(holder)
	for spec:Dictionary in VehicleCatalog.all_specs():
		var key:String=str(spec["key"])
		var car:=CityVehicle.new()
		car.configure_vehicle(key,"original")
		holder.add_child(car)
		var world_bounds:AABB=HighDetail.mesh_bounds_in(car.visual,car)
		if key=="indian_state_transport_bus":
			if absf(world_bounds.size.x-float(spec["width"]))>.15 or absf(world_bounds.size.y-float(spec["height"]))>.15 or absf(world_bounds.size.z-float(spec["length"]))>.15:
				fail(key+" visual dimensions do not match collision spec "+str(world_bounds.size))
				return
		for name:String in car.wheel_rig:
			var data:Dictionary=car.wheel_rig[name]
			var pivot:=data["steering_pivot"] as Node3D
			var roll:=data["roll_pivot"] as Node3D
			var radius:float=float(data["radius_m"])
			var center:Vector3=roll.global_position
			var initial:AABB=HighDetail.mesh_bounds_in(roll,car)
			if initial.position.y<-.02 or initial.position.y>.10 or radius<.18 or radius>.9:
				fail(key+" "+name+" tire not grounded or invalid radius "+str([initial.position.y,radius]))
				return
			var axis:Vector3=roll.global_transform.basis.x.normalized()
			var sample_mesh:MeshInstance3D=roll.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D
			var arrays:Array=sample_mesh.mesh.surface_get_arrays(0)
			var verts:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
			var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
			var sample:Vector3=Vector3.ZERO
			var furthest:float=0.0
			var counts:Array[int]=[0,0,0,0,0,0,0,0]
			for i:int in indices:
				var rel:Vector3=roll.to_local(sample_mesh.global_transform*verts[i])
				var dist:float=Vector2(rel.y,rel.z).length()*roll.global_transform.basis.x.length()
				if dist>furthest:
					furthest=dist
					sample=verts[i]
				if dist>radius*.78:
					var octant:int=clampi(int((atan2(rel.y,rel.z)+PI)*4.0/PI),0,7)
					counts[octant]+=1
			if furthest>radius*1.24 or counts.min()<8:
				fail(key+" "+name+" invalid round tire contour "+str([furthest,radius,counts]))
				return
			var sample_dist:float=(sample_mesh.global_transform*sample-center).cross(axis).length()
			for step:int in range(4):
				HighDetail.animate_wheels({name:data},radius*PI*.5,0.0,.1)
				if center.distance_to(roll.global_position)>.0001 or absf(pivot.rotation.y)>.001:
					fail(key+" "+name+" axle drifts or double rotates")
					return
				var after_dist:float=(sample_mesh.global_transform*sample-center).cross(axis).length()
				if absf(after_dist-sample_dist)>.0005:
					fail(key+" "+name+" radial distance changes")
					return
				var swept:AABB=HighDetail.mesh_bounds_in(roll,car)
				if absf(swept.position.y-initial.position.y)>maxf(.08,radius*.23):
					fail(key+" "+name+" tire hops during turn")
					return
			if absf(roll.rotation.x)>.002 and absf(absf(roll.rotation.x)-TAU)>.002:
				fail(key+" "+name+" full turn does not restore axial orientation")
				return
		print("WHEEL GEOMETRY QA PASS: ",key," grounded, round, fixed axles and invariant radial travel")
		car.queue_free()
		await process_frame
	print("WHEEL GEOMETRY QA PASSED: all 15 calibrated fleets")
	quit(0)
