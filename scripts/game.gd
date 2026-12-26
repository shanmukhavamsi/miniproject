extends Node3D

var city:CoastCity
var player:FreeRoamPlayer
var main_car:CityVehicle
var fleet:Array[CityVehicle]=[]
var camera:Camera3D
var hud:CityHUD
var yaw:float=0.0
var pitch:float=0.1
var elapsed:float=0.0
var camera_near:bool=false
var car_manual_orbit_timer:float=0.0
var car_actions:CarActionController

func _ready() -> void:
	_add_environment()
	city=CoastCity.new()
	city.name="World"
	add_child(city)
	player=FreeRoamPlayer.new()
	player.position=city.player_spawn
	add_child(player)
	main_car=CityVehicle.new()
	main_car.configure_vehicle("green_sedan","original")
	main_car.position=city.car_spawn
	main_car.rotation.y=-.12
	add_child(main_car)
	fleet.append(main_car)
	_spawn_approved_vehicle_fleet()
	_spawn_people_and_traffic()
	camera=Camera3D.new()
	camera.fov=69.0
	camera.near=.09
	camera.far=600.0
	camera.current=true
	add_child(camera)
	var overlay:=CanvasLayer.new()
	overlay.layer=3
	add_child(overlay)
	hud=CityHUD.new()
	overlay.add_child(hud)
	car_actions=CarActionController.new()
	car_actions.name="CarEntryExitActions"
	add_child(car_actions)
	car_actions.setup(player,main_car)
	car_actions.entered_car.connect(_on_entered_car)
	car_actions.exited_car.connect(_on_exited_car)
	car_actions.action_refused.connect(_on_car_action_refused)
	player.attack_impact.connect(_on_player_attack_impact)
	camera.position=player.position+Vector3(0,5,7)
	camera.look_at(player.position+Vector3(0,1,0),Vector3.UP)

func _add_environment() -> void:
	var env:=Environment.new()
	env.background_mode=Environment.BG_SKY
	var sky:=Sky.new()
	var atmos:=ProceduralSkyMaterial.new()
	atmos.sky_top_color=Color("346e96")
	atmos.sky_horizon_color=Color("a7c5cf")
	atmos.ground_bottom_color=Color("a49b82")
	atmos.ground_horizon_color=Color("b7b9af")
	sky.sky_material=atmos
	env.sky=sky
	env.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source=Environment.REFLECTION_SOURCE_BG
	env.ambient_light_energy=.67
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	var world:=WorldEnvironment.new()
	world.environment=env
	add_child(world)
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-53,-24,0)
	sun.light_energy=1.07
	sun.light_color=Color("fff3db")
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=95.0
	add_child(sun)

func _spawn_people_and_traffic() -> void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=12771
	for i in range(9):
		var npc:=CityPedestrian.new()
		var gx:float=float(rng.randi_range(-2,1)) * 78.0 + 39.0
		var gz:float=float(rng.randi_range(-2,1)) * 78.0 + 39.0
		var edge:float=26.0 if rng.randi()%2==0 else -26.0
		if rng.randi()%2==0:
			npc.position=Vector3(gx+edge,.22,gz+rng.randf_range(-16,16))
		else:
			npc.position=Vector3(gx+rng.randf_range(-16,16),.22,gz+edge)
		add_child(npc)
	var ai_models:Array[String]=["black_crossover_suv","yellow_taxi_cab","black_suv","green_sedan","blue_pickup_truck","black_sedan","silver_sedan_car","city_transit_bus","coach_tour_bus","luxury_sleeper_bus"]
	for i in range(10):
		var npc_car:=CityTraffic.new()
		npc_car.vehicle_key=ai_models[i]
		npc_car.paint_key=VehicleCatalog.COLOR_KEYS[(i+1)%VehicleCatalog.COLOR_KEYS.size()]
		var line:int=i%5 - 2
		var point:float=-174 + fposmod(float(i*21),344.0)
		if i%2==0:
			npc_car.travel_axis=0
			npc_car.position=Vector3(float(line)*78+(-3.8 if i%4==0 else 3.8),0,point)
			npc_car.direction_=1 if i%4==0 else -1
			npc_car.rotation.y=PI if npc_car.direction_==1 else 0
		else:
			npc_car.travel_axis=1
			npc_car.position=Vector3(point,0,float(line)*78+(-3.8 if i%4==1 else 3.8))
			npc_car.direction_=1 if i%4==1 else -1
			npc_car.rotation.y=-PI*.5 if npc_car.direction_==1 else PI*.5
		add_child(npc_car)
		fleet.append(npc_car)


