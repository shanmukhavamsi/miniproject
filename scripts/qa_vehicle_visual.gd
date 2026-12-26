extends SceneTree
# Real GL Compatibility render regression: not a pivot-only test.
# Run under Xvfb, not --headless, so actual imported surfaces and PBR are rendered.
func _initialize()->void:
	call_deferred("_test")

func _frame() -> Image:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	return get_root().get_texture().get_image()

func _changed(a:Image,b:Image)->int:
	var changes:int=0
	if a.get_size()!=b.get_size():return 0
	for y in range(0,a.get_height(),3):
		for x in range(0,a.get_width(),3):
			var c:Color=a.get_pixel(x,y)
			var d:Color=b.get_pixel(x,y)
			if absf(c.r-d.r)+absf(c.g-d.g)+absf(c.b-d.b)>.18:changes+=1
	return changes

func _fail(reason:String)->void:
	push_error("VEHICLE VISUAL QA FAILED: "+reason)
	quit(1)

func _test()->void:
	var root3d:=Node3D.new()
	get_root().add_child(root3d)
	var camera:=Camera3D.new()
	camera.fov=48
	root3d.add_child(camera)
	camera.current=true
	var light:=DirectionalLight3D.new()
	root3d.add_child(light)
	light.rotation_degrees=Vector3(-48,-38,0)
	light.light_energy=1.1
	var env:=WorldEnvironment.new()
	env.environment=Environment.new()
	env.environment.background_mode=Environment.BG_COLOR
	env.environment.background_color=Color(.22,.28,.33)
	env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color=Color(.8,.85,.95)
	env.environment.ambient_light_energy=.85
	root3d.add_child(env)
	var floor_mesh:=MeshInstance3D.new()
	var base:=PlaneMesh.new()
	base.size=Vector2(100,100)
	floor_mesh.mesh=base
	var ground_mat:=StandardMaterial3D.new()
	ground_mat.albedo_color=Color(.30,.32,.34)
	floor_mesh.material_override=ground_mat
	root3d.add_child(floor_mesh)
	var directory:String=ProjectSettings.globalize_path("res://build/visual-qa")
	DirAccess.make_dir_recursive_absolute(directory)
	for spec:Dictionary in VehicleCatalog.all_specs():
		var key:String=str(spec["key"])
		var car:=CityVehicle.new()
		car.configure_vehicle(key,"original")
		root3d.add_child(car)
		var length_:float=car.vehicle_length()
		camera.position=Vector3(-length_*.88,maxf(1.2,car.vehicle_height()*.86),length_*.70)
		camera.look_at(Vector3(0,car.vehicle_height()*.48,0),Vector3.UP)
		var closed:Image=await _frame()
		if closed==null or closed.is_empty():
			_fail("no rendered image "+key)
			return
		closed.save_png(directory+"/"+key+"_closed.png")
		if not car.is_bike():
			var pieces:Array[Node]=car.driver_door.find_children("*","MeshInstance3D",true,false)
			if pieces.is_empty():
				_fail(key+" has no actual moving panel")
				return
			var panel:MeshInstance3D=pieces[0] as MeshInstance3D
			var arrays:Array=panel.mesh.surface_get_arrays(0)
			var verts:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
			var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
			if indices.is_empty():
				for i:int in range(verts.size()):indices.append(i)
			var before:Array[Vector3]=[]
			for idx:int in indices:before.append(panel.to_global(verts[idx]))
			car.set_driver_door_open(true)
			car._physics_process(.7)
			var max_swing:float=0
			var moving:int=0
			for i:int in range(indices.size()):
				var travel:float=(panel.to_global(verts[indices[i]])-before[i]).dot(Vector3.LEFT)
				max_swing=maxf(max_swing,travel)
				if travel>.15:moving+=1
			if max_swing<.28 or moving<20:
				_fail(key+" door actual panel displacement insufficient")
				return
			var opened:Image=await _frame()
			opened.save_png(directory+"/"+key+"_open.png")
			var changed:int=_changed(closed,opened)
			# Significant image movement, excluding camera/light changes.
			# A pivot rotating behind a static exterior cannot pass.
			if changed<60:
				_fail(key+" door changed too few visible pixels: "+str(changed))
				return
			print("VISIBLE DOOR RENDER ",key," changed samples=",changed)
			car.set_driver_door_open(false)
			car._physics_process(.7)
		HighDetail.animate_wheels(car.wheel_rig,car.wheel_radius()*1.08,.45,.2,car.wheel_radius())
		var turned:Image=await _frame()
		turned.save_png(directory+"/"+key+"_wheels_turned.png")
		# Render the real occupant on every model, with enough framing for the rider.
		car.occupy_with_npc()
		var aim_y:float=car.vehicle_height()*.55 if not car.is_bike() else 1.12
		camera.position=Vector3(-length_*1.05,maxf(1.7,car.vehicle_height()*.85),-length_*.58)
		camera.look_at(Vector3(0,aim_y,0),Vector3.UP)
		var seated_front:Image=await _frame()
		seated_front.save_png(directory+"/"+key+"_driver_front.png")
		if car.is_bike():
			camera.position=Vector3(length_*1.15,1.55,length_*.30)
			camera.look_at(Vector3(0,aim_y,0),Vector3.UP)
			var seated_side:Image=await _frame()
			seated_side.save_png(directory+"/"+key+"_rider_side.png")
		print("VEHICLE VISUAL RENDER ",key)
		car.queue_free()
		await process_frame
	print("VEHICLE VISUAL QA PASSED: all 15 rendered, every non-bike door visibly moves")
	quit(0)
