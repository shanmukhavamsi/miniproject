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
# NPC asset selected before add_child(). The player/hero keeps its premium
# skeleton and uses the exact existing driver IK branch.
var character_asset:String=""
var fit_ok:bool=false
var stream_mobile:bool=false
static var mint_profiles:Dictionary={}

const MINT_ALIASES:Dictionary={
	"LeftArm":"UpperArm_L","LeftForeArm":"LowerArm_L","LeftHand":"Hand_L",
	"RightArm":"UpperArm_R","RightForeArm":"LowerArm_R","RightHand":"Hand_R",
	"LeftUpLeg":"UpperLeg_L","LeftLeg":"LowerLeg_L","LeftFoot":"Foot_L",
	"RightUpLeg":"UpperLeg_R","RightLeg":"LowerLeg_R","RightFoot":"Foot_R"
}
# Conservative head ceilings measured from the previous exact approved-car
# roof ray audit. The real rendered head/apparent roof is checked in QA.
const HEAD_CEILINGS:Dictionary={
	"green_sedan":1.315,"black_sedan":1.375,"silver_sedan_car":1.320,
	"black_crossover_suv":1.490,"black_suv":1.995,
	"blue_pickup_truck":1.985,"yellow_taxi_cab":1.370
}


func _ready()->void:
	name="VisibleVehicleDriver"
	if character_asset.is_empty():
		character_asset=NPCatalog.driver_path(0)
	if not stream_mobile:_load_visual()

func _load_visual()->void:
	if not state.is_empty():return
	state=HighDetail.add_character(self,character_asset)
	var visual:Node3D=state.get("visual") as Node3D
	var skeletons:Array[Node]=visual.find_children("*","Skeleton3D",true,false)
	if not skeletons.is_empty():skeleton=skeletons[0] as Skeleton3D
	HighDetail.play_clip(state,"Idle")

func sit_in(car:CityVehicle)->bool:
	vehicle=car
	if state.is_empty():return false
	global_position=car.driver_seated_root()
	global_basis=car.body.global_basis
	var animator:AnimationPlayer=state.get("animator") as AnimationPlayer
	if animator!=null:animator.pause()
	fit_ok=seat_pose(skeleton,state.get("visual") as Node3D,car)
	return fit_ok

func set_mobile_visible(enabled:bool)->void:
	if not stream_mobile or exiting or walking:return
	if enabled:
		if not state.is_empty() or not is_instance_valid(vehicle) or not is_instance_valid(vehicle.visual):return
		_load_visual()
		sit_in(vehicle)
	else:
		if state.is_empty():return
		var visual:Node3D=state.get("visual") as Node3D
		state.clear()
		skeleton=null
		if is_instance_valid(visual):visual.free()
		fit_ok=false

# Solve the actual imported rig, not Euler offsets about the arm's own axis.
# The source T-pose arms are lateral; a world target and two-bone solution
# produce elbow and knee bends with hands/boots at actual vehicle landmarks.
static func is_mint_rig(rig:Skeleton3D)->bool:
	return rig!=null and rig.find_bone("UpperArm_L")>=0 and rig.find_bone("UpperLeg_R")>=0

static func _bone_index(rig:Skeleton3D,bone:String)->int:
	var exact:int=rig.find_bone(bone)
	if exact>=0:return exact
	if MINT_ALIASES.has(bone):return rig.find_bone(str(MINT_ALIASES[bone]))
	return -1

static func bone_point(rig:Skeleton3D,bone:String)->Vector3:
	var idx:int=_bone_index(rig,bone)
	if idx>=0:return rig.to_global(rig.get_bone_global_pose(idx).origin)
	if bone=="HeadTop_End" and is_mint_rig(rig):
		var head:int=rig.find_bone("Head")
		var profile:Dictionary=rig.get_meta("mint_driver_profile",{})
		if head>=0 and profile.has("head_tip"):
			return rig.to_global(rig.get_bone_global_pose(head)*Vector3(profile["head_tip"]))
	return rig.global_position

