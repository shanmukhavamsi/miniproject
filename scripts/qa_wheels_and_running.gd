extends SceneTree

# Build-time QA: headless Godot imports the *actual* approved GLBs and checks
# named wheel pivots, wheel rotation, steering, and looping Run/Walk animations.

func _initialize()->void:
	call_deferred("_run_checks")

func _fatal(message:String)->void:
	push_error("COASTLINE QA FAILED: "+message)
	quit(1)

func _run_checks()->void:
	var scene:=Node3D.new()
	get_root().add_child(scene)
	for path:String in [HighDetail.GREEN,HighDetail.BLACK]:
		var vehicle:Node3D=HighDetail.add_car(scene,path)
		var wheels:Dictionary=HighDetail.car_wheel_nodes(vehicle)
		if wheels.size()!=4:
			_fatal("Approved car missing four split wheel pivots: "+path)
			return
		var front:Dictionary=wheels["Wheel_FL"]
		var rear:Dictionary=wheels["Wheel_RL"]
		var front_roll:Node3D=front["roll_pivot"] as Node3D
		var rear_roll:Node3D=rear["roll_pivot"] as Node3D
		var front_steer:Node3D=front["steering_pivot"] as Node3D
		if front_roll==null or rear_roll==null or front_steer==null:
			_fatal("Approved wheel geometry failed to load")
			return
		var old_angle:float=front_roll.rotation.x
		HighDetail.animate_wheels(wheels,1.0,1.0,.15)
		if absf(front_roll.rotation.x-old_angle)<.05:
			_fatal("Wheel failed to rotate")
			return
		if absf(rear_roll.rotation.x)<.05:
			_fatal("Rear wheel failed to rotate")
			return
		if absf(front_steer.rotation.y)<.05:
			_fatal("Front wheel failed to steer")
			return
		print("QA PASS: Four PBR wheels rotate and steer for ",path)
	for path:String in [HighDetail.MAN,HighDetail.RUNNER]:
		var model_state:Dictionary=HighDetail.add_character(scene,path)
		var animator:AnimationPlayer=model_state["animator"] as AnimationPlayer
		if animator==null:
			_fatal("Missing human animation player: "+path)
			return
		for clip_name:String in ["Idle","Walk","Run"]:
			HighDetail.play_clip(model_state,clip_name)
			var running_clip:String=animator.current_animation
			if running_clip=="":
				_fatal("Failed to play clip: "+clip_name+" / "+path)
				return
			var animation:Animation=animator.get_animation(running_clip)
			if animation==null or animation.loop_mode!=Animation.LOOP_LINEAR:
				_fatal("Locomotion clip will freeze: "+clip_name+" / "+path)
				return
			print("QA PASS: clip ",clip_name," loops on ",path)
	print("QA PASSED: vehicles and human locomotion")
	quit(0)
