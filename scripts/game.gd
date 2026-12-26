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
var driving_radio:DrivingRadio
var day_night:CityDayNight
var living_world:CityLivingWorld
var pedestrians:Array[CityPedestrian]=[]
var crowd_lod_elapsed:float=0.0
const CROWD_ACTIVE_RADIUS:float=142.0
const CROWD_ACTIVE_CAP:int=32
# Keep the full original detail and 63 identities. Only resident/rendered
# assets near the player consume RAM. Headless QA can exercise the same path.
var mobile_streaming:bool=false
var desktop_mode:bool=false
var startup_complete:bool=false
var stream_elapsed:float=0
var pending_stream:Dictionary={}
var pending_path:String=""
var load_screen:CanvasLayer
var load_label:Label
const VEHICLE_LOAD_RADIUS:float=120.0
const VEHICLE_RELEASE_RADIUS:float=145.0
const DRIVER_LOAD_RADIUS:float=48.0
const DRIVER_RELEASE_RADIUS:float=63.0
const MOBILE_CROWD_RADIUS:float=108.0


func _ready() -> void:
	desktop_mode=OS.has_feature("windows") or "--desktop-qa" in OS.get_cmdline_user_args()
	mobile_streaming=OS.has_feature("android") or "--mobile-qa" in OS.get_cmdline_user_args() or desktop_mode
	if mobile_streaming:
		HighDetail.seed_mobile_metrics()
		Engine.max_fps=60
		# Landscape is already specified in the Android manifest; apply it
		# here too for activity resume. Existing 720p+ full-detail viewport.
		if OS.has_feature("android"):DisplayServer.screen_set_orientation(DisplayServer.SCREEN_LANDSCAPE)
		process_mode=Node.PROCESS_MODE_DISABLED
		_make_loading_screen()
		await get_tree().process_frame
		await get_tree().process_frame
	_add_environment()
	city=CoastCity.new()
	city.name="World"
	city.mobile_batching=mobile_streaming
	city.desktop_batching=desktop_mode
	add_child(city)
	if mobile_streaming:
		load_label.text="PREPARING THE CITY"
		await get_tree().process_frame
	player=FreeRoamPlayer.new()
	player.position=city.player_spawn
	add_child(player)
	if mobile_streaming:
		load_label.text="PREPARING YOUR CHARACTER"
		await get_tree().process_frame
	main_car=CityVehicle.new()
	main_car.configure_vehicle("green_sedan","original")
	main_car.stream_mobile=mobile_streaming
	main_car.position=city.car_spawn
	main_car.rotation.y=-PI*.5
	add_child(main_car)
	fleet.append(main_car)
	if mobile_streaming:
		main_car.ensure_visual()
		load_label.text="PREPARING TRAFFIC"
		await get_tree().process_frame
	_spawn_approved_vehicle_fleet()
	_spawn_people_and_traffic()
	_update_crowd_lod(player.global_position)
	day_night.refresh_targets()
	living_world=CityLivingWorld.new()
	add_child(living_world)
	var routes:Array=[
		PackedVector3Array([Vector3(221,-.4,-158),Vector3(251,-.4,-118),Vector3(265,-.4,115),Vector3(230,-.4,165)]),
		PackedVector3Array([Vector3(-110,-.4,350),Vector3(195,-.4,350),Vector3(205,-.4,380),Vector3(-110,-.4,380)])
	]
	living_world.configure(routes,Vector3(-235,105,0))
	camera=Camera3D.new()
	camera.fov=69.0
	camera.near=.09
	camera.far=1100.0
	camera.current=true
	add_child(camera)
	var overlay:=CanvasLayer.new()
	overlay.layer=3
	add_child(overlay)
	hud=CityHUD.new()
	hud.desktop_mode=desktop_mode
	overlay.add_child(hud)
	hud.map_land=city.map_land_rects
	hud.map_roads=city.map_roads
	hud.map_parks=city.map_parks
	hud.map_beaches=city.map_beaches
	driving_radio=DrivingRadio.new()
	driving_radio.name="DrivingRadio"
	driving_radio.defer_startup=mobile_streaming
	add_child(driving_radio)
	hud.radio_import_requested.connect(driving_radio.request_import)
	hud.radio_original_requested.connect(driving_radio.select_default)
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
	startup_complete=true
	if mobile_streaming:
		# No wait for an entire city's high resolution textures. Bring the
		# closest two parked vehicles/people in before revealing gameplay.
		load_label.text="ENTERING COASTLINE CITY"
		_update_crowd_lod(player.global_position)
		for i:int in range(6):
			_stream_mobile(player.global_position,true)
			await get_tree().process_frame
		load_screen.queue_free()
		process_mode=Node.PROCESS_MODE_INHERIT

