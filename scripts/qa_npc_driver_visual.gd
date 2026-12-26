extends SceneTree
# Actual GL Compatibility visual proof for the new approved driver cast.
# Run under Xvfb in Android CI, using original textured skin and vehicles.
func _initialize()->void:
	call_deferred("_test")

func _frame()->Image:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func _fail(reason:String)->void:
	push_error("NPC DRIVER VISUAL QA FAILED: "+reason)
	quit(1)

func _test()->void:
	var stage:=Node3D.new()
	root.add_child(stage)
	var camera:=Camera3D.new()
	camera.fov=48
	stage.add_child(camera)
	camera.current=true
	var env:=WorldEnvironment.new()
	env.environment=Environment.new()
	env.environment.background_mode=Environment.BG_COLOR
	env.environment.background_color=Color(.22,.28,.33)
	env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color=Color(.82,.87,.95)
	env.environment.ambient_light_energy=.85
	stage.add_child(env)
	var key_light:=DirectionalLight3D.new()
	key_light.rotation_degrees=Vector3(-48,-38,0)
	key_light.light_energy=1.1
	stage.add_child(key_light)
	var floor_mesh:=MeshInstance3D.new()
	var plane:=PlaneMesh.new()
	plane.size=Vector2(100,100)
	floor_mesh.mesh=plane
	var floor_mat:=StandardMaterial3D.new()
	floor_mat.albedo_color=Color(.29,.33,.35)
	floor_mesh.material_override=floor_mat
	stage.add_child(floor_mesh)
	var output:String=ProjectSettings.globalize_path("res://build/visual-qa")
	DirAccess.make_dir_recursive_absolute(output)
	var used:Dictionary={}
	for spec:Dictionary in VehicleCatalog.all_specs():
		var key:String=str(spec["key"])
		var car:=CityVehicle.new()
		car.configure_vehicle(key,"original")
		stage.add_child(car)
		car.occupy_with_npc()
		var actor:VehicleOccupant=car.npc_driver
		if actor==null or not actor.fit_ok or not VehicleOccupant.is_mint_rig(actor.skeleton):
			_fail(key+" has no fitted approved NPC driver")
			return
		used[actor.character_asset]=true
		car.set_physics_process(false)
		var target:Vector3=car.driver_seat_pos()+Vector3.UP*.38
		if car.is_bike():
			camera.position=Vector3(-car.vehicle_length()*.90,car.vehicle_height()*1.05,car.vehicle_length()*.45)
			camera.look_at(Vector3(0,car.vehicle_height()*.60,0),Vector3.UP)
		else:
			car.set_driver_door_open(true)
			car._physics_process(.75)
			camera.position=target+Vector3(-maxf(2.65,car.vehicle_width()*1.05),.70,1.45)
			camera.look_at(target,Vector3.UP)
		var shot:Image=await _frame()
		if shot==null or shot.is_empty():
			_fail("empty seated frame "+key)
			return
		shot.save_png(output+"/npc_driver_"+key+"_"+actor.character_asset.get_file().get_basename()+".png")
		print("NPC SEATED RENDER ",key," ",actor.character_asset)
		car.queue_free()
		await process_frame
	if used.size()!=15:
		_fail("expected 15 distinct approved drivers, got "+str(used.size()))
		return
	print("NPC DRIVER VISUAL QA PASSED: all fifteen unique seated approved driver meshes")
	quit(0)
