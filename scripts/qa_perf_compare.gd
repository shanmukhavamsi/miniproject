extends SceneTree
func _initialize()->void:call_deferred("_test")
func _test()->void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	while not game.startup_complete or game.process_mode==Node.PROCESS_MODE_DISABLED:await process_frame
	Engine.max_fps=0
	for i in range(420):await physics_frame
	var wall:Array[float]=[]
	var phys:Array[float]=[]
	var proc:Array[float]=[]
	var stamp:=Time.get_ticks_usec()
	for i in range(600):
		await physics_frame
		var now:=Time.get_ticks_usec()
		wall.append(float(now-stamp)/1000.0)
		stamp=now
		phys.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000.0)
		proc.append(Performance.get_monitor(Performance.TIME_PROCESS)*1000.0)
	for group in [["wall",wall],["physics",phys],["process",proc]]:
		var vals:Array=group[1]
		vals.sort()
		var total:=0.0
		for v in vals:total+=v
		print(group[0]," avg=",total/vals.size()," median=",vals[vals.size()/2]," p95=",vals[int(vals.size()*.95)]," max=",vals.back())
	var active:int=0
	for n in game.pedestrians:
		if n.lod_active:active+=1
	print("active peds ",active)
	var cars:int=0
	for c in game.fleet:
		if is_instance_valid(c.visual):cars+=1
	print("active cars ",cars," allocator_MB=",Performance.get_monitor(Performance.MEMORY_STATIC)/1048576.0)
	quit()
