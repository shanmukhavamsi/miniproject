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
var walk_clip:String="Walk"
var npc_index:int=0
var lod_active:bool=true
var stream_mobile:bool=false
var lod_wanted:bool=true
var capsule_node:CollisionShape3D
var walk_speed_multiplier:float=1.0

func configure_route(points:PackedVector3Array,start_fraction:float=0.0,reverse:bool=false,lane_offset:float=0.0)->void:
	walk_route=points.duplicate()
	if walk_route.size()>1 and absf(lane_offset)>.001:
		var tangent:Vector3=(walk_route[1]-walk_route[0]).normalized()
		var lateral:=Vector3(-tangent.z,0,tangent.x)*lane_offset
		for i in range(walk_route.size()):walk_route[i]+=lateral
	if reverse:walk_route.reverse()
	walk_index=0
	walk_direction=1
	if walk_route.size()>1:
		position=walk_route[0].lerp(walk_route[1],clampf(start_fraction,0.0,.90))
	elif walk_route.size()==1:position=walk_route[0]

func set_crowd_lod(enabled:bool)->void:
	if lod_active==enabled:return
	lod_active=enabled
	if stream_mobile:
		if enabled:_load_visual()
		else:_release_visual()
	if is_instance_valid(model):model.visible=enabled
	var animator:AnimationPlayer=anim_state.get("animator") as AnimationPlayer
	if animator!=null:animator.active=enabled
	if is_instance_valid(capsule_node):capsule_node.set_deferred("disabled",not enabled)
	set_physics_process(enabled)


func _ready()->void:
	name="SolidPedestrian"
	add_to_group("pedestrians")
	rng.seed=int(absf(global_position.x*918+global_position.z*327))+1024
	home=global_position
	speed=rng.randf_range(.91,1.38)*walk_speed_multiplier
	floor_snap_length=.40
	set_collision_mask_value(2,true)
	var shape:=CollisionShape3D.new()
	capsule_node=shape
	shape.position=Vector3(0,.90,0)
	var capsule:=CapsuleShape3D.new()
	capsule.radius=.25
	capsule.height=1.8
	shape.shape=capsule
	add_child(shape)
	character_asset=character_asset if character_asset!="" else NPCatalog.path_for_index(npc_index)
	if lod_active:
		_load_visual()
	else:
		shape.disabled=true
		set_physics_process(false)
	_find_dest()

func _load_visual()->void:
	if is_instance_valid(model):return
	model=Node3D.new()
	model.name="DetailedPedestrian"
	add_child(model)
	anim_state=HighDetail.add_character(model,character_asset)
	_play_locomotion(walk_clip)
	var diff:Vector3=destination-global_position
	if diff.length_squared()>.1:model.rotation.y=atan2(-diff.x,-diff.z)

func _release_visual()->void:
	anim_state.clear()
	if is_instance_valid(model):model.free()
	model=null

func _play_locomotion(clip:String,blend:float=.18)->void:
	HighDetail.play_clip(anim_state,clip,blend)
	var animator:AnimationPlayer=anim_state.get("animator") as AnimationPlayer
	if animator==null:return
	if clip=="Walk":animator.speed_scale=clampf(speed/1.20,.69,1.36)
	elif clip=="Run":animator.speed_scale=clampf(speed/2.40,.55,1.30)
	else:animator.speed_scale=1.0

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
	_play_locomotion("Idle",.08)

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
		if stun_time<=0:_play_locomotion(walk_clip,.15)
		return
	if pause_at_waypoint>0.0:
		pause_at_waypoint-=delta
		velocity.x=0
		velocity.z=0
		move_and_slide()
		if pause_at_waypoint<=0:_play_locomotion(walk_clip,.2)
		return
	var diff:Vector3=destination-global_position
	diff.y=0
	if diff.length()<.65:
		_find_dest()
		if walk_route.size()>1 and rng.randf()<.27:
			pause_at_waypoint=rng.randf_range(.7,2.3)
			_play_locomotion("Idle",.2)
		return
	var towards:Vector3=diff.normalized()
	velocity.x=towards.x*speed
	velocity.z=towards.z*speed
	var old_pos:Vector3=global_position
	CityArt.step_onto_terrain(self,Vector3(velocity.x,0,velocity.z)*delta,.25)
	move_and_slide()
	if (global_position-old_pos).length_squared()<.00001 or is_on_wall():
		stalled+=delta
		if stalled>1.1:
			stalled=0.0
			_find_dest()
	else:
		stalled=0
		model.rotation.y=lerp_angle(model.rotation.y,atan2(-towards.x,-towards.z),clampf(delta*4,0,1))
