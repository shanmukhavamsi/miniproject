extends Node3D

var city:CoastCity
var player:FreeRoamPlayer
var main_car:CityVehicle
var camera:Camera3D
var hud:CityHUD
var yaw:float=0.0
var pitch:float=0.1
var elapsed:float=0.0
var camera_near:bool=false
var car_manual_orbit_timer:float=0.0

func _ready() -> void:
	_add_environment()
	city=CoastCity.new()
	city.name="World"
	add_child(city)
	player=FreeRoamPlayer.new()
	player.position=city.player_spawn
	add_child(player)
	main_car=CityVehicle.new()
	main_car.position=city.car_spawn
	main_car.rotation.y=-.12
	add_child(main_car)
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
	for i in range(10):
		var npc_car:=CityTraffic.new()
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

func _physics_process(delta:float) -> void:
	if hud==null:return
	if hud.paused:return
	elapsed += delta
	var look_delta:Vector2=hud.take_look_delta()
	yaw -= look_delta.x * .0046
	pitch=clampf(pitch+look_delta.y*.0032,-.35,.6)
	if main_car.driven and absf(look_delta.x)>1.0:
		car_manual_orbit_timer=2.3
	if hud.take_camera_toggle():
		camera_near=not camera_near
	var interact:bool=hud.take_interact()
	if interact:
		if main_car.driven:
			main_car.driven=false
			var exit_position:Vector3=main_car.global_position+main_car.global_transform.basis.x*3.0
			player.leave_vehicle(exit_position)
			hud.in_car=false
			hud.reverse_selected=false
			hud.objective="EXPLORE THE NEIGHBORHOOD"
		elif player.global_position.distance_to(main_car.global_position)<7.3:
			player.enter_vehicle()
			main_car.driven=true
			hud.in_car=true
			hud.reverse_selected=false
			yaw=main_car.rotation.y
			car_manual_orbit_timer=0.0
			hud.objective="DRIVE THROUGH PALM AVENUE"
	if main_car.driven and hud.take_reverse_toggle():
		if absf(main_car.speed)<0.8:
			hud.reverse_selected=not hud.reverse_selected
			hud.objective="REVERSE ENGAGED — PRESS GAS" if hud.reverse_selected else "DRIVE ENGAGED — PRESS GAS"
		else:
			hud.objective="STOP BEFORE SELECTING REVERSE"
	var movement:Vector2=hud.get_move_vector()
	if main_car.driven:
		main_car.tick_drive(delta,movement,hud.brake_held)
		player.global_position=main_car.global_position+Vector3(0,.5,0)
		car_manual_orbit_timer=maxf(0.0,car_manual_orbit_timer-delta)
		if car_manual_orbit_timer<=0.0:
			yaw=lerp_angle(yaw,main_car.rotation.y,clampf(delta*5.1,0.0,1.0))
	else:
		main_car.tick_drive(delta,Vector2.ZERO,false)
		player.tick_motion(delta,movement,yaw,hud.sprint_held or Input.is_action_pressed("sprint"),hud.take_jump())
		if player.global_position.distance_to(main_car.global_position)<6.8:
			hud.objective="TAP CAR OR PRESS E TO DRIVE"
		elif elapsed>6 and elapsed<22:
			hud.objective="EXPLORE THE CITY • FIND YOUR CAR"
	var target_pos:Vector3=main_car.global_position if main_car.driven else player.global_position
	var forward:Vector3=Vector3(sin(yaw),0,-cos(yaw))
	var distance_:float=(6.1 if camera_near else 9.0) if main_car.driven else 5.8
	var lift:float=(3.25 if camera_near else 4.1) if main_car.driven else 3.5
	var cam_target:Vector3=target_pos-forward*distance_+Vector3.UP*(lift+pitch*4.0)
	camera.global_position=camera.global_position.lerp(cam_target,clampf(delta*6.2,0,1))
	camera.look_at(target_pos+Vector3.UP*(1.0 if main_car.driven else 1.45),Vector3.UP)
	hud.player_position=target_pos
	hud.camera_yaw=yaw
	hud.speed=main_car.speed_kmh()
