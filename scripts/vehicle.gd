extends Node3D
class_name CityVehicle

const MODEL_PATH:String="res://assets/green_sedan.glb"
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
	name="PlayableDetailedSedan"
	body=Node3D.new()
	body.name="CarBodyPivot"
	add_child(body)
	var scene:PackedScene=load(MODEL_PATH) as PackedScene
	if scene!=null:
		var car_model:Node3D=scene.instantiate() as Node3D
		car_model.name="PBR_Detailed_Green_Sedan"
		car_model.scale=Vector3.ONE*2.42
		car_model.position=Vector3(0,.67,0)
		body.add_child(car_model)
	else:
		CityArt.make_car(body,CityArt.material(Color("23554e"),.14,.56),CityArt.material(Color("243d4c"),.08,.33),CityArt.material(Color("13191b")),CityArt.material(Color("abb9bd"),.21,.66),CityArt.material(Color("fff4d0"),.15,0,true))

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
