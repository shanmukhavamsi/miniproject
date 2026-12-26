extends SceneTree

func _initialize()->void:
	call_deferred("_run")

func _run()->void:
	var root3d:=Node3D.new()
	root.add_child(root3d)
	var names:Array[String]=["green_sedan","black_sedan","silver_sedan_car","black_suv","black_crossover_suv","blue_pickup_truck","yellow_taxi_cab","blue_sport_bike_motorcycle","black_cruiser_motorcycle","cafe_racer_motorcycle","blue_motocross_bike","city_transit_bus","indian_state_transport_bus","coach_tour_bus","luxury_sleeper_bus"]
	for key:String in names:
		var engine:=VehicleEngineAudio.new()
		root3d.add_child(engine)
		var kind:String="bus" if key.contains("bus") else ("bike" if key.contains("motorcycle") or key.contains("bike") else "car")
		engine.setup(key,kind)
		assert(engine.idle.stream!=null and engine.load_player.stream!=null)
		var idle_stream:=engine.idle.stream as AudioStreamWAV
		assert(idle_stream.loop_mode==AudioStreamWAV.LOOP_FORWARD)
		assert(idle_stream.format==AudioStreamWAV.FORMAT_16_BITS and not idle_stream.stereo)
		assert(idle_stream.loop_end>20000)
		for i in range(60):engine.update_engine(1.0/60.0,true,true,0.0,25.0,8.0)
		var idle_pitch:float=engine.pitch
		for i in range(60):engine.update_engine(1.0/60.0,true,true,18.0,25.0,8.0)
		assert(engine.pitch>idle_pitch+.12 and engine.load_mix>.25 and engine.active)
		var driven_gain:float=engine.load_player.volume_db
		for i in range(30):engine.update_engine(1.0/60.0,true,false,18.0,25.0,15.0)
		assert(engine.load_player.volume_db<driven_gain-6.0)
		await process_frame
		engine.set_audio_paused(true)
		assert(engine.audio_paused)
		assert(not engine.idle.playing and not engine.load_player.playing and not engine.active)
		var saved_pitch:float=engine.pitch
		engine.update_engine(1.0,true,true,25.0,25.0,5.0)
		assert(engine.pitch==saved_pitch)
		engine.set_audio_paused(false)
		for i in range(60):engine.update_engine(1.0/60.0,false,false,0.0,25.0,8.0)
		assert(not engine.active and not engine.idle.playing and not engine.load_player.playing)
		engine.queue_free()
		await process_frame
	print("VEHICLE AUDIO RUNTIME QA PASSED: 15 voices, PCM loops, RPM, load, pause and parking")
	quit()
