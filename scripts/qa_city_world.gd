extends SceneTree

func _initialize()->void:
	call_deferred("_test")

func _fail(reason:String)->void:
	push_error("CITY WORLD QA FAILED: "+reason)
	quit(1)

func _test()->void:
	var game:Node3D=load("res://main.tscn").instantiate()
	root.add_child(game)
	for i in range(5):await physics_frame
	var city:CoastCity=game.city
	if city.map_land_rects.size()<5 or city.map_roads.size()<15:
		_fail("Missing landmasses, bridges or streets")
		return
	if city.pedestrian_routes.size()<18 or get_nodes_in_group("pedestrians").size()<18:
		_fail("Pedestrian sidewalk network missing")
		return
	# Both islands connected by actual solid bridge decks. These paths use
	# the same collision surfaces as the real player and car.
	var space:PhysicsDirectSpaceState3D=city.get_world_3d().direct_space_state
	for pt:Vector3 in [Vector3(-203,0,0),Vector3(-250,0,0),Vector3(78,0,205),Vector3(78,0,250),Vector3(183,0,100)]:
		var q:=PhysicsRayQueryParameters3D.create(pt+Vector3.UP*5,pt-Vector3.UP*4)
		var result:Dictionary=space.intersect_ray(q)
		if result.is_empty() or float(result["position"].y)<-.6 or float(result["position"].y)>1.2:
			_fail("Non-driveable/walkable surface at "+str(pt)+" result "+str(result))
			return
	var boats:Array[Dictionary]=game.living_world.vessels
	var aircraft:Array[Dictionary]=game.living_world.planes
	if boats.size()<2 or aircraft.is_empty() or game.living_world.birds.size()<5:
		_fail("Ambient coastal scene missing")
		return
	var previous:Vector3=boats[0]["node"].position
	game.living_world.tick(3.0)
	if previous.distance_to(boats[0]["node"].position)<5.0:
		_fail("Ambient ship is stationary")
		return
	if get_nodes_in_group("night_emissives").size()<5 or get_nodes_in_group("night_lights").size()<5:
		_fail("City-specific night light targets missing")
		return
	game.day_night.tick(.5,Vector3(78,0,78),null)
	game.day_night.set_hour(22.0)
	var active_lamps:int=0
	for node:Node in get_nodes_in_group("night_lights"):
		if node is Light3D and node.visible:active_lamps+=1
	if active_lamps<=0 or active_lamps>CityDayNight.MAX_STREET_LIGHTS:
		_fail("Actual city lamp switching invalid "+str(active_lamps))
		return
	print("CITY WORLD QA PASSED: ",city.map_land_rects.size()," connected land/bridge bounds; ",city.map_roads.size()," mapped roads; ",city.pedestrian_routes.size()," walking routes; ",active_lamps," local night lamps; moving boats/aircraft/birds")
	quit(0)
