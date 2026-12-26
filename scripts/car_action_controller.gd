extends Node
class_name CarActionController

signal entered_car
signal exited_car
signal action_refused(reason:String)

# Animation timeline for physical walk -> reach -> actual door hinge open ->
# visible movement into seat -> hinge close, and reverse when exiting.
# These stages use approved skinned character + rigged original PBR car door.

var player:FreeRoamPlayer
var car:CityVehicle
var mode:String=""
var phase:String=""
var phase_clock:float=0.0
var phase_start:Vector3=Vector3.ZERO

func setup(character:FreeRoamPlayer,vehicle:CityVehicle)->void:
	player=character
	car=vehicle

func busy()->bool:
	return mode!=""

func begin_enter()->bool:
	if busy() or player.is_driving:
		return false
	if player.global_position.distance_to(car.driver_door_stand())>7.25:
		action_refused.emit("MOVE CLOSER TO DRIVER DOOR")
		return false
	if not car.reserve_boarding():return false
	mode="enter"
	phase="wait_stop"
	phase_clock=0.0
	player.is_transitioning=true
	player.transition_idle()
	return true

func begin_exit()->bool:
	if busy() or not player.is_driving:
		return false
	if not car.is_car_stopped():
		action_refused.emit("STOP THE CAR BEFORE EXITING")
		return false
	if not car.exit_position_is_clear():
		action_refused.emit("THE DRIVER DOOR IS BLOCKED")
		return false
	mode="exit"
	phase="open"
	phase_clock=0.0
	car.driven=false
	car.set_driver_door_open(true)
	return true

func _enter_phase(next:String)->void:
	phase=next
	phase_clock=0.0

func _physics_process(delta:float)->void:
	if mode=="" or player==null or car==null:
		return
	phase_clock+=delta
	if mode=="enter":
		_process_enter(delta)
	else:
		_process_exit(delta)

func _cancel_enter(reason:String)->void:
	player.is_transitioning=false
	player.transition_idle()
	car.set_driver_door_open(false)
	car.cancel_boarding()
	mode=""
	phase=""
	action_refused.emit(reason)

func _begin_seating()->void:
	phase_start=player.global_position
	player.set_transition_no_collision(true)
	player.transition_walk()
	_enter_phase("seat")

func _process_enter(delta:float)->void:
	match phase:
		"wait_stop":
			if car.is_car_stopped():
				player.transition_walk()
				_enter_phase("approach")
			elif phase_clock>4.0:_cancel_enter("VEHICLE DID NOT STOP")
		"approach":
			if player.step_to(car.driver_door_stand(),delta,4.2):
				player.aim_reach()
				_enter_phase("reach")
			elif phase_clock>5.0:
				_cancel_enter("THE ROUTE TO THE DRIVER DOOR IS BLOCKED")
		"reach":
			if phase_clock>=.28:
				car.set_driver_door_open(true)
				_enter_phase("open")
		"open":
			if car.is_door_open() and phase_clock>=1.05:
				if car.has_npc_driver():
					if car.request_npc_exit():_enter_phase("driver_out")
					else:_cancel_enter("DRIVER EXIT BLOCKED")
				else:_begin_seating()
			elif phase_clock>4.0:_cancel_enter("VEHICLE DOOR DID NOT OPEN")
		"driver_out":
			if car.npc_exit_complete():_begin_seating()
		"seat":
			var t:float=smoothstep(0.0,1.0,clampf(phase_clock/.95,0,1))
			player.global_position=phase_start.lerp(car.driver_seated_root(),t)
			if t>=1.0:
				player.model.global_rotation.y=car.global_rotation.y
				player.enter_vehicle(car)
				car.set_driver_door_open(false)
				_enter_phase("close")
		"close":
			if car.is_door_closed():
				car.finish_boarding()
				mode=""
				phase=""
				entered_car.emit()

func _process_exit(delta:float)->void:
	match phase:
		"open":
			if car.is_door_open() and phase_clock>=1.05:
				phase_start=player.global_position
				_enter_phase("out")
		"out":
			var t:float=smoothstep(0,1,clampf(phase_clock/.93,0,1))
			player.global_position=phase_start.lerp(car.driver_exit_pos()+Vector3.UP*.91,t)
			if t>=1:
				player.emerge_from_vehicle(car.driver_exit_pos())
				player.finish_exit()
				car.set_driver_door_open(false)
				_enter_phase("close")
		"close":
			if car.is_door_closed():
				mode=""
				phase=""
				exited_car.emit()