# Actual skin-bind crown and sole vertices, not guessed end-bone lengths.
# Cache one immutable profile per imported asset. New models are Y-up and
# their anatomical left (+X) maps to driver's left after the character yaw.
static func _mint_profile(rig:Skeleton3D,mesh_root:Node3D)->Dictionary:
	if rig.has_meta("mint_driver_profile"):return rig.get_meta("mint_driver_profile")
	var key:String=mesh_root.scene_file_path
	if not key.is_empty() and mint_profiles.has(key):
		var cached:Dictionary=mint_profiles[key]
		rig.set_meta("mint_driver_profile",cached)
		return cached
	var head:int=rig.find_bone("Head")
	var hip:int=rig.find_bone("Hips")
	var left:int=rig.find_bone("Foot_L")
	var right:int=rig.find_bone("Foot_R")
	if min(head,min(hip,min(left,right)))<0:return {}
	var head_rest:Transform3D=rig.get_bone_global_rest(head)
	var left_rest:Transform3D=rig.get_bone_global_rest(left)
	var right_rest:Transform3D=rig.get_bone_global_rest(right)
	var mid_x:float=rig.get_bone_global_rest(hip).origin.x
	var top:float=-INF
	var base:float=INF
	var left_pts:=PackedVector3Array()
	var right_pts:=PackedVector3Array()
	for n:Node in mesh_root.find_children("*","MeshInstance3D",true,false):
		var m:=n as MeshInstance3D
		if m==null or m.mesh==null:continue
		var xf:Transform3D=rig.global_transform.affine_inverse()*m.global_transform
		for surface:int in range(m.mesh.get_surface_count()):
			var arrays:Array=m.mesh.surface_get_arrays(surface)
			var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
			for v:Vector3 in vertices:
				var point:Vector3=xf*v
				top=maxf(top,point.y)
				base=minf(base,point.y)
				# The vertices below each anatomical ankle are its shoe,
				# including a low pant cuff. We conservatively include all.
				if point.x>=mid_x and point.y<=left_rest.origin.y+.025:
					left_pts.append(left_rest.affine_inverse()*point)
				elif point.x<mid_x and point.y<=right_rest.origin.y+.025:
					right_pts.append(right_rest.affine_inverse()*point)
	if top==-INF or top-base<1.0 or left_pts.is_empty() or right_pts.is_empty():return {}
	var profile:Dictionary={
		"height":top-base,
		"head_tip":head_rest.affine_inverse()*Vector3(head_rest.origin.x,top,head_rest.origin.z),
		"LeftFoot":left_pts,"RightFoot":right_pts
	}
	rig.set_meta("mint_driver_profile",profile)
	if not key.is_empty():mint_profiles[key]=profile
	return profile

static func sole_point(rig:Skeleton3D,foot:String,up:Vector3)->Vector3:
	# Exact lowest transformed shoe/cuff vertex for the new rig. Retain the
	# existing premium shoe estimate for the old, already calibrated hero.
	var fallback:Vector3=bone_point(rig,foot)-up*.08
	if not is_mint_rig(rig):return fallback
	var profile:Dictionary=rig.get_meta("mint_driver_profile",{})
	if not profile.has(foot):return fallback
	var idx:int=_bone_index(rig,foot)
	if idx<0:return fallback
	var xf:Transform3D=rig.global_transform*rig.get_bone_global_pose(idx)
	var result:Vector3=fallback
	var lowest:float=INF
	var points:PackedVector3Array=profile[foot]
	for p:Vector3 in points:
		var world:Vector3=xf*p
		var height:float=world.dot(up)
		if height<lowest:
			lowest=height
			result=world
	return result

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
	var a:int=_bone_index(rig,a_name)
	var b:int=_bone_index(rig,b_name)
	var c:int=_bone_index(rig,c_name)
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

