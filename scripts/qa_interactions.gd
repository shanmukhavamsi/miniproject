extends SceneTree

# Engine-level regression tests on the actual imported approved 3D models.
# Test door pivots, real physics collisions, stop-for-player traffic,
# animation transition sequence and punch/kick states in the Godot runtime.

func _initialize()->void:
	call_deferred("_run")

func fail(message:String)->void:
	push_error("QA FAILED: "+message)
	quit(1)

func _run()->void:
	var scene:=Node3D.new()
	get_root().add_child(scene)
	var ground:=StaticBody3D.new()
	ground.name="SolidGround"
	ground.position=Vector3(0,-.35,0)
	scene.add_child(ground)
	var ground_node:=CollisionShape3D.new()
	var floor_box:=BoxShape3D.new()
	floor_box.size=Vector3(200,.65,200)
	ground_node.shape=floor_box
	ground.add_child(ground_node)

	var car:=CityVehicle.new()
	car.position=Vector3(10,0,0)
	scene.add_child(car)
	if car.collider==null or car.hull_shape==null:
		fail("Drivable car has no solid physics hull")
		return
	if car.driver_door==null:
		fail("Original rigged car lacks driver door hinge")
		return
	car.set_driver_door_open(true)
	for i in range(44):
		await physics_frame
	if not car.is_door_open():
		fail("Approved car door did not animate open")
		return
	car.set_driver_door_open(false)
	for i in range(44):
		await physics_frame
	if not car.is_door_closed():
		fail("Approved car door did not close")
		return
	print("QA PASS: Original textured PBR car door swings open and closes")

	var obstacle:=StaticBody3D.new()
	obstacle.position=Vector3(10,.8,-6)
	scene.add_child(obstacle)
	var obstacle_shape:=CollisionShape3D.new()
	var wall:=BoxShape3D.new()
	wall.size=Vector3(3.5,2.0,1.4)
	obstacle_shape.shape=wall
	obstacle.add_child(obstacle_shape)
	for i in range(3):await physics_frame
	var blocked:Vector3=car._safe_motion(Vector3(0,0,-10))
	if blocked.length()>=7:
		fail("Car swept collider crossed a solid obstacle")
		return
	print("QA PASS: Drivable car hull prevents passing through physical obstacles")

	var player:=FreeRoamPlayer.new()
	player.global_position=car.driver_door_stand()+Vector3(-.26,0,.08)
	scene.add_child(player)
	var ctl:=CarActionController.new()
	scene.add_child(ctl)
	ctl.setup(player,car)
	for i in range(5):await physics_frame
	if not ctl.begin_enter():
		fail("Entry sequence refused stationary car")
		return
	for i in range(280):
		await physics_frame
		if car.driven and player.is_driving and not ctl.busy():
			break
	if not car.driven or not player.is_driving or ctl.busy():
		fail("Door-open / walk-into-car / door-close sequence never finished")
		return
	if not car.is_door_closed():
		fail("Car door left open while driving")
		return
	print("QA PASS: Player walks to driver door, reaches, enters and closes door")
	if not ctl.begin_exit():
		fail("Exit sequence refused stopped car")
		return
	for i in range(260):
		await physics_frame
		if not player.is_driving and not ctl.busy():
			break
	if player.is_driving or ctl.busy():
		fail("Car exit action never completed")
		return
	if not car.is_door_closed() or not player.visible:
		fail("Car exit left actor hidden or door open")
		return
	print("QA PASS: Player exits through door and restores solid collision")

	if not player.start_attack("punch"):
		fail("Punch action not available on foot")
		return
	for i in range(45):await physics_frame
	if player.attack_kind!="":
		fail("Punch action did not finish")
		return
	if not player.start_attack("kick"):
		fail("Kick action not available on foot")
		return
	for i in range(55):await physics_frame
	if player.attack_kind!="":
		fail("Kick action did not finish")
		return
	print("QA PASS: Rigged human punch and kick actions complete")

	player.global_position=Vector3(55,.05,-7.0)
	# Keep the solid player in the traffic lane to trigger gentle automatic braking.
	var traffic:=CityTraffic.new()
	traffic.position=Vector3(55,0,0)
	traffic.travel_axis=0
	traffic.direction_=-1
	traffic.rotation.y=0.0
	scene.add_child(traffic)
	for i in range(140):await physics_frame
	if traffic.speed>3.5 or not traffic.is_braking_for_obstacle():
		fail("Traffic did not slow for human in its lane: speed="+str(traffic.speed))
		return
	if traffic.position.z < -5.7:
		fail("Traffic drove through solid player")
		return
	print("QA PASS: AI car brakes and stays behind blocking player")
	traffic.queue_free()
	var occupied:=CityTraffic.new()
	occupied.vehicle_key="silver_sedan_car"
	occupied.position=Vector3(-55,0,0)
	occupied.travel_axis=0
	occupied.direction_=-1
	occupied.rotation.y=0
	scene.add_child(occupied)
	if not occupied.has_npc_driver() or occupied.driver_door==null:
		fail("Traffic lacks occupant or opening door")
		return
	player.global_position=occupied.driver_door_stand()+Vector3(-.26,0,.08)
	ctl.setup(player,occupied)
	for i in range(5):await physics_frame
	if not ctl.begin_enter():
		fail("Occupied vehicle refused takeover")
		return
	for i in range(660):
		await physics_frame
		if occupied.driven and player.is_driving and not ctl.busy():break
	if occupied.autonomous or occupied.has_npc_driver() or not occupied.driven or not player.is_driving or not occupied.is_door_closed():
		fail("Occupied vehicle takeover failed to complete ordered handoff; phase="+ctl.phase)
		return
	print("QA PASS: occupied driver exits before player drives")
	print("QA PASSED: collisions, door entry/exit, combat and traffic")
	quit(0)