func _make_loading_screen()->void:
	load_screen=CanvasLayer.new()
	load_screen.layer=100
	load_screen.process_mode=Node.PROCESS_MODE_ALWAYS
	add_child(load_screen)
	var backdrop:=ColorRect.new()
	backdrop.color=Color("102635")
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	load_screen.add_child(backdrop)
	var center:=CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.add_child(center)
	var lines:=VBoxContainer.new()
	lines.add_theme_constant_override("separation",32)
	center.add_child(lines)
	var title:=Label.new()
	title.text="COASTLINE CITY HD"
	title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size",48)
	lines.add_child(title)
	load_label=Label.new()
	load_label.text="LOADING HIGH-DETAIL WORLD"
	load_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	load_label.add_theme_font_size_override("font_size",22)
	lines.add_child(load_label)

func _process(delta:float)->void:
	if not mobile_streaming or not startup_complete:return
	if hud.paused:return
	stream_elapsed+=delta
	if stream_elapsed<(.125 if desktop_mode else .10):return
	stream_elapsed=0.0
	var focus:Vector3=main_car.global_position if player.is_driving else player.global_position
	_stream_mobile(focus)

func _mobile_actor_relevant(pos:Vector3,focus:Vector3,near_distance:float,resident:bool)->bool:
	# Keep all nearby actors, plus a broad camera cone covering the screen
	# and a generous preload margin. Drop only distant off-camera visuals,
	# never remove actor identities, traffic physics or source detail.
	if pos.distance_to(focus)<near_distance or not is_instance_valid(camera):return true
	var heading:Vector3=-camera.global_basis.z
	heading.y=0
	var toward:Vector3=pos-focus
	toward.y=0
	if toward.length_squared()<.01 or heading.length_squared()<.01:return true
	return heading.normalized().dot(toward.normalized())>(-.32 if resident else -.12)

func _stream_mobile(focus:Vector3,synchronous:bool=false)->void:
	# Evict only entities outside their hysteresis radius. Preserve exact
	# meshes, materials, animations and colors. No permanent removal.
	var jobs:Array[Dictionary]=[]
	for car:CityVehicle in fleet:
		if not is_instance_valid(car):continue
		var d:float=car.global_position.distance_to(focus)
		var protected:bool=car.driven or car.boarding_reserved or (car_actions!=null and car_actions.busy() and car==main_car)
		var resident:bool=is_instance_valid(car.visual)
		if (d>VEHICLE_RELEASE_RADIUS or (not desktop_mode and not _mobile_actor_relevant(car.global_position,focus,60.0,resident))) and not protected:
			car.release_visual()
			continue
		if car.has_npc_driver() and d>DRIVER_RELEASE_RADIUS and not protected:
			car.npc_driver.set_mobile_visible(false)
		if not is_instance_valid(car.visual):
			if (d<VEHICLE_LOAD_RADIUS and _mobile_actor_relevant(car.global_position,focus,60.0,false)) or protected:jobs.append({"kind":"car","actor":car,"distance":d*.82})
		elif car.has_npc_driver() and car.npc_driver.state.is_empty() and (d<DRIVER_LOAD_RADIUS or protected):
			jobs.append({"kind":"driver","actor":car,"distance":d+2.0})
	for npc:CityPedestrian in pedestrians:
		if is_instance_valid(npc) and npc.lod_wanted and not npc.lod_active:
			jobs.append({"kind":"person","actor":npc,"distance":npc.global_position.distance_to(focus)})
	jobs.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return float(a["distance"])<float(b["distance"]))
	# No all-model allocation burst on a phone. One full actor per slice.
	if not pending_stream.is_empty():
		var status:int=ResourceLoader.load_threaded_get_status(pending_path)
		if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS:return
		if status==ResourceLoader.THREAD_LOAD_LOADED:
			# Hold the loaded resource through instantiation; the usual load()
			# reuses it. A stale job is discarded after player relocation.
			var loaded:Resource=ResourceLoader.load_threaded_get(pending_path)
			if loaded!=null:
				for wanted:Dictionary in jobs:
					if wanted["actor"]==pending_stream["actor"] and wanted["kind"]==pending_stream["kind"]:
						_perform_stream_job(wanted)
						break
		pending_stream.clear()
		pending_path=""
		return
	if jobs.is_empty():return
	var job:Dictionary=jobs[0]
	if synchronous:
		_perform_stream_job(job)
		return
	var path:String=""
	match str(job["kind"]):
		"car":path=VehicleCatalog.model_path((job["actor"] as CityVehicle).vehicle_key)
		"driver":path=(job["actor"] as CityVehicle).npc_driver.character_asset
		"person":path=(job["actor"] as CityPedestrian).character_asset
	if path.is_empty() or ResourceLoader.has_cached(path):
		_perform_stream_job(job)
		return
	var result:Error=ResourceLoader.load_threaded_request(path,"PackedScene",false)
	if result==OK:
		pending_path=path
		pending_stream=job
	else:
		_perform_stream_job(job)

