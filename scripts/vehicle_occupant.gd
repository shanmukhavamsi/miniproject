extends Node3D
class_name VehicleOccupant

var state:Dictionary={}
var skeleton:Skeleton3D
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
	var animator:AnimationPlayer=state.get("animator") as AnimationPlayer
	if animator!=null:animator.pause()
	seat_pose(skeleton)

static func seat_pose(rig:Skeleton3D)->void:
	if rig==null:return
	for i in range(rig.get_bone_count()):
		var bone:String=rig.get_bone_name(i)
		var angle:float=0.0
		if bone.ends_with("UpLeg"):angle=-1.35
		elif bone.ends_with("Leg"):angle=1.45
		elif bone.ends_with("ForeArm"):angle=-.62
		elif bone.ends_with("Arm"):angle=-.72
		else:continue
		rig.set_bone_pose_rotation(i,rig.get_bone_pose_rotation(i)*Quaternion(Vector3.RIGHT,angle))

func begin_step_out(target:Vector3)->void:
	exiting=true
	elapsed=0
	start_pos=global_position
	exit_pos=target
	if skeleton!=null:skeleton.reset_bone_poses()
	HighDetail.play_clip(state,"Walk")

func _physics_process(delta:float)->void:
	if not exiting:return
	elapsed+=delta
	var ratio:float=smoothstep(0.0,1.0,clampf(elapsed/1.1,0,1))
	global_position=start_pos.lerp(exit_pos,ratio)
	if ratio>=1.0:
		exiting=false
		walking=true
