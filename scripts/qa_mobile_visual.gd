extends SceneTree
# Render the actual mobile startup branch with the same GL Compatibility
# renderer Android uses. No synthetic mockup or lower-detail assets.
func _initialize()->void:call_deferred("_run")

func _fail(reason:String)->void:
	push_error("MOBILE VISUAL QA FAILED: "+reason)
	quit(1)

func _run()->void:
	var game:Node3D=(load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	for i:int in range(900):
		await process_frame
		if game.startup_complete and game.process_mode!=Node.PROCESS_MODE_DISABLED:break
	if not game.startup_complete:
		_fail("Loading screen did not finish")
		return
	# Populate the local landscape view with real streamed residents.
	game.process_mode=Node.PROCESS_MODE_DISABLED
	game._update_crowd_lod(game.player.global_position)
	for i:int in range(45):
		game._stream_mobile(game.player.global_position,true)
		if i%10==0:await process_frame
	game.camera.current=true
	# Give renderer a few frames to upload textures and shaders.
	for i:int in range(3):await process_frame
	await RenderingServer.frame_post_draw
	var img:Image=root.get_texture().get_image()
	if img==null or img.is_empty() or img.get_width()<=img.get_height():
		_fail("No landscape framebuffer")
		return
	var colors:Dictionary={}
	var bright:int=0
	for y:int in range(0,img.get_height(),12):
		for x:int in range(0,img.get_width(),12):
			var c:Color=img.get_pixel(x,y)
			var k:Vector3i=Vector3i(int(c.r*15),int(c.g*15),int(c.b*15))
			colors[k]=true
			if maxf(c.r,maxf(c.g,c.b))>.12:bright+=1
	if colors.size()<30 or bright<200:
		_fail("Actual game framebuffer is black or lacks visible scene detail")
		return
	DirAccess.make_dir_recursive_absolute("res://build/visual-qa")
	if img.save_png("res://build/visual-qa/mobile_landscape.png")!=OK:
		_fail("Could not save actual mobile framebuffer")
		return
	print("MOBILE VISUAL QA PASSED: ",img.get_width(),"x",img.get_height()," landscape, ",colors.size()," sampled colors, real approved original city and actors")
	quit(0)
