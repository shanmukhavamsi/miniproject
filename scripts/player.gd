extends CharacterBody3D
class_name FreeRoamPlayer

var walk_speed:float=5.1
var sprint_speed:float=8.5
var gravity:float=19.6
var jump_velocity:float=7.2
var is_driving:bool=false
var model:Node3D
var character_state:Dictionary={}
var last_motion:String="Idle"

func _ready() -> void:
	name="PlayableCharacter"
	floor_snap_length=.18
	var shape:=CollisionShape3D.new()
	var capsule:=CapsuleShape3D.new()
	capsule.radius=.35
	capsule.height=1.76
	shape.position=Vector3(0,.88,0)
	shape.shape=capsule
	add_child(shape)
	model=Node3D.new()
	model.name="RealHumanCharacterRoot"
	add_child(model)
	character_state=HighDetail.add_character(model,HighDetail.MAN)
	HighDetail.play_clip(character_state,"Idle")

func tick_motion(delta:float,walk_input:Vector2,camera_yaw:float,sprint:bool,jump:bool)->void:
	if is_driving:
		velocity=Vector3.ZERO
		return
	var forward:=Vector3(sin(camera_yaw),0,-cos(camera_yaw))
	var right:=Vector3(cos(camera_yaw),0,sin(camera_yaw))
	var direction_:Vector3=forward*-walk_input.y+right*walk_input.x
	if direction_.length()>1.0:
		direction_=direction_.normalized()
	var movement_speed:float=sprint_speed if sprint else walk_speed
	velocity.x=move_toward(velocity.x,direction_.x*movement_speed,delta*32)
	velocity.z=move_toward(velocity.z,direction_.z*movement_speed,delta*32)
	if is_on_floor():
		velocity.y=jump_velocity if jump else -.5
	else:
		velocity.y-=gravity*delta
	move_and_slide()
	if direction_.length()>.12:
		model.rotation.y=lerp_angle(model.rotation.y,atan2(-direction_.x,-direction_.z),minf(1,delta*10))
		var state_name:String="Run" if sprint else "Walk"
		if state_name!=last_motion:
			HighDetail.play_clip(character_state,state_name,.20)
			last_motion=state_name
	else:
		if last_motion!="Idle":
			HighDetail.play_clip(character_state,"Idle",.22)
			last_motion="Idle"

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
	last_motion=""
	HighDetail.play_clip(character_state,"Idle")
