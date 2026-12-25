extends Node3D
class_name CityVehicle

var speed:float=0.0
var max_speed:float=29.0
var reverse_speed:float=-9.0
var acceleration:float=16.0
var deceleration:float=22.0
var steering:float=1.45
var driven:bool=false
var body:Node3D
var body_pitch:float=0.0

func _ready()->void:
	name="PlayableSedan"
	var paint:=CityArt.material(Color("23554e"),.14,.56)
	var glass:=CityArt.material(Color("243d4c"),.08,.33)
	var tire:=CityArt.material(Color("13191b"),.95)
	var chrome:=CityArt.material(Color("abb9bd"),.21,.66)
	var light:=CityArt.material(Color("fff4d0"),.15,0,true)
	body=CityArt.make_car(self,paint,glass,tire,chrome,light)
	body.name="VehicleBody"
	CityArt.mesh_box(self,Vector3(0,.93,0),Vector3(2,.07,3.5),CityArt.material(Color("0c2322"),.95))

func tick_drive(delta:float, direction:Vector2, brake:bool)->void:
	if not driven:
		speed=move_toward(speed,0,delta*6.5)
		return
	var throttle:float=-direction.y
	var steer:float=direction.x
	if throttle>.08:
		speed=move_toward(speed,max_speed*throttle,acceleration*delta)
	elif throttle<-.08:
		speed=move_toward(speed,reverse_speed*-throttle,deceleration*delta)
	else:
		speed=move_toward(speed,0,delta*4.6)
	if brake:speed=move_toward(speed,0,delta*27)
	if absf(speed)>.2:
		rotation.y-=steer*steering*delta*clampf(absf(speed)/13,.2,1)*signf(speed)
	var fwd:Vector3=-global_transform.basis.z
	var candidate:Vector3=global_position+fwd*speed*delta
	if absf(candidate.x)<190 and absf(candidate.z)<190:
		global_position=candidate
	else:speed=0
	body_pitch=lerpf(body_pitch,-steer*clampf(absf(speed)/40,0,.065),delta*5)
	body.rotation.z=body_pitch

func speed_kmh()->int:
	return int(absf(speed)*3.6)
