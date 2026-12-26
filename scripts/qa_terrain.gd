extends SceneTree
func _initialize()->void:
	call_deferred("_run")
func _run()->void:
	var city:=CoastCity.new()
	city.mobile_batching=true
	root.add_child(city)
	var player:=FreeRoamPlayer.new()
	root.add_child(player)
	var npc:=CityPedestrian.new()
	npc.character_asset=NPCatalog.path_for_index(0)
	root.add_child(npc)
	npc.set_physics_process(false)
	await physics_frame
	await physics_frame
	var failures:=0
	var tests:Array=[
		["Skyline sidewalk",Vector3(66,1,-53),.18],
		["Curb",Vector3(68.50,1,-52),.215],
		["Street",Vector3(75,1,-53),.016],
		["Parking",Vector3(-24.5,1,-26),.199],
		["Parking grass",Vector3(-52,1,-39),.285],
		["Park grass",Vector3(53,1,28),.285],
		["Park path",Vector3(39,1,20),.33],
		["Boardwalk",Vector3(169.6,1,0),.21],
		["Beach",Vector3(184,1,0),.0445],
		["Airport",Vector3(-246,1,-15),.09],
		["Runway",Vector3(-337,1,-20),.0595],
		["Port",Vector3(78,1,287),.091]]
	for entry in tests:
		for body:CharacterBody3D in [player,npc]:
			var other:CharacterBody3D=npc if body==player else player
			other.global_position=Vector3(0,10,0)
			body.global_position=entry[1]
			body.velocity=Vector3.ZERO
			await physics_frame
			for i in range(45):
				body.velocity.y-=19.6/60
				body.move_and_slide()
				await physics_frame
			var err:float=absf(body.global_position.y-float(entry[2]))
			print(entry[0]," ",body.name," y=",body.global_position.y," expected=",entry[2]," err=",err)
			if err>.045: failures+=1
	# Check the new terrain layer does not enter the existing vehicle queries.
	var floor_ray:=PhysicsRayQueryParameters3D.create(Vector3(66,.8,-53),Vector3(66,-.5,-53),1)
	floor_ray.exclude=[player.get_rid(),npc.get_rid()]
	var ground1:Dictionary=city.get_world_3d().direct_space_state.intersect_ray(floor_ray)
	floor_ray.collision_mask=2
	var ground2:Dictionary=city.get_world_3d().direct_space_state.intersect_ray(floor_ray)
	print("Original mask1 ground=",ground1.get("position")," walking layer2=",ground2.get("position"))
	if ground1.is_empty() or ground2.is_empty() or absf(ground1.position.y+.02)>.01 or absf(ground2.position.y-.18)>.01:failures+=1
	npc.queue_free()
	await physics_frame
	player.global_position=Vector3(72,1,-53)
	player.velocity=Vector3.ZERO
	for i in range(60):
		player.tick_motion(1.0/60,Vector2.ZERO,0,false,false)
		await physics_frame
	for i in range(130):
		player.tick_motion(1.0/60,Vector2(-1,0),0,false,false)
		await physics_frame
	print("Curb climb final ",player.global_position)
	if player.global_position.x>64 or absf(player.global_position.y-.18)>.045: failures+=1
	var start:float=player.global_position.y
	var highest:float=start
	for i in range(90):
		player.tick_motion(1.0/60,Vector2.ZERO,0,false,i==0)
		highest=maxf(highest,player.global_position.y)
		await physics_frame
	print("Jump apex ",highest," settled ",player.global_position.y)
	if highest<start+1.0 or absf(player.global_position.y-.18)>.045:failures+=1
	print("GROUND QA failures=",failures)
	quit(1 if failures>0 else 0)
