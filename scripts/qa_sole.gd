extends SceneTree
func _initialize()->void:
	call_deferred("_run")
func _sole(visual:Node3D)->float:
	var low:float=1000
	for node:Node in visual.find_children("*","MeshInstance3D",true,false):
		var mi:=node as MeshInstance3D
		if mi.skin==null:continue
		var skeleton:=mi.get_node(mi.skeleton) as Skeleton3D
		if skeleton==null:continue
		skeleton.force_update_all_bone_transforms()
		var transforms:Array[Transform3D]=[]
		for i in range(mi.skin.get_bind_count()):
			var idx:int=mi.skin.get_bind_bone(i)
			if idx<0:idx=skeleton.find_bone(mi.skin.get_bind_name(i))
			transforms.append(skeleton.get_bone_global_pose(idx)*mi.skin.get_bind_pose(i))
		for surf in range(mi.mesh.get_surface_count()):
			var a:Array=mi.mesh.surface_get_arrays(surf)
			var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
			var b:PackedInt32Array=a[Mesh.ARRAY_BONES]
			var w:PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS]
			if w.is_empty():continue
			var count:int=w.size()/v.size()
			for i in range(v.size()):
				if v[i].y>.40:continue
				var deformed:=Vector3.ZERO
				for j in range(count):
					var k:int=i*count+j
					if w[k]>0:deformed+=transforms[b[k]]*v[i]*w[k]
				low=minf(low,(skeleton.global_transform*deformed).y)
	return low
func _run()->void:
	var character:=Node3D.new()
	root.add_child(character)
	var state:Dictionary=HighDetail.add_character(character,HighDetail.HERO)
	await process_frame
	var anim:=state.animator as AnimationPlayer
	for clip in ["Idle","Walk","Run"]:
		HighDetail.play_clip(state,clip,0)
		var length:float=anim.current_animation_length
		var min_y:=1000.0
		var max_y:=-1000.0
		for i in range(20):
			anim.seek(length*i/20,true)
			anim.advance(0)
			var y:float=_sole(state.visual)
			min_y=minf(min_y,y)
			max_y=maxf(max_y,y)
		print("HERO ",clip," sole min ",min_y," max ",max_y)
	quit()
