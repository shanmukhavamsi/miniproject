extends Node3D
class_name VehicleOccupant

var state:Dictionary={}
var skeleton:Skeleton3D
var vehicle:CityVehicle
var exiting:bool=false
var elapsed:float=0.0
var start_pos:Vector3
var exit_pos:Vector3
var walking:bool=false

func _ready()->void:
	name="VisibleVehicleDriver"
	state=HighDetail.add_character(self,HighDetail.MAN)
	var visual:Node3D=state.get("visual") as Node3D
	var skeletons:Array[Node]=visual.find_children("*","Skeleton3D",true,false)
	if not skeletons.is_empty():skeleton=skeletons[0] as Skeleton3D
	HighDetail.play_clip(state,"Idle")

func sit_in(car:CityVehicle)->void:
	vehicle=car
	global_position=car.driver_seated_root()
	global_basis=car.body.global_basis
	var animator:AnimationPlayer=state.get("animator") as AnimationPlayer
	if animator!=null:animator.pause()
	seat_pose(skeleton,state.get("visual") as Node3D,car)

# Solve the actual imported rig, not Euler offsets about the arm's own axis.
# The source T-pose arms are lateral; a world target and two-bone solution
# produce elbow and knee bends with hands/boots at actual vehicle landmarks.
static func bone_point(rig:Skeleton3D,bone:String)->Vector3:
	var idx:int=rig.find_bone(bone)
	if idx<0:return rig.global_position
	return rig.to_global(rig.get_bone_global_pose(idx).origin)

static func _orient(rig:Skeleton3D,i:int,child:int,target:Vector3)->void:
	var pose:Transform3D=rig.get_bone_global_pose(i)
	var from:Vector3=rig.get_bone_global_pose(child).origin-pose.origin
	var to:Vector3=target-pose.origin
	if from.length_squared()<.000001 or to.length_squared()<.000001:return
	var turn:=Quaternion(from.normalized(),to.normalized())
	var global_rot:Basis=Basis(turn)*pose.basis.orthonormalized()
	var parent_idx:int=rig.get_bone_parent(i)
	var parent_rot:Basis=Basis.IDENTITY
	if parent_idx>=0:parent_rot=rig.get_bone_global_pose(parent_idx).basis.orthonormalized()
	rig.set_bone_pose_rotation(i,(parent_rot.inverse()*global_rot).get_rotation_quaternion())
	rig.force_update_all_bone_transforms()

static func _chain(rig:Skeleton3D,a_name:String,b_name:String,c_name:String,target_world:Vector3,hint_world:Vector3)->void:
	var a:int=rig.find_bone(a_name)
	var b:int=rig.find_bone(b_name)
	var c:int=rig.find_bone(c_name)
	if min(a,min(b,c))<0:return
	var p:Vector3=rig.get_bone_global_pose(a).origin
	var q:Vector3=rig.get_bone_global_pose(b).origin
	var r:Vector3=rig.get_bone_global_pose(c).origin
	var l1:float=p.distance_to(q)
	var l2:float=q.distance_to(r)
	var target:Vector3=rig.to_local(target_world)
	var line:Vector3=target-p
	if line.length_squared()<.00001:return
	var direction:Vector3=line.normalized()
	var reach:float=clampf(line.length(),absf(l1-l2)+.001,l1+l2-.003)
	var hint:Vector3=rig.global_basis.inverse()*hint_world
	var bend:Vector3=hint-direction*hint.dot(direction)
	if bend.length_squared()<.00001:bend=direction.cross(Vector3.UP)
	if bend.length_squared()<.00001:bend=direction.cross(Vector3.RIGHT)
	bend=bend.normalized()
	var along:float=(l1*l1-l2*l2+reach*reach)/(2.0*reach)
	var height:float=sqrt(maxf(0.0,l1*l1-along*along))
	var joint:Vector3=p+direction*along+bend*height
	_orient(rig,a,b,joint)
	_orient(rig,b,c,p+direction*reach)