func _spawn_approved_vehicle_fleet()->void:
	# One parked, solid model of every approved vehicle is visible in-world.
	# Parked models are spaced along the east/west road; large buses are
	# given extra clearance so their colliders don't overlap.
	var keys:Array[String]=[
		"black_sedan","silver_sedan_car","black_suv","black_crossover_suv",
		"blue_pickup_truck","yellow_taxi_cab","blue_sport_bike_motorcycle",
		"black_cruiser_motorcycle","cafe_racer_motorcycle","blue_motocross_bike",
		"city_transit_bus","indian_state_transport_bus","coach_tour_bus",
		"luxury_sleeper_bus"
	]
	var sites:Array[Vector3]=[
		Vector3(-18,0,-5.4),Vector3(-34,0,-5.4),Vector3(-49,0,-5.4),
		Vector3(-64,0,-5.4),Vector3(-86,0,-5.4),Vector3(-102,0,-5.4),
		Vector3(27,0,5.5),Vector3(40,0,5.5),Vector3(53,0,5.5),
		Vector3(65,0,5.5),Vector3(97,0,4.5),Vector3(115,0,4.5),
		Vector3(135,0,4.5),Vector3(155,0,4.5)
	]
	for i in range(keys.size()):
		var parked:=CityVehicle.new()
		var paint:String=VehicleCatalog.COLOR_KEYS[(i%6)+1]
		parked.configure_vehicle(keys[i],paint)
		parked.position=sites[i]
		parked.rotation.y=PI*.5
		add_child(parked)
		fleet.append(parked)

func _closest_approved_vehicle(max_distance:float)->CityVehicle:
	var nearest:CityVehicle=null
	var distance_:float=max_distance
	for vehicle:CityVehicle in fleet:
		if not is_instance_valid(vehicle):continue
		if vehicle.driven or vehicle.boarding_reserved:continue
		if not vehicle.is_car_stopped() and not (vehicle is CityTraffic):continue
		var here:float=player.global_position.distance_to(vehicle.driver_door_stand())
		if here<distance_:
			nearest=vehicle
			distance_=here
	return nearest


func _on_entered_car()->void:
	hud.in_car=true
	hud.reverse_selected=false
	hud.vehicle_title=main_car.get_vehicle_name()
	yaw=main_car.rotation.y
	car_manual_orbit_timer=0.0
	hud.objective="DRIVE WITH LEFT / RIGHT + GAS / BRAKE"

func _on_exited_car()->void:
	hud.in_car=false
	hud.reverse_selected=false
	hud.vehicle_title=""
	hud.objective="EXPLORE THE NEIGHBORHOOD"

func _on_car_action_refused(reason:String)->void:
	hud.objective=reason

func _on_player_attack_impact(kind:String)->void:
	if player.is_driving or player.is_transitioning:return
	var facing:Vector3=-player.model.global_transform.basis.z.normalized()
	for target:Node in get_tree().get_nodes_in_group("pedestrians"):
		var npc:CityPedestrian=target as CityPedestrian
		if npc==null:continue
		var relative:Vector3=npc.global_position-player.global_position
		relative.y=0
		if relative.length()>2.45 or relative.length()<.01:continue
		if relative.normalized().dot(facing)<.32:continue
		npc.take_hit(kind,facing)
		hud.objective="KICK CONNECTED" if kind=="kick" else "PUNCH CONNECTED"
		break

