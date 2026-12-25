extends CharacterBody3D
class_name FreeRoamPlayer

var walk_speed:float=6.1
var sprint_speed:float=9.5
var gravity:float=19.6
var jump_velocity:float=7.4
var animation_time:float=0.0
var is_driving:bool=false
var model:Node3D
var rig:Dictionary

func _ready() -> void:
	name="PlayableCharacter"
	var shape:=CollisionShape3D.new()
	var capsule:=CapsuleShape3D.new()
	capsule.radius=.36
	capsule.height=2.1
	shape.position=Vector3(0,1.09,0)
	shape.shape=capsule
	add_child(shape)
	model=Node3D.new()
	model.name="CharacterRig"
	add_child(model)
	rig=CityArt.build_character(model,CityArt.material(Color("e4d4b3"),.85),CityArt.material(Color("d1a27e")),CityArt.material(Color("394955")),CityArt.material(Color("f6f7f0")),CityArt.material(Color("563f31")))
	CityArt.mesh_box(model,Vector3(0,1.72,-.18),Vector3(.37,.15,.09),CityArt.material(Color("587464")))
	CityArt.mesh_box(model,Vector3(0,1.06,-.197),Vector3(.4,.13,.04),CityArt.material(Color("352d2c")))

func tick_motion(delta:float, walk_input:Vector2, camera_yaw:float, sprint:bool, jump:bool) -> void:
	if is_driving:
		velocity=Vector3.ZERO
		return
	var forward:=Vector3(sin(camera_yaw),0,-cos(camera_yaw))
	var right:=Vector3(cos(camera_yaw),0,sin(camera_yaw))
	var dir:=forward * -walk_input.y + right * walk_input.x
	if dir.length()>1.0:dir=dir.normalized()
	var speed:float=sprint_speed if sprint else walk_speed
	velocity.x=move_toward(velocity.x,dir.x*speed,delta*33)
	velocity.z=move_toward(velocity.z,dir.z*speed,delta*33)
	if is_on_floor():
		velocity.y=jump_velocity if jump else -.5
	else:
		velocity.y-=gravity*delta
	move_and_slide()
	if dir.length()>.12:
		model.rotation.y=lerp_angle(model.rotation.y,atan2(-dir.x,-dir.z),minf(1,delta*11))
		animation_time+=delta*(13.0 if sprint else 9.0)
		var sway:float=sin(animation_time)*(.52 if sprint else .38)
		rig["left_leg"].rotation.x=sway
		rig["right_leg"].rotation.x=-sway
		rig["left_arm"].rotation.x=-sway*.8
		rig["right_arm"].rotation.x=sway*.8
		model.position.y=absf(sin(animation_time))*.037
	else:
		for key in ["left_leg","right_leg","left_arm","right_arm"]:
			rig[key].rotation.x=lerpf(rig[key].rotation.x,0,delta*10)
		model.position.y=lerpf(model.position.y,0,delta*10)

func enter_vehicle()->void:
	is_driving=true
	visible=false
	set_collision_layer_value(1,false)
	set_collision_mask_value(1,false)

func leave_vehicle(pos:Vector3)->void:
	global_position=pos
	is_driving=false
	visible=true
	set_collision_layer_value(1,true)
	set_collision_mask_value(1,true)
	velocity=Vector3.ZERO
