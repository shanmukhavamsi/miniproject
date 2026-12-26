extends SceneTree
# Check the exact approved runtime cast and crowd density, not merely source meshes.
func _initialize()->void:
	call_deferred("_test")

func _fail(reason:String)->void:
	push_error("NPC CAST QA FAILED: "+reason)
	quit(1)

func _test()->void:
	var game:Node3D=load("res://main.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	if game.pedestrians.size()<60:
		_fail("Expanded crowd count is too low: "+str(game.pedestrians.size()))
		return
	var models:Dictionary={}
	var active:int=0
	for npc:CityPedestrian in game.pedestrians:
		if not npc.character_asset.begins_with("res://assets/npcs/"):
			_fail("Legacy NPC appears in live crowd: "+npc.character_asset)
			return
		models[npc.character_asset]=true
		var visual:Node3D=npc.anim_state.get("visual")
		var animator:AnimationPlayer=npc.anim_state.get("animator")
		if visual==null or animator==null or visual.find_children("*","Skeleton3D",true,false).is_empty():
			_fail("NPC lacks actual animation rig: "+npc.character_asset)
			return
		for clip:String in ["Idle","Walk","Run"]:
			var valid:bool=false
			for name_:String in animator.get_animation_list():
				if name_.get_slice("/",name_.get_slice_count("/")-1).to_lower()==clip.to_lower():valid=true
			if not valid:
				_fail("Missing clip "+clip+" in "+npc.character_asset)
				return
		if npc.lod_active:active+=1
	if models.size()!=15 or active<10 or active>32:
		_fail("Cast diversity or mobile crowd budget incorrect: "+str([models.size(),active]))
		return
	var driver_models:Dictionary={}
	var driver_count:int=0
	for vehicle:CityVehicle in game.fleet:
		if not vehicle.has_npc_driver():continue
		var driver:VehicleOccupant=vehicle.npc_driver
		driver_count+=1
		if not driver.character_asset.begins_with("res://assets/npcs/") or not driver.fit_ok:
			_fail("Legacy or unfitted driver in "+vehicle.vehicle_key+" "+driver.character_asset)
			return
		driver_models[driver.character_asset]=true
	if driver_count!=15 or driver_models.size()!=15:
		_fail("Missing or insufficiently varied new drivers: "+str([driver_count,driver_models.size()]))
		return
	if game.player.character_state["visual"].get_meta("character_asset","")!=HighDetail.HERO:
		_fail("Hero does not use distinct approved design")
		return
	# Move player focus to airport/port; active crowd must adapt on demand.
	game._update_crowd_lod(Vector3(-240,.22,0))
	var far_active:int=0
	for npc:CityPedestrian in game.pedestrians:
		if npc.lod_active:far_active+=1
	if far_active<1 or far_active>32:
		_fail("Crowd not available in expanded districts")
		return
	print("NPC CAST QA PASSED: ",game.pedestrians.size()," pedestrians, ",models.size()," approved Mint models, ",active," initial active, ",far_active," airport active; ",driver_count," approved Mint drivers, ",driver_models.size()," driver styles, unique hero and rigged locomotion")
	quit(0)
