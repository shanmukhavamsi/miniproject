extends SceneTree

func _initialize()->void:
	call_deferred("_run")

func fail(message:String)->void:
	push_error("TRAFFIC QA FAILED: "+message)
	quit(1)

func _run()->void:
	var game:Node3D=load("res://main.tscn").instantiate()
	root.add_child(game)
	while not game.startup_complete or game.process_mode==Node.PROCESS_MODE_DISABLED:await process_frame
	Engine.max_fps=0
	# Move the player clear of every lane so local traffic can be evaluated
	# without artificial test obstruction.
	game.player.global_position=Vector3(-30,.22,-30)
	var traffic:Array[CityTraffic]=[]
	var model_keys:Dictionary={}
	var parked_count:int=0
	for car:CityVehicle in game.fleet:
		if car is CityTraffic and car.autonomous:
			traffic.append(car)
			model_keys[car.vehicle_key]=true
			if not car.route_enabled:
				fail("Autonomous car without continuous route")
				return
		else:
			parked_count+=1
			if car.global_position.x<-24 or car.global_position.x>-10 or car.global_position.z> -10 or car.global_position.z < -38:
				fail("Stationary vehicle spawned outside designated parking plaza")
				return
	if model_keys.size()!=15 or traffic.size()!=15 or parked_count!=3:
		fail("Expected all 15 approved moving types and 3 parked vehicles")
		return
	var previous:Dictionary={}
	for car in traffic:previous[car]=car.global_position
	for i in range(7200):
		await physics_frame
		if i%60==0:
			for car in traffic:
				var p:Vector3=car.global_position
				var last:Vector3=previous[car]
				if p.distance_to(last)>12.0:
					fail("Teleport/jump in live traffic: "+car.vehicle_key)
					return
				previous[car]=p
				if not car.boarding_reserved and car.stationary_time>18.0:
					fail("Unobstructed autonomous queue deadlock: "+car.vehicle_key+" @ "+str(p))
					return
	for car in traffic:
		if car.distance_travelled<CityTraffic.LOOP_LENGTH*1.3:
			fail("Vehicle failed to circulate: "+car.vehicle_key+" "+str(car.distance_travelled))
			return
		print("TRAFFIC QA PASS: ",car.vehicle_key," travelled ",roundi(car.distance_travelled),"m over two minutes")
	# Existing isolated QA checks player obstruction. Here, ensure a stopped
	# traffic car has the ability to resume after a removable solid is cleared.
	var lead:CityTraffic=traffic[0]
	var wait_pos:Vector3=lead.route_point(lead.route_distance+12.0)
	var obstacle:=StaticBody3D.new()
	obstacle.position=wait_pos+Vector3.UP*.8
	game.add_child(obstacle)
	var shape_node:=CollisionShape3D.new()
	var shape:=BoxShape3D.new()
	shape.size=Vector3(2,1.4,2)
	shape_node.shape=shape
	obstacle.add_child(shape_node)
	for i in range(420):await physics_frame
	if lead.speed>.5:
		fail("Traffic did not stop at blocking object")
		return
	var stored_distance:float=lead.distance_travelled
	obstacle.queue_free()
	for i in range(540):await physics_frame
	if lead.distance_travelled-stored_distance<20:
		fail("Traffic did not resume once the obstacle cleared")
		return
	print("TRAFFIC QA PASSED: all models circulate, no teleportation or permanent unblocked queue, parked bays, obstruction recovery")
	quit(0)
