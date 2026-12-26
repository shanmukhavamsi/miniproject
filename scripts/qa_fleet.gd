extends SceneTree

func _initialize()->void:
	call_deferred("_test")

func abort(message:String)->void:
	push_error("FLEET QA FAILED: "+message)
	quit(1)

func _test()->void:
	var holder:=Node3D.new()
	get_root().add_child(holder)
	var specs:Array[Dictionary]=VehicleCatalog.all_specs()
	if specs.size()!=15 or VehicleCatalog.COLOR_KEYS.size()!=7:
		abort("Expected 15 models and 7 color choices including originals")
		return
	var total_paint:int=0
	for i in range(specs.size()):
		var spec:Dictionary=specs[i]
		var key:String=str(spec["key"])
		var model_path:String=VehicleCatalog.model_path(key)
		if not ResourceLoader.exists(model_path):
			abort("Missing approved mesh "+model_path)
			return
		for shade:String in VehicleCatalog.COLOR_KEYS:
			if shade=="original":continue
			if not ResourceLoader.exists(VehicleCatalog.paint_path(key,shade)):
				abort("Missing exact PBR paint variant "+key+" "+shade)
				return
			total_paint+=1
		var car:=CityVehicle.new()
		car.configure_vehicle(key,"ruby")
		car.position=Vector3(i*20,0,0)
		holder.add_child(car)
		if car.visual==null or car.hull_shape==null or car.collider==null:
			abort("Model or solid collision missing: "+key)
			return
		if car.kind()!=str(spec["kind"]):
			abort("Vehicle classification incorrect: "+key)
			return
		if not car.is_bike():
			if car.driver_door==null:
				abort("Door hinge absent: "+key)
				return
			car.set_driver_door_open(true)
			car._physics_process(.7)
			if not car.is_door_open():
				abort("Door failed to open: "+key)
				return
			car.set_driver_door_open(false)
			car._physics_process(.7)
			if not car.is_door_closed():
				abort("Door failed to close: "+key)
				return
		var target:String=car.next_paint()
		if target!="ocean" or car.paint_key!="ocean":
			abort("Paint change did not update vehicle: "+key)
			return
		var expected_wheels:int=2 if car.kind()=="bike" else 4
		if car.wheel_rig.size()!=expected_wheels:
			abort("Original wheel geometry did not rig for "+key+" found "+str(car.wheel_rig.size()))
			return
		if car.hull_shape.size.z<float(spec["length"])*.7:
			abort("Vehicle collider too short: "+key)
			return
		if car.kind()=="bus" and car.max_speed>21.0:
			abort("Bus is not using heavy-vehicle physics: "+key)
			return
		if car.kind()=="bike" and car.steering<1.4:
			abort("Motorcycle steering incorrect: "+key)
			return
		var surface_found:bool=false
		for child:Node in car.visual.find_children("*","MeshInstance3D",true,false):
			var instance:MeshInstance3D=child as MeshInstance3D
			if instance.mesh!=null and instance.mesh.get_surface_count()>0:
				var mat:Material=instance.get_surface_override_material(0)
				if mat is BaseMaterial3D:
					var colored:BaseMaterial3D=mat as BaseMaterial3D
					if colored.albedo_texture!=null and colored.normal_texture!=null:
						surface_found=true
						break
		if not surface_found:
			abort("PBR albedo variant not applied or normal map missing: "+key)
			return
		print("FLEET QA PASS: ",key," ",car.kind()," ",target)
		car.queue_free()
		await process_frame
	if total_paint!=90:
		abort("Expected 90 paints, got "+str(total_paint))
		return
	var old:=CityVehicle.new()
	old.configure_vehicle("green_sedan","forest")
	holder.add_child(old)
	if not HighDetail.has_valid_door_rig(old.visual):
		abort("Original approved green sedan door rig lost")
		return
	var old_black:=CityVehicle.new()
	old_black.configure_vehicle("black_sedan","ruby")
	holder.add_child(old_black)
	if not HighDetail.has_valid_door_rig(old_black.visual):
		abort("Original black sedan door rig lost")
		return
	print("FLEET QA PASSED: 15 models, 90 paint variants, physical colliders")
	quit(0)
