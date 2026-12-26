extends CharacterBody3D
class_name CityPedestrian

# NPCs are now real collision bodies; no ghosting through players or props.
# Combat sends a brief stagger/knockback instead of deleting the NPC.

var rng:=RandomNumberGenerator.new()
var home:Vector3
var speed:float
var model:Node3D
var destination:Vector3
var anim_state:Dictionary={}
var gravity:float=19.6
var stalled:float=0.0
var stun_time:float=0.0
var knockback:Vector3=Vector3.ZERO
var health:int=4
var character_asset:String=""
var walk_route:PackedVector3Array=PackedVector3Array()
var walk_index:int=0
var walk_direction:int=1
var pause_at_waypoint:float=0.0

func configure_route(points:PackedVector3Array)->void:
	walk_route=points.duplicate()
	walk_index=0
	walk_direction=1
	if walk_route.size()>0:position=walk_route[0]


func _ready()->void:
	name="SolidPedestrian"
	add_to_group("pedestrians")
	rng.seed=int(absf(global_position.x*918+global_position.z*327))+1024
	home=global_position
	speed=rng.randf_range(.85,1.43)
	floor_snap_length=.22
	var shape:=CollisionShape3D.new()
	shape.position=Vector3(0,.91,0)
	var capsule:=CapsuleShape3D.new()
	capsule.radius=.31
	capsule.height=1.8
	shape.shape=capsule
	add_child(shape)
	model=Node3D.new()
	model.name="DetailedPedestrian"
	add_child(model)
	var chosen:String=character_asset if character_asset!="" else (HighDetail.RUNNER if rng.randi()%2==0 else HighDetail.MAN)
	anim_state=HighDetail.add_character(model,chosen)
	HighDetail.play_clip(anim_state,"Walk")
	_find_dest()

func _find_dest()->void:
	if walk_route.size()>1:
		if walk_index+walk_direction<0 or walk_index+walk_direction>=walk_route.size():
			walk_direction=-walk_direction
		walk_index+=walk_direction
		destination=walk_route[walk_index]
		return
	var step:float=rng.randf_range(5,16)
	var axis:Vector3=Vector3(1,0,0) if rng.randi()%2==0 else Vector3(0,0,1)
	destination=home+axis*(step if rng.randf()<.5 else -step)

func take_hit(action:String,away:Vector3)->void:
	health=maxi(0,health-(2 if action=="kick" else 1))
	stun_time=.60 if action=="kick" else .36
	knockback=away.normalized()*(4.0 if action=="kick" else 2.5)
	HighDetail.play_clip(anim_state,"Idle",.08)

func _physics_process(delta:float)->void:
	if not is_on_floor():
		velocity.y-=gravity*delta
	else:
		velocity.y=-.2
	if stun_time>0.0:
		stun_time-=delta
		velocity.x=knockback.x
		velocity.z=knockback.z
		knockback=knockback.move_toward(Vector3.ZERO,delta*13)
		move_and_slide()
		return
	if pause_at_waypoint>0.0:
		pause_at_waypoint-=delta
		velocity.x=0
		velocity.z=0
		move_and_slide()
		if pause_at_waypoint<=0:HighDetail.play_clip(anim_state,"Walk",.2)
		return
	var diff:Vector3=destination-global_position
	diff.y=0
	if diff.length()<.65:
		_find_dest()
		if walk_route.size()>1 and rng.randf()<.27:
			pause_at_waypoint=rng.randf_range(.7,2.3)
			HighDetail.play_clip(anim_state,"Idle",.2)
		return
	var towards:Vector3=diff.normalized()
	velocity.x=towards.x*speed
	velocity.z=towards.z*speed
	var old_pos:Vector3=global_position
	move_and_slide()
	if (global_position-old_pos).length_squared()<.00001 or is_on_wall():
		stalled+=delta
		if stalled>1.1:
			stalled=0.0
			_find_dest()
	else:
		stalled=0
		model.rotation.y=lerp_angle(model.rotation.y,atan2(-towards.x,-towards.z),clampf(delta*4,0,1))