# The Mint skeleton has terminal hands/feet but no synthetic fingers/toes.
# Align terminal anatomy using the bind pose and world target instead of
# pretending a missing child bone exists. The premium branch below is untouched.
static func _aim_mint_hand(rig:Skeleton3D,hand:String,forearm:String,direction_world:Vector3)->void:
	var i:int=_bone_index(rig,hand)
	var parent:int=_bone_index(rig,forearm)
	if i<0 or parent<0:return
	var rest:Transform3D=rig.get_bone_global_rest(i)
	var prior:Transform3D=rig.get_bone_global_rest(parent)
	var axis:Vector3=rest.basis.inverse()*(rest.origin-prior.origin).normalized()
	var pose:Transform3D=rig.get_bone_global_pose(i)
	var from:Vector3=pose.basis*axis
	var to:Vector3=(rig.global_basis.inverse()*direction_world).normalized()
	if from.length_squared()<.00001:return
	var turn:=Quaternion(from.normalized(),to)
	var new_global:Basis=Basis(turn)*pose.basis.orthonormalized()
	var parent_basis:Basis=rig.get_bone_global_pose(parent).basis.orthonormalized()
	rig.set_bone_pose_rotation(i,(parent_basis.inverse()*new_global).get_rotation_quaternion())
	rig.force_update_all_bone_transforms()

static func _aim_mint_foot(rig:Skeleton3D,foot:String,forward:Vector3,up:Vector3)->void:
	var i:int=_bone_index(rig,foot)
	if i<0:return
	# In the new rest rig, toes extend +Z and shoe sole is perpendicular to Y.
	# Keep the shoe level on the floor/peg, with no exaggerated toe-down pitch.
	var local_forward:Vector3=(rig.global_basis.inverse()*forward).normalized()
	var local_up:Vector3=(rig.global_basis.inverse()*up).normalized()
	var local_right:Vector3=local_up.cross(local_forward).normalized()
	local_up=local_forward.cross(local_right).normalized()
	var goal:=Basis(local_right,local_up,local_forward)
	var parent:int=rig.get_bone_parent(i)
	var parent_basis:Basis=Basis.IDENTITY if parent<0 else rig.get_bone_global_pose(parent).basis.orthonormalized()
	rig.set_bone_pose_rotation(i,(parent_basis.inverse()*goal).get_rotation_quaternion())
	rig.force_update_all_bone_transforms()

static func _apply_mint_pose(rig:Skeleton3D,mesh_root:Node3D,car:CityVehicle,scale_:float,lean:float)->void:
	mesh_root.position=Vector3.ZERO
	mesh_root.scale=Vector3.ONE*scale_
	rig.reset_bone_poses()
	rig.force_update_all_bone_transforms()
	mesh_root.global_position+=car.driver_seat_pos()-bone_point(rig,"Hips")
	var spine:int=rig.find_bone("Spine")
	var neck:int=rig.find_bone("Neck")
	if spine>=0:rig.set_bone_pose_rotation(spine,Quaternion(Vector3.RIGHT,lean))
	if neck>=0:rig.set_bone_pose_rotation(neck,Quaternion(Vector3.RIGHT,-lean*.80))
	rig.force_update_all_bone_transforms()
	var forward:Vector3=-car.body.global_basis.z.normalized()
	var right:Vector3=car.body.global_basis.x.normalized()
	var up:Vector3=car.body.global_basis.y.normalized()
	for side:String in ["Left","Right"]:
		var sign_:float=-1.0 if side=="Left" else 1.0
		_chain(rig,side+"Arm",side+"ForeArm",side+"Hand",car.driver_wrist_target(sign_),-up*.8+right*sign_*.40)
		_aim_mint_hand(rig,side+"Hand",side+"ForeArm",forward-up*.12)
		var target:Vector3=car.driver_ankle_target(sign_)
		_chain(rig,side+"UpLeg",side+"Leg",side+"Foot",target,forward+right*sign_*(.70 if car.is_bike() else .10))
		_aim_mint_foot(rig,side+"Foot",forward,up)
		# Raise an ankle only as much as the measured shoe sole requires.
		# This preserves the old contact target within the existing 10cm
		# tolerance, while preventing a shoe from sinking into floor/peg.
		var sole:Vector3=sole_point(rig,side+"Foot",up)
		var clearance:float=.075 if car.is_bike() else .09
		var correction:float=clampf((target-sole).dot(up)-clearance,0.0,.065)
		if correction>.003:
			_chain(rig,side+"UpLeg",side+"Leg",side+"Foot",target+up*correction,forward+right*sign_*(.70 if car.is_bike() else .10))
			_aim_mint_foot(rig,side+"Foot",forward,up)
	rig.force_update_all_bone_transforms()