static func _aim_end(rig:Skeleton3D,bone:String,tip:String,direction_world:Vector3)->void:
	var i:int=rig.find_bone(bone)
	var j:int=rig.find_bone(tip)
	if i<0 or j<0:return
	var p:Vector3=rig.get_bone_global_pose(i).origin
	_orient(rig,i,j,p+(rig.global_basis.inverse()*direction_world).normalized())

static func seat_pose(rig:Skeleton3D,mesh_root:Node3D,car:CityVehicle)->void:
	if rig==null or mesh_root==null or car==null:return
	# Stop the standing clip before resetting; repeated calls are deterministic.
	mesh_root.position=Vector3.ZERO
	mesh_root.scale=Vector3.ONE*car.driver_body_scale()
	rig.reset_bone_poses()
	rig.force_update_all_bone_transforms()
	var hip:Vector3=bone_point(rig,"Hips")
	mesh_root.global_position+=car.driver_seat_pos()-hip
	var spine:int=rig.find_bone("Spine")
	var neck:int=rig.find_bone("Neck")
	var lean:float=car.driver_torso_lean()
	if spine>=0:rig.set_bone_pose_rotation(spine,Quaternion(Vector3.RIGHT,lean))
	if neck>=0:rig.set_bone_pose_rotation(neck,Quaternion(Vector3.RIGHT,-lean*.80))
	rig.force_update_all_bone_transforms()
	var forward:Vector3=-car.body.global_basis.z.normalized()
	var right:Vector3=car.body.global_basis.x.normalized()
	var up:Vector3=car.body.global_basis.y.normalized()
	for side:String in ["Left","Right"]:
		var sign_:float=-1.0 if side=="Left" else 1.0
		_chain(rig,side+"Arm",side+"ForeArm",side+"Hand",car.driver_wrist_target(sign_),-up*.8+right*sign_*.40)
		_aim_end(rig,side+"Hand",side+"HandMiddle1",forward-up*.12)
		for finger:String in ["Index","Middle","Ring","Pinky"]:
			for joint:int in range(1,4):
				var idx:int=rig.find_bone(side+"Hand"+finger+str(joint))
				if idx>=0:rig.set_bone_pose_rotation(idx,Quaternion(Vector3.BACK,sign_*.72))
		_chain(rig,side+"UpLeg",side+"Leg",side+"Foot",car.driver_ankle_target(sign_),forward+right*sign_*(.70 if car.is_bike() else .10))
		_aim_end(rig,side+"Foot",side+"ToeBase",forward-up*.25)
	rig.force_update_all_bone_transforms()

static func reset_seat_pose(rig:Skeleton3D,mesh_root:Node3D)->void:
	if mesh_root!=null:
		mesh_root.position=Vector3.ZERO
		mesh_root.scale=Vector3.ONE
	if rig!=null:
		rig.reset_bone_poses()
		rig.force_update_all_bone_transforms()

func begin_step_out(target:Vector3)->void:
	exiting=true
	vehicle=null
	elapsed=0
	start_pos=global_position
	exit_pos=target
	global_rotation=Vector3(0,global_rotation.y,0)

func _physics_process(delta:float)->void:
	if not exiting:
		if is_instance_valid(vehicle):
			global_position=vehicle.driver_seated_root()
			global_basis=vehicle.body.global_basis
		return
	elapsed+=delta
	var ratio:float=smoothstep(0.0,1.0,clampf(elapsed/1.1,0,1))
	global_position=start_pos.lerp(exit_pos+Vector3.UP*.91,ratio)
	if ratio>=1.0:
		global_position=exit_pos
		reset_seat_pose(skeleton,state.get("visual") as Node3D)
		state["last_clip"]=""
		HighDetail.play_clip(state,"Walk")
		exiting=false
		walking=true
