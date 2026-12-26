extends SceneTree
# Actual in-engine world renders, not concept images. Keep HUD out of aerial
# views and freeze the gameplay camera so each frame measures the same scene.

func _initialize()->void:
	call_deferred("_test")

func _test()->void:
	var game:Node3D=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await physics_frame
	game.set_physics_process(false)
	game.hud.hide()
	var out:String=ProjectSettings.globalize_path("res://build/visual-qa")
	DirAccess.make_dir_recursive_absolute(out)
	var camera:Camera3D=game.camera
	camera.far=1500
	var views:Array[Dictionary]=[
		{"name":"city_overview_day","hour":12.0,"eye":Vector3(365,460,470),"target":Vector3(-20,0,25),"fov":62.0},
		{"name":"city_hotel_boulevard_morning","hour":7.1,"eye":Vector3(149,4.8,88),"target":Vector3(142,6,-30),"fov":70.0},
		{"name":"city_downtown_day","hour":12.0,"eye":Vector3(-10,6,139),"target":Vector3(-30,17,30),"fov":66.0},
		{"name":"city_beach_sunset","hour":18.1,"eye":Vector3(184,8,118),"target":Vector3(20,9,-15),"fov":63.0},
		{"name":"city_night_street","hour":22.0,"eye":Vector3(149,5,-65),"target":Vector3(145,12,76),"fov":68.0},
		{"name":"city_west_airport","hour":14.0,"eye":Vector3(-315,58,138),"target":Vector3(-300,0,0),"fov":62.0},
		{"name":"city_south_harbor","hour":17.2,"eye":Vector3(110,48,373),"target":Vector3(48,0,270),"fov":65.0}
	]
	for v:Dictionary in views:
		game.day_night.tick(.5,v["eye"],null)
		game.day_night.set_hour(v["hour"])
		camera.fov=v["fov"]
		camera.position=v["eye"]
		camera.look_at(v["target"],Vector3.UP)
		for i in range(4):
			await process_frame
			await RenderingServer.frame_post_draw
		var shot:Image=root.get_texture().get_image()
		if shot==null or shot.is_empty():
			push_error("CITY VISUAL QA FAILED: "+str(v["name"]))
			quit(1)
			return
		shot.save_png(out+"/"+str(v["name"])+".png")
		print("CITY IMAGE: ",v["name"]," at ",v["hour"])
	print("CITY VISUAL QA PASSED")
	quit(0)