static func _mint_fit_score(rig:Skeleton3D,car:CityVehicle)->float:
	var score:float=0.0
	var up:Vector3=car.body.global_basis.y.normalized()
	var head:Vector3=bone_point(rig,"HeadTop_End")
	if not car.is_bike():
		var ceiling:float=float(HEAD_CEILINGS.get(car.vehicle_key,car.vehicle_height()-.12))
		var excess:float=maxf(0.0,car.body.to_local(head).y-ceiling)
		score=maxf(score,.11+excess if excess>.0 else 0.0)
	for side:String in ["Left","Right"]:
		var side_:float=-1.0 if side=="Left" else 1.0
		var wrist_error:float=bone_point(rig,side+"Hand").distance_to(car.driver_wrist_target(side_))
		var ankle_error:float=bone_point(rig,side+"Foot").distance_to(car.driver_ankle_target(side_))
		score=maxf(score,maxf(wrist_error,ankle_error))
		var sole:Vector3=sole_point(rig,side+"Foot",up)
		var drop:float=(car.driver_ankle_target(side_)-sole).dot(up)
		var limit:float=.115 if not car.is_bike() else .105
		if drop>limit:score=maxf(score,.11+drop-limit)
	return score

static func _seat_mint_pose(rig:Skeleton3D,mesh_root:Node3D,car:CityVehicle)->bool:
	var profile:Dictionary=_mint_profile(rig,mesh_root)
	if profile.is_empty():return false
	# Individual anatomy matters. Match standing height to the previous
	# calibrated car/bike scale, then search small changes in safe size and
	# torso lean to make hands/boots reach their measured targets.
	var nominal:float=car.driver_body_scale()*1.78/float(profile["height"])
	var best:float=INF
	var best_scale:float=nominal
	var best_lean:float=car.driver_torso_lean()
	for factor:float in [1.0,1.04,.96,1.08,.92,1.12,.88,1.16,.84]:
		var size:float=clampf(nominal*factor,.58,1.25)
		for lean_delta:float in [0.0,.10,-.10,.20,-.20]:
			var lean:float=car.driver_torso_lean()+lean_delta
			_apply_mint_pose(rig,mesh_root,car,size,lean)
			var error:float=_mint_fit_score(rig,car)
			if error<best:
				best=error
				best_scale=size
				best_lean=lean
			if error<=.035:
				rig.set_meta("mint_seat_error",error)
				return true
	_apply_mint_pose(rig,mesh_root,car,best_scale,best_lean)
	rig.set_meta("mint_seat_error",best)
	return best<=.10

static func seat_pose(rig:Skeleton3D,mesh_root:Node3D,car:CityVehicle)->bool:
	if rig==null or mesh_root==null or car==null:return false
	if is_mint_rig(rig):return _seat_mint_pose(rig,mesh_root,car)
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
	return true

static func reset_seat_pose(rig:Skeleton3D,mesh_root:Node3D)->void:
	if mesh_root!=null:
		mesh_root.position=Vector3.ZERO
		mesh_root.scale=Vector3.ONE
	if rig!=null:
		rig.reset_bone_poses()
		rig.force_update_all_bone_transforms()

func begin_step_out(target:Vector3)->void:
	if state.is_empty() and is_instance_valid(vehicle):set_mobile_visible(true)
	exiting=true
	vehicle=null
	elapsed=0
	start_pos=global_position
	exit_pos=target
	global_rotation=Vector3(0,global_rotation.y,0)

func _physics_process(delta:float)->void:
	if not exiting:
		if is_instance_valid(vehicle) and not state.is_empty() and is_instance_valid(vehicle.visual):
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
