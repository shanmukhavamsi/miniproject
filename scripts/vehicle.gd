extends Node3D
class_name CityVehicle

var speed:float=0.0
var max_speed:float=27.5
var reverse_speed:float=-9.0
var acceleration:float=14.0
var deceleration:float=22.0
var steering:float=1.34
var driven:bool=false
var body:Node3D
var body_roll:float=0.0
var wheel_rig:Dictionary={}

func _ready()->void:
	name="DetailedDrivableGreenSedan"
	body=Node3D.new()
	body.name="VehicleVisual"
	add_child(body)
	var visual:Node3D=HighDetail.add_car(body,HighDetail.GREEN)
	wheel_rig=HighDetail.car_wheel_nodes(visual)

func tick_drive(delta:float,direction:Vector2,brake:bool)->void:
	if not driven:
		speed=move_toward(speed,0,delta*6.5)
		HighDetail.animate_wheels(wheel_rig,speed*delta,0.0,delta)
		return
	var throttle:float=-direction.y
	var steer:float=direction.x
	if throttle>.08:
		speed=move_toward(speed,max_speed*throttle,acceleration*delta)
	elif throttle<-.08:
		speed=move_toward(speed,reverse_speed*-throttle,deceleration*delta)
	else:
		speed=move_toward(speed,0,delta*4.6)
	if brake:
		speed=move_toward(speed,0,delta*27.0)
	if absf(speed)>.2:
		rotation.y-=steer*steering*delta*clampf(absf(speed)/13.0,.2,1.0)*signf(speed)
	var forward:Vector3=-global_transform.basis.z
	var next:Vector3=global_position+forward*speed*delta
	if absf(next.x)<190 and absf(next.z)<190:
		global_position=next
	else:
		speed=0
	body_roll=lerpf(body_roll,-steer*clampf(absf(speed)/40,0,.055),delta*5)
	body.rotation.z=body_roll
	HighDetail.animate_wheels(wheel_rig,speed*delta,steer,delta)

func speed_kmh()->int:
	return int(absf(speed)*3.6)