func _perform_stream_job(job:Dictionary)->void:
	match str(job["kind"]):
		"car":(job["actor"] as CityVehicle).ensure_visual()
		"driver":(job["actor"] as CityVehicle).npc_driver.set_mobile_visible(true)
		"person":(job["actor"] as CityPedestrian).set_crowd_lod(true)


func _exit_tree()->void:
	# Drain outstanding one-at-a-time resource request at orderly shutdown,
	# rather than abandoning a loader reference.
	if not pending_stream.is_empty() and not pending_path.is_empty():
		var status:int=ResourceLoader.load_threaded_get_status(pending_path)
		if status in [ResourceLoader.THREAD_LOAD_IN_PROGRESS,ResourceLoader.THREAD_LOAD_LOADED]:
			ResourceLoader.load_threaded_get(pending_path)
		pending_stream.clear()
		pending_path=""

func _add_environment() -> void:
	day_night=CityDayNight.new()
	add_child(day_night)


func _spawn_people_and_traffic() -> void:
	var routes:Array=city.pedestrian_routes
	# Three distinct lanes/phases per curated sidewalk route: 63 real walkers
	# for the 21-route map. Every NPC is a user-approved Mint character.
	for i in range(routes.size()):
		var route:PackedVector3Array=routes[i]
		if route.size()<2:continue
		for lane in range(3):
			var npc:=CityPedestrian.new()
			var index:int=NPCatalog.index_for_route(i,lane)
			npc.npc_index=index
			npc.stream_mobile=mobile_streaming
			npc.lod_active=not mobile_streaming
			npc.character_asset=NPCatalog.path_for_index(index)
			if index==13 and i>=14 and i<19:
				npc.walk_clip="Run"
				npc.walk_speed_multiplier=1.45
			npc.configure_route(route,[.14,.48,.78][lane],lane==1,[-.63,0.0,.63][lane])
			add_child(npc)
			pedestrians.append(npc)
	if routes.is_empty():
		for i in range(NPCatalog.KEYS.size()):
			var npc:=CityPedestrian.new()
			npc.npc_index=i
			npc.stream_mobile=mobile_streaming
			npc.lod_active=not mobile_streaming
			npc.character_asset=NPCatalog.path_for_index(i)
			npc.position=Vector3(-26.0+float(i%5)*1.3,.22,-22.0-float(i/5)*3.0)
			add_child(npc)
			pedestrians.append(npc)
	# Every approved model occurs in real moving traffic. Checkerboard loops
	# keep turning routes separated and provide two groups of equally spaced
	# vehicles on each loop, rather than rows of stationary showroom cars.
	var specs:Array[Dictionary]=VehicleCatalog.all_specs()
	var loop_centers:Array[Vector3]=city.traffic_loop_centers
	if loop_centers.is_empty():
		for row in range(-2,2):
			for col in range(-2,2):
				if (row+col)%2!=0:continue
				loop_centers.append(Vector3((float(row)+.5)*CoastCity.PITCH,0,(float(col)+.5)*CoastCity.PITCH))
	for i in range(specs.size()):
		var npc_car:=CityTraffic.new()
		npc_car.stream_mobile=mobile_streaming
		npc_car.configure_vehicle(str(specs[i]["key"]),VehicleCatalog.COLOR_KEYS[(i+1)%VehicleCatalog.COLOR_KEYS.size()])
		# Opposite positions per loop; pairing long buses with long buses
		# or slower traffic avoids initially filling the same junction.
		var loop_index:int=i%loop_centers.size()
		var progress:float=12.0+float(loop_index%4)*CityTraffic.QUARTER
		if i>=loop_centers.size():progress+=CityTraffic.LOOP_LENGTH*.5
		npc_car.configure_loop(loop_centers[loop_index],progress)
		add_child(npc_car)
		fleet.append(npc_car)


func _update_crowd_lod(focus:Vector3)->void:
	# Track ejected live drivers too; they join the same crowd budget.
	for node:Node in get_tree().get_nodes_in_group("pedestrians"):
		if node is CityPedestrian and not pedestrians.has(node):
			pedestrians.append(node as CityPedestrian)
	var nearby:Array[Dictionary]=[]
	for npc:CityPedestrian in pedestrians:
		if not is_instance_valid(npc):continue
		var dist2:float=npc.global_position.distance_squared_to(focus)
		var radius:float=MOBILE_CROWD_RADIUS if mobile_streaming else CROWD_ACTIVE_RADIUS
		var limit:float=radius+12.0 if npc.lod_active else radius
		if dist2<limit*limit and (not mobile_streaming or _mobile_actor_relevant(npc.global_position,focus,48.0,npc.lod_active)):
			nearby.append({"npc":npc,"d":dist2})
		else:
			npc.lod_wanted=false
			npc.set_crowd_lod(false)
	nearby.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return float(a["d"])<float(b["d"]))
	for i in range(nearby.size()):
		var npc:=nearby[i]["npc"] as CityPedestrian
		npc.lod_wanted=i<CROWD_ACTIVE_CAP
		if not mobile_streaming or not npc.lod_wanted:npc.set_crowd_lod(npc.lod_wanted)

