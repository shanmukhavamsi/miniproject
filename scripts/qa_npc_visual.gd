extends SceneTree
# Actual in-game character renders in the mobile GL compatibility renderer.
func _initialize()->void:
	call_deferred("_test")

func _frame()->Image:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func _test()->void:
	var space:=Node3D.new()
	root.add_child(space)
	var camera:=Camera3D.new()
	camera.current=true
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=2.10
	space.add_child(camera)
	var env:=WorldEnvironment.new()
	var e:=Environment.new()
	e.background_mode=Environment.BG_COLOR
	e.background_color=Color("#26323b")
	e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color=Color("#e3e1d6")
	e.ambient_light_energy=.65
	env.environment=e
	space.add_child(env)
	var sunlight:=DirectionalLight3D.new()
	sunlight.light_energy=1.0
	sunlight.rotation_degrees=Vector3(-40,-30,0)
	space.add_child(sunlight)
	var fill:=DirectionalLight3D.new()
	fill.light_energy=.35
	fill.rotation_degrees=Vector3(-30,125,0)
	space.add_child(fill)
	var dir_:String=ProjectSettings.globalize_path("res://build/visual-qa")
	DirAccess.make_dir_recursive_absolute(dir_)
	for i in range(NPCatalog.KEYS.size()):
		var parent:=Node3D.new()
		space.add_child(parent)
		var state:Dictionary=HighDetail.add_character(parent,NPCatalog.path_for_index(i))
		HighDetail.play_clip(state,"Walk",0.0)
		var animator:AnimationPlayer=state["animator"]
		animator.seek(.36,true)
		camera.position=Vector3(2.4,1.55,-4.1)
		camera.look_at(Vector3(0,.91,0))
		# Freeze pose so screenshots show actual skin deformation in motion.
		animator.pause()
		var shot:Image=await _frame()
		if shot==null or shot.is_empty():
			push_error("NPC VISUAL QA FAILED "+NPCatalog.KEYS[i])
			quit(1)
			return
		shot.save_png(dir_+"/npc_%02d_%s_walk.png"%[i+1,NPCatalog.KEYS[i]])
		parent.queue_free()
		await process_frame
	var hero_parent:=Node3D.new()
	space.add_child(hero_parent)
	var hero_state:Dictionary=HighDetail.add_character(hero_parent,HighDetail.HERO)
	HighDetail.play_clip(hero_state,"Walk",0.0)
	var hero_animation:AnimationPlayer=hero_state["animator"]
	hero_animation.seek(.35,true)
	hero_animation.pause()
	var hero_shot:Image=await _frame()
	if hero_shot==null or hero_shot.is_empty():
		push_error("NPC VISUAL QA FAILED: no unique hero render")
		quit(1)
		return
	hero_shot.save_png(dir_+"/npc_hero_unique_walk.png")
	print("NPC VISUAL QA PASSED: 15 actual walk animation renders plus unique hero")
	quit(0)
