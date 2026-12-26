extends CharacterBody3D
class_name FreeRoamPlayer

signal attack_impact(kind:String)

var walk_speed:float=5.1
var sprint_speed:float=8.5
var gravity:float=19.6
var jump_velocity:float=7.2
var is_driving:bool=false
var is_transitioning:bool=false
var model:Node3D
var character_state:Dictionary={}
var last_motion:String="Idle"
var skeleton:Skeleton3D
var attack_kind:String=""
var attack_elapsed:float=0.0
var attack_length:float=0.0
var impact_sent:bool=false

func _ready()->void:
	name="PlayableCharacter"
	add_to_group("player")
	floor_snap_length=.40
	set_collision_mask_value(2,true)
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
	character_state=HighDetail.add_character(model,HighDetail.HERO)
	HighDetail.play_clip(character_state,"Idle")
	var visual:Node3D=character_state["visual"] as Node3D
	var skeletons:Array[Node]=visual.find_children("*","Skeleton3D",true,false)
	if not skeletons.is_empty():
		skeleton=skeletons[0] as Skeleton3D
	else:
		push_error("Imported rigged player requires Skeleton3D")

func _play_motion(name_:String)->void:
	if name_==last_motion:return
	HighDetail.play_clip(character_state,name_,.16)
	last_motion=name_

func tick_motion(delta:float,walk_input:Vector2,camera_yaw:float,sprint:bool,jump:bool)->void:
	if is_driving or is_transitioning:return
	var forward:=HighDetail.forward_for_yaw(camera_yaw)
	var right:=HighDetail.right_for_yaw(camera_yaw)
	var dir:Vector3=forward*-walk_input.y+right*walk_input.x
	if dir.length()>1.0:dir=dir.normalized()
	var speed:float=sprint_speed if sprint else walk_speed
	if attack_kind!="":speed*=.30
	velocity.x=move_toward(velocity.x,dir.x*speed,delta*32)
	velocity.z=move_toward(velocity.z,dir.z*speed,delta*32)
	if is_on_floor():
		velocity.y=jump_velocity if jump and attack_kind=="" else -.5
	else:
		velocity.y-=gravity*delta
	CityArt.step_onto_terrain(self,Vector3(velocity.x,0,velocity.z)*delta,.35)
	move_and_slide()
	if attack_kind!="":
		return
	if dir.length()>.12:
		model.rotation.y=lerp_angle(model.rotation.y,atan2(-dir.x,-dir.z),clampf(delta*10,0,1))
		_play_motion("Run" if sprint else "Walk")
	else:
		_play_motion("Idle")

func start_attack(kind:String)->bool:
	if is_driving or is_transitioning or attack_kind!="" or not visible:
		return false
	if kind!="punch" and kind!="kick":
		return false
	attack_kind=kind
	attack_elapsed=0.0
	attack_length=.48 if kind=="punch" else .67
	impact_sent=false
	velocity.x=0
	velocity.z=0
	_play_motion("Idle")
	return true

func _process(delta:float)->void:
	if attack_kind=="":return
	attack_elapsed+=delta
	var ratio:float=clampf(attack_elapsed/attack_length,0,1)
	if not impact_sent and ratio>=.42:
		impact_sent=true
		attack_impact.emit(attack_kind)
	var amplitude:float=sin(ratio*PI)
	if skeleton!=null:
		if attack_kind=="punch":
			_pose_bone("RightArm",Vector3.RIGHT,-1.65*amplitude)
			_pose_bone("RightForeArm",Vector3.RIGHT,-.94*amplitude)
			_pose_bone("Spine2",Vector3.UP,.34*amplitude)
		else:
			_pose_bone("RightUpLeg",Vector3.RIGHT,-1.38*amplitude)
			_pose_bone("RightLeg",Vector3.RIGHT,.85*amplitude)
			_pose_bone("Spine1",Vector3.RIGHT,.17*amplitude)
	if ratio>=1.0:
		attack_kind=""
		_play_motion("Idle")

func _pose_bone(bone_name:String,axis:Vector3,angle:float)->void:
	if skeleton==null:return
	var bone_idx:int=skeleton.find_bone(bone_name)
	if bone_idx<0:return
	# AnimationPlayer restores imported skeleton pose every frame, then this
	# limited procedural action overlays the existing approved skin/rig.
	var base_pose:Quaternion=skeleton.get_bone_pose_rotation(bone_idx)
	skeleton.set_bone_pose_rotation(bone_idx,base_pose*Quaternion(axis,angle))

func aim_reach()->void:
	_play_motion("Wave")

func transition_walk()->void:
	_play_motion("Walk")

func transition_idle()->void:
	_play_motion("Idle")

func step_to(target:Vector3,delta:float,speed:float)->bool:
	var diff:Vector3=target-global_position
	diff.y=0.0
	if diff.length()<.26:
		velocity=Vector3.ZERO
		return true
	var dir:Vector3=diff.normalized()
	model.rotation.y=lerp_angle(model.rotation.y,atan2(-dir.x,-dir.z),clampf(delta*8,0,1))
	velocity.x=dir.x*minf(speed,diff.length()/maxf(delta,.016))
	velocity.z=dir.z*minf(speed,diff.length()/maxf(delta,.016))
	velocity.y=-.3 if is_on_floor() else velocity.y-gravity*delta
	CityArt.step_onto_terrain(self,Vector3(velocity.x,0,velocity.z)*delta,.35)
	move_and_slide()
	return false

func set_transition_no_collision(enabled:bool)->void:
	is_transitioning=enabled
	set_collision_layer_value(1,not enabled)
	set_collision_mask_value(1,not enabled)
	set_collision_mask_value(2,not enabled)
	velocity=Vector3.ZERO

func enter_vehicle(car:CityVehicle)->void:
	is_driving=true
	is_transitioning=false
	visible=true
	transition_idle()
	var animator:AnimationPlayer=character_state.get("animator") as AnimationPlayer
	if animator!=null:animator.pause()
	global_position=car.driver_seated_root()
	model.global_basis=car.body.global_basis
	VehicleOccupant.seat_pose(skeleton,character_state.get("visual") as Node3D,car)
	set_collision_layer_value(1,false)
	set_collision_mask_value(1,false)
	set_collision_mask_value(2,false)
	velocity=Vector3.ZERO

func emerge_from_vehicle(position_:Vector3)->void:
	global_position=position_
	is_driving=false
	is_transitioning=true
	visible=true
	set_collision_layer_value(1,false)
	set_collision_mask_value(1,false)
	set_collision_mask_value(2,false)
	velocity=Vector3.ZERO
	model.global_rotation=Vector3(0,model.global_rotation.y,0)
	VehicleOccupant.reset_seat_pose(skeleton,character_state.get("visual") as Node3D)
	last_motion=""
	character_state["last_clip"]=""
	transition_walk()

func finish_exit()->void:
	CityArt.clear_terrain_overlap(self)
	is_driving=false
	is_transitioning=false
	visible=true
	set_collision_layer_value(1,true)
	set_collision_mask_value(1,true)
	set_collision_mask_value(2,true)
	velocity=Vector3.ZERO
	_play_motion("Idle")

func leave_vehicle(pos:Vector3)->void:
	emerge_from_vehicle(pos)
	finish_exit()
