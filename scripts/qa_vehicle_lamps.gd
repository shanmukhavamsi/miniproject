extends SceneTree

func _initialize()->void:
	call_deferred("run")

func run()->void:
	var total:int=0
	for key:String in VehicleLampLayout.DATA:
		var rig:=VehicleLampRig.new()
		root.add_child(rig)
		rig.setup(key)
		assert(rig.front.mesh.get_surface_count()==1 and rig.rear.mesh.get_surface_count()==1,key)
		assert(rig.front_anchor.z>0.2 and rig.rear_anchor.z<-.40,key)
		assert(not rig.is_front_lit() and not rig.is_rear_lit(),key)
		rig.set_state(false,true)
		assert(not rig.is_front_lit() and rig.is_rear_lit(),key)
		var brake:float=rig.rear_brightness()
		rig.set_state(true,false)
		assert(rig.is_front_lit() and rig.is_rear_lit() and rig.rear_brightness()<brake,key)
		rig.set_state(true,true)
		assert(rig.is_front_lit() and rig.rear_brightness()==brake,key)
		rig.set_state(false,false)
		assert(not rig.is_front_lit() and not rig.is_rear_lit(),key)
		var duplicate:=VehicleLampRig.new()
		root.add_child(duplicate)
		duplicate.setup(key)
		assert(duplicate.front.mesh==rig.front.mesh and duplicate.rear.mesh==rig.rear.mesh,key)
		rig.free()
		duplicate.free()
		total+=1
	assert(total==15)
	print("PASS 15 calibrated front/rear fixtures, day/night brake intensities, shared mesh cache")
	quit()
