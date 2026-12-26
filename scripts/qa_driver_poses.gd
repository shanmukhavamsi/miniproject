extends SceneTree

func _initialize()->void:
	call_deferred("_test")

func fail(msg:String)->void:
	push_error("DRIVER POSE QA FAILED: "+msg)
	quit(1)

func _roof_clearance(car:CityVehicle,head:Vector3)->float:
	var up:Vector3=car.body.global_basis.y.normalized()
	var right:Vector3=car.body.global_basis.x.normalized()
	var rear:Vector3=car.body.global_basis.z.normalized()
	var minimum:float=999.0
	for offset:Vector3 in [Vector3.ZERO,right*.08,-right*.08,rear*.08,-rear*.08]:
		var ground:Vector3=head+offset
		var from:Vector3=ground+up*5.0
		var highest:float=-999.0
		for node:Node in car.visual.find_children("*","MeshInstance3D",true,false):
			var inst:MeshInstance3D=node as MeshInstance3D
			if inst.mesh==null:continue
			for j:int in inst.mesh.get_surface_count():
				var arr:Array=inst.mesh.surface_get_arrays(j)
				var verts:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
				var ids:PackedInt32Array=arr[Mesh.ARRAY_INDEX]
				if ids.is_empty():continue
				for k:int in range(0,ids.size(),3):
					var a:Vector3=inst.to_global(verts[ids[k]])
					var b:Vector3=inst.to_global(verts[ids[k+1]])
					var c:Vector3=inst.to_global(verts[ids[k+2]])
					var hit:Variant=Geometry3D.ray_intersects_triangle(from,-up,a,b,c)
					if hit!=null:highest=maxf(highest,(hit-ground).dot(up))
		minimum=minf(minimum,highest)
	return minimum

func _shoe_floor_clearance(car:CityVehicle,shoe:Vector3)->float:
	var up:Vector3=car.body.global_basis.y.normalized()
	var from:Vector3=shoe-up*5.0
	var lowest:float=999.0
	for node:Node in car.visual.find_children("*","MeshInstance3D",true,false):
		var inst:MeshInstance3D=node as MeshInstance3D
		if inst.mesh==null:continue
		for j:int in inst.mesh.get_surface_count():
			var arr:Array=inst.mesh.surface_get_arrays(j)
			var verts:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
			var ids:PackedInt32Array=arr[Mesh.ARRAY_INDEX]
			if ids.is_empty():continue
			for k:int in range(0,ids.size(),3):
				var hit:Variant=Geometry3D.ray_intersects_triangle(from,up,inst.to_global(verts[ids[k]]),inst.to_global(verts[ids[k+1]]),inst.to_global(verts[ids[k+2]]))
				if hit!=null:lowest=minf(lowest,(hit-shoe).dot(up))
	return -lowest

func _verify(car:CityVehicle,rig:Skeleton3D,label:String)->bool:
	var hip:Vector3=VehicleOccupant.bone_point(rig,"Hips")
	if hip.distance_to(car.driver_seat_pos())>.035:
		fail(label+" hip not on saddle/seat: "+str(hip.distance_to(car.driver_seat_pos())))
		return false
	var head:Vector3=VehicleOccupant.bone_point(rig,"HeadTop_End")
	print("SEAT ",label," hip ",car.body.to_local(hip)," head ",car.body.to_local(head))
	if car.kind()=="car":
		var clearance:float=_roof_clearance(car,head)
		print("ROOF ",label," actual mesh clearance ",clearance)
		if clearance<.055:
			fail(label+" head has no roof clearance at sloped roof")
			return false
	elif not car.is_bike() and car.body.to_local(head).y>car.vehicle_height()-.08:
		fail(label+" head has no roof clearance")
		return false
	for side:String in ["Left","Right"]:
		var side_:float=-1.0 if side=="Left" else 1.0
		var wrist:Vector3=VehicleOccupant.bone_point(rig,side+"Hand")
		var ankle:Vector3=VehicleOccupant.bone_point(rig,side+"Foot")
		var elbow:Vector3=VehicleOccupant.bone_point(rig,side+"ForeArm")
		var shoulder:Vector3=VehicleOccupant.bone_point(rig,side+"Arm")
		var wrist_err:float=wrist.distance_to(car.driver_wrist_target(side_))
		var ankle_err:float=ankle.distance_to(car.driver_ankle_target(side_))
		print("LIMB ",label," ",side," wrist error ",wrist_err," ankle error ",ankle_err," world wrist ",car.body.to_local(wrist)," target ",car.body.to_local(car.driver_wrist_target(side_)))
		if car.kind()=="car":
			var sole:Vector3=VehicleOccupant.sole_point(rig,side+"Foot",car.body.global_basis.y.normalized())
			var floor_gap:float=_shoe_floor_clearance(car,sole)
			print("FLOOR ",label," ",side," actual mesh clearance ",floor_gap)
			if floor_gap<-.015:
				fail(label+" shoe below the chassis floor")
				return false
		if wrist_err>.10 or ankle_err>.10:
			fail(label+" "+side+" wrist/ankle too far from grip/peg/controls")
			return false
		if (elbow-shoulder).normalized().dot(car.body.global_basis.x.normalized())*side_>.85:
			fail(label+" lateral T-pose upper arm")
			return false
	return true

func _test()->void:
	var scene:=Node3D.new()
	root.add_child(scene)
	var player:=FreeRoamPlayer.new()
	scene.add_child(player)
	for spec:Dictionary in VehicleCatalog.all_specs():
		var key:String=spec["key"]
		var car:=CityVehicle.new()
		car.configure_vehicle(key)
		scene.add_child(car)
		car.occupy_with_npc()
		await process_frame
		var driver:VehicleOccupant=car.npc_driver
		if driver==null or not VehicleOccupant.is_mint_rig(driver.skeleton) or not driver.fit_ok or not driver.character_asset.begins_with("res://assets/npcs/"):
			fail(key+" lacks a fitted approved new NPC driver")
			return
		print("APPROVED NPC DRIVER ",key," ",driver.character_asset," fit error ",driver.skeleton.get_meta("mint_seat_error",999.0))
		if not _verify(car,driver.skeleton,key+" NPC"):
			return
		car.npc_driver.queue_free()
		car.npc_driver=null
		await process_frame
		player.enter_vehicle(car)
		if not _verify(car,player.skeleton,key+" PLAYER"):
			return
		# Walk/exit recovery restores standing body scale and visual origin.
		player.emerge_from_vehicle(car.driver_exit_pos())
		player.finish_exit()
		var visual:Node3D=player.character_state["visual"] as Node3D
		if not visual.scale.is_equal_approx(Vector3.ONE) or visual.position.length()>.01:
			fail(key+" human scale/position not restored on exit")
			return
		car.queue_free()
		await process_frame
	print("DRIVER POSE QA PASSED: all fifteen player and NPC seated poses")
	quit(0)
