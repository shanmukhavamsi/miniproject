extends SceneTree
func _initialize()->void:call_deferred("_test")
func stats(city:CoastCity)->Dictionary:
	var result:Dictionary={"triangles":0,"instances":0,"draw_nodes":0,"solid_shapes":0}
	for n:Node in city.find_children("*","MeshInstance3D",true,false):
		var m:=n as MeshInstance3D
		if m.mesh!=null:
			result["triangles"]+=triangles(m.mesh)
			result["instances"]+=1
			result["draw_nodes"]+=1
	for n:Node in city.find_children("*","MultiMeshInstance3D",true,false):
		var m:=n as MultiMeshInstance3D
		if m.multimesh!=null and m.multimesh.mesh!=null:
			result["triangles"]+=triangles(m.multimesh.mesh)*m.multimesh.instance_count
			result["instances"]+=m.multimesh.instance_count
			result["draw_nodes"]+=1
	result["solid_shapes"]=city.find_children("*","CollisionShape3D",true,false).size()
	return result
func triangles(mesh:Mesh)->int:
	var count:int=0
	for i in range(mesh.get_surface_count()):
		var data:Array=mesh.surface_get_arrays(i)
		var n:int=data[Mesh.ARRAY_INDEX].size() if data[Mesh.ARRAY_INDEX]!=null and data[Mesh.ARRAY_INDEX].size()>0 else data[Mesh.ARRAY_VERTEX].size()
		count+=int(n/3.0)
	return count
func _test()->void:
	var old:=CoastCity.new()
	old.mobile_batching=true
	root.add_child(old)
	var before:=stats(old)
	old.free()
	var new:=CoastCity.new()
	new.mobile_batching=true
	new.desktop_batching=true
	root.add_child(new)
	var after:=stats(new)
	print("BEFORE ",before," AFTER ",after)
	print("MERGED ",new.desktop_batched_shapes," original meshes into ",new.desktop_detail_batches," exact batches")
	var pass_test:bool=before["triangles"]==after["triangles"] and before["solid_shapes"]==after["solid_shapes"] and after["draw_nodes"]<before["draw_nodes"]*.65
	print("STATIC EQUIVALENCE ", "PASS" if pass_test else "FAIL")
	quit(0 if pass_test else 1)