func _physics_process(delta:float) -> void:
	if hud==null or car_actions==null:return
	if hud.paused:return
	elapsed+=delta
	var look_delta:Vector2=hud.take_look_delta()
	yaw-=look_delta.x*.0046
	pitch=clampf(pitch+look_delta.y*.0032,-.35,.6)
	if main_car.driven and absf(look_delta.x)>1.0:
		car_manual_orbit_timer=2.3
	if hud.take_camera_toggle():
		camera_near=not camera_near

	if hud.take_interact() and not car_actions.busy():
		if player.is_driving:
			if car_actions.begin_exit():
				hud.objective="STOPPED — GETTING OUT"
		else:
			var selected:CityVehicle=_closest_approved_vehicle(8.8)
			if selected!=null:
				main_car=selected
				car_actions.setup(player,main_car)
				if car_actions.begin_enter():
					hud.objective="BOARDING "+main_car.get_vehicle_name().to_upper()
			else:
				hud.objective="MOVE CLOSER TO A VEHICLE"
	if hud.take_paint():
		var paint_target:CityVehicle=main_car if player.is_driving else _closest_approved_vehicle(9.0)
		if paint_target!=null:
			var new_paint:String=paint_target.next_paint()
			hud.objective=paint_target.get_vehicle_name().to_upper()+" — "+VehicleCatalog.color_description(new_paint).to_upper()
		else:
			hud.objective="APPROACH A VEHICLE TO CHANGE ITS COLOUR"

	if not car_actions.busy() and not player.is_driving:
		if hud.take_punch():
			if player.start_attack("punch"):
				hud.objective="PUNCH"
		if hud.take_kick():
			if player.start_attack("kick"):
				hud.objective="KICK"
	else:
		# One-shot controls should not queue actions after getting out.
		hud.take_punch()
		hud.take_kick()

	if main_car.driven and hud.take_reverse_toggle():
		if absf(main_car.speed)<.8:
			hud.reverse_selected=not hud.reverse_selected
			hud.objective="REVERSE ENGAGED — PRESS GAS" if hud.reverse_selected else "DRIVE ENGAGED — PRESS GAS"
		else:
			hud.objective="STOP BEFORE SELECTING REVERSE"

	var movement:Vector2=hud.get_move_vector()
	if main_car.driven:
		main_car.tick_drive(delta,movement,hud.brake_held)
		player.global_position=main_car.driver_seated_root()
		player.visible=true
		player.model.global_rotation.y=main_car.global_rotation.y
		car_manual_orbit_timer=maxf(0.0,car_manual_orbit_timer-delta)
		if car_manual_orbit_timer<=0.0:
			yaw=lerp_angle(yaw,main_car.rotation.y,clampf(delta*5.1,0,1))
	else:
		if not (main_car is CityTraffic and (main_car as CityTraffic).autonomous):
			main_car.tick_drive(delta,Vector2.ZERO,false)
		if not car_actions.busy():
			player.tick_motion(delta,movement,yaw,hud.sprint_held or Input.is_action_pressed("sprint"),hud.take_jump())
		if not car_actions.busy() and player.attack_kind=="" and elapsed>5:
			if _closest_approved_vehicle(6.2)!=null:
				hud.objective="TAP CAR TO OPEN DOOR AND ENTER"
			elif elapsed<22:
				hud.objective="EXPLORE THE CITY • FIND YOUR CAR"

	var target_pos:Vector3=main_car.global_position if main_car.driven else player.global_position
	var forward:Vector3=HighDetail.forward_for_yaw(yaw)
	var distance_:float=(6.1 if camera_near else 9.0) if main_car.driven else 5.8
	var lift:float=(3.25 if camera_near else 4.1) if main_car.driven else 3.5
	var cam_target:Vector3=target_pos-forward*distance_+Vector3.UP*(lift+pitch*4.0)
	camera.global_position=camera.global_position.lerp(cam_target,clampf(delta*6.2,0,1))
	camera.look_at(target_pos+Vector3.UP*(1.0 if main_car.driven else 1.45),Vector3.UP)
	hud.player_position=target_pos
	hud.camera_yaw=yaw
	hud.speed=main_car.speed_kmh()
	hud.vehicle_title=main_car.get_vehicle_name() if player.is_driving else ""