func _spawn_approved_vehicle_fleet()->void:
	# A few usable vehicles in dedicated painted bays, never on moving lanes.
	var keys:Array[String]=["black_sedan","blue_sport_bike_motorcycle"]
	var sites:Array[Vector3]=[Vector3(-20,.18,-24),Vector3(-20,.18,-32)]
	for i in range(keys.size()):
		var parked:=CityVehicle.new()
		parked.stream_mobile=mobile_streaming
		parked.configure_vehicle(keys[i],VehicleCatalog.COLOR_KEYS[i+1])
		parked.position=sites[i]
		parked.rotation.y=-PI*.5
		add_child(parked)
		fleet.append(parked)


func _closest_approved_vehicle(max_distance:float)->CityVehicle:
	var nearest:CityVehicle=null
	var distance_:float=max_distance
	for vehicle:CityVehicle in fleet:
		if not is_instance_valid(vehicle):continue
		if vehicle.driven or vehicle.boarding_reserved:continue
		if mobile_streaming and not is_instance_valid(vehicle.visual):continue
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
	hud.objective="UP DRIVE | DOWN HOLD REVERSE" if desktop_mode else "GAS TO DRIVE | HOLD BRAKE FOR REVERSE"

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
	if not startup_complete or hud==null or car_actions==null:return
	hud.radio_status=driving_radio.status_text
	var mute_engines:bool=driving_radio.update_mode(main_car.driven,hud.paused)
	for car:CityVehicle in fleet:
		if is_instance_valid(car) and car.engine_audio!=null:car.engine_audio.set_audio_paused(mute_engines)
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

	var movement:Vector2=hud.get_move_vector()
	if main_car.driven:
		main_car.tick_pedal_drive(delta,movement,hud.brake_held)
		hud.reverse_selected=main_car.speed<-.08 or main_car.brake_reverse_ready()
		player.global_position=main_car.driver_seated_root()
		player.visible=true
		player.model.global_basis=main_car.body.global_basis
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
				hud.objective="E — OPEN DOOR AND ENTER" if desktop_mode else "TAP CAR TO OPEN DOOR AND ENTER"
			elif elapsed<22:
				hud.objective="EXPLORE THE CITY • FIND YOUR CAR"

	var target_pos:Vector3=main_car.global_position if main_car.driven else player.global_position
	crowd_lod_elapsed+=delta
	if crowd_lod_elapsed>=.38:
		crowd_lod_elapsed=0.0
		_update_crowd_lod(target_pos)
	day_night.tick(delta,target_pos,main_car if main_car.driven else null)
	hud.local_time_label=day_night.clock_text()
	living_world.tick(delta)
	var forward:Vector3=HighDetail.forward_for_yaw(yaw)
	var distance_:float=(6.1 if camera_near else 9.0) if main_car.driven else 5.8
	var lift:float=(3.25 if camera_near else 4.1) if main_car.driven else 3.5
	var cam_target:Vector3=target_pos-forward*distance_+Vector3.UP*(lift+pitch*4.0)
	var look_target:Vector3=target_pos+Vector3.UP*(1.0 if main_car.driven else 1.45)
	if car_actions.busy() and car_actions.phase not in ["wait_stop","approach"] and not main_car.is_bike() and main_car.driver_door!=null:
		var hinge:Vector3=main_car.driver_door.global_position
		var side:Vector3=-main_car.global_transform.basis.x.normalized()
		var aft:Vector3=main_car.global_transform.basis.z.normalized()
		look_target=hinge+aft*(main_car.vehicle_length()*.13)-Vector3.UP*.15
		cam_target=look_target+side*(5.1 if main_car.kind()=="bus" else 3.8)+aft*2.7+Vector3.UP*1.6
	camera.global_position=camera.global_position.lerp(cam_target,clampf(delta*6.2,0,1))
	camera.look_at(look_target,Vector3.UP)
	hud.player_position=target_pos
	if city.has_method("district_name_at"):
		hud.district_label=city.call("district_name_at",target_pos)
	hud.map_traffic.clear()
	for vehicle:CityVehicle in fleet:
		if is_instance_valid(vehicle) and not vehicle.driven:
			hud.map_traffic.append(vehicle.global_position)

	hud.camera_yaw=yaw
	hud.speed=main_car.speed_kmh()
	hud.vehicle_title=main_car.get_vehicle_name() if player.is_driving else ""
