extends SceneTree
func _initialize()->void:call_deferred("_test")
func _test()->void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	while not game.startup_complete or game.process_mode==Node.PROCESS_MODE_DISABLED:await process_frame
	Engine.max_fps=0
	for i in range(100):await physics_frame
	var car:CityVehicle=game.main_car
	assert(is_instance_valid(car.lamp_rig))
	game.day_night.set_hour(13)
	assert(not car.lamp_rig.is_front_lit() and not car.lamp_rig.is_rear_lit())
	car.driven=true
	game.hud.in_car=true
	Input.action_press("move_back")
	var axis:Vector2=game.hud.get_move_vector()
	car.tick_pedal_drive(1.0/60.0,axis,game.hud.brake_held)
	assert(car.lamp_rig.is_rear_lit() and not car.lamp_rig.is_front_lit())
	Input.action_release("move_back")
	axis=game.hud.get_move_vector()
	car.tick_pedal_drive(1.0/60.0,axis,game.hud.brake_held)
	assert(not car.lamp_rig.is_rear_lit())
	Input.action_press("jump")
	axis=game.hud.get_move_vector()
	assert(not game.hud.brake_held)
	Input.action_release("jump")
	game.day_night.set_hour(23)
	for v:CityVehicle in game.fleet:
		assert(v.night_lamps)
		if is_instance_valid(v.lamp_rig):assert(v.lamp_rig.is_front_lit() and v.lamp_rig.is_rear_lit())
	var tail:float=car.lamp_rig.rear_brightness()
	car.tick_pedal_drive(1.0/60.0,Vector2.ZERO,true)
	assert(car.lamp_rig.rear_brightness()>tail)
	game.day_night.set_hour(12)
	assert(not car.lamp_rig.is_front_lit() and car.lamp_rig.is_rear_lit())
	car.tick_pedal_drive(1.0/60.0,Vector2.ZERO,false)
	assert(not car.lamp_rig.is_rear_lit())
	assert(game.pedestrians.size()==63 and game.fleet.size()==18)
	assert(game.driving_radio.playlist.size()==21 or game.driving_radio.defer_startup)
	print("V0.13 INTEGRATED PASS: all fleet night state, DOWN-only daytime braking, night intensity, original crowd and fleet")
	quit()
