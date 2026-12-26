extends SceneTree
# Exercise the exact Android startup and on-demand route in the same engine,
# without requiring the Android emulator or exposing private radio.
func _initialize()->void:
	call_deferred("_test")

func _fail(message:String)->void:
	push_error("MOBILE QA FAILED: "+message)
	quit(1)

func _test()->void:
	var started:int=Time.get_ticks_msec()
	var game:Node3D=load("res://main.tscn").instantiate()
	root.add_child(game)
	for frame:int in range(1200):
		await process_frame
		if game.startup_complete and game.process_mode!=Node.PROCESS_MODE_DISABLED:break
	if not game.startup_complete or game.process_mode==Node.PROCESS_MODE_DISABLED:
		_fail("Startup failed to reach interactive state")
		return
	var elapsed:int=Time.get_ticks_msec()-started
	if not game.mobile_streaming or ProjectSettings.get_setting("display/window/handheld/orientation")!=0:
		_fail("Mobile or landscape settings not enabled")
		return
	if game.pedestrians.size()!=63 or game.fleet.size()!=18 or game.city.mobile_batched_boxes<80:
		_fail("Lost city detail, pedestrians or traffic")
		return
	if not is_instance_valid(game.player.character_state["visual"]) or not is_instance_valid(game.main_car.visual):
		_fail("Hero or starting car missing")
		return
	if game.driving_radio.radio_initialized:
		_fail("Radio resources were loaded before driving")
		return
	var start_resident:int=0
	var start_cars:int=0
	for npc:CityPedestrian in game.pedestrians:
		if is_instance_valid(npc.model):start_resident+=1
	var models:Dictionary={}
	var drivers:Dictionary={}
	for vehicle:CityVehicle in game.fleet:
		if is_instance_valid(vehicle.visual):start_cars+=1
		if vehicle.has_npc_driver():drivers[vehicle.npc_driver.character_asset]=true
	for npc:CityPedestrian in game.pedestrians:models[npc.character_asset]=true
	if models.size()!=15 or drivers.size()!=15 or start_resident>6 or start_cars>7:
		_fail("Incorrect hero/cast identities or eager asset loading "+str([start_resident,start_cars]))
		return
	# Freeze physics for deterministic memory/streaming checks. Invoke the
	# actual streaming controller with multiple focus locations.
	game.process_mode=Node.PROCESS_MODE_DISABLED
	var origin:Vector3=game.player.global_position
	game._update_crowd_lod(origin)
	for j:int in range(50):game._stream_mobile(origin,true)
	var near_count:int=0
	var near_car_count:int=0
	var near_driver_count:int=0
	for npc:CityPedestrian in game.pedestrians:
		if is_instance_valid(npc.model):
			near_count+=1
			if npc.anim_state.get("animator")==null or not npc.lod_active:
				_fail("Resident pedestrian missing original rig")
				return
	for v:CityVehicle in game.fleet:
		if is_instance_valid(v.visual):near_car_count+=1
		if v.has_npc_driver() and not v.npc_driver.state.is_empty():
			if not v.npc_driver.fit_ok:
				_fail("Resident NPC driver not correctly fitted")
				return
			near_driver_count+=1
	if near_count<8 or near_count>32 or near_car_count<3 or near_car_count==18:
		_fail("Streaming did not populate dense local scene or allocated all vehicles "+str([near_count,near_car_count]))
		return
	var focus:=Vector3(-240,.22,0)
	game._update_crowd_lod(focus)
	for j:int in range(50):game._stream_mobile(focus,true)
	var distant_active:int=0
	for npc:CityPedestrian in game.pedestrians:
		if is_instance_valid(npc.model):
			distant_active+=1
			if npc.global_position.distance_to(focus)>125:
				_fail("Inactive distant NPC retained heavy mesh")
				return
	if distant_active<1:
		_fail("Airport characters not streamed")
		return
	for v:CityVehicle in game.fleet:
		if is_instance_valid(v.visual) and v.global_position.distance_to(focus)>146:
			_fail("Distant vehicle retained heavy mesh")
			return
	# Traffic's complete logical identities and solid colliders remain.
	for v:CityVehicle in game.fleet:
		if not is_instance_valid(v.collider):
			_fail("Streaming removed physics hull")
			return
	game._update_crowd_lod(origin)
	for j:int in range(50):game._stream_mobile(origin,true)
	if not is_instance_valid(game.main_car.visual) or game.main_car.driver_door==null or game.main_car.wheel_rig.size()!=4:
		_fail("Vehicle failed to restore exact original wheels/door after return")
		return
	print("MOBILE QA PASSED: startup=",elapsed,"ms; initial ",start_resident," pedestrian meshes and ",start_cars," vehicle meshes; near ",near_count," pedestrians, ",near_car_count," vehicles and ",near_driver_count," fitted drivers; ",distant_active," airport NPCs; ",game.city.mobile_batched_boxes," exact boxes in ",game.city.mobile_batch_count," static batches; all 63 NPCs, 15 driver identities, 18 vehicles, full landscape and lazy radio")
	quit(0)
