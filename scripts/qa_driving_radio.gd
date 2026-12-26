extends SceneTree

func _initialize()->void:
	call_deferred("_run")

func _run()->void:
	var world:=Node3D.new()
	root.add_child(world)
	var radio:=DrivingRadio.new()
	world.add_child(radio)
	var song:=radio.stream as AudioStreamWAV
	assert(song!=null and song.stereo)
	assert(song.format==AudioStreamWAV.FORMAT_16_BITS)
	assert(song.get_length()>30 and song.get_length()<40)
	assert(song.loop_mode==AudioStreamWAV.LOOP_FORWARD)
	assert(song.loop_end>song.mix_rate*30)
	# Two engine emitters model both player and nearby traffic. The same
	# update_mode return flag is used by the actual gameplay fleet.
	var engines:Array[VehicleEngineAudio]=[]
	for name_:String in ["green_sedan","city_transit_bus"]:
		var engine:=VehicleEngineAudio.new()
		world.add_child(engine)
		engine.setup(name_,"bus" if name_.contains("bus") else "car")
		engines.append(engine)
	assert(not radio.update_mode(false,false) and not radio.radio_active)
	for engine:VehicleEngineAudio in engines:
		engine.update_engine(.5,true,false,7,25,8)
		assert(engine.active)
	var muted:=radio.update_mode(true,false)
	for engine:VehicleEngineAudio in engines:
		engine.set_audio_paused(muted)
		assert(not engine.active and not engine.idle.playing and not engine.load_player.playing)
	assert(muted and radio.radio_active)
	await process_frame
	assert(radio.update_mode(true,true) and not radio.radio_active and not radio.playing)
	assert(radio.update_mode(true,false) and radio.radio_active)
	await process_frame
	muted=radio.update_mode(false,false)
	for engine:VehicleEngineAudio in engines:
		engine.set_audio_paused(muted)
		engine.update_engine(.5,true,false,7,25,8)
		assert(engine.active)
	assert(not muted and not radio.radio_active and not radio.playing)
	assert(radio.update_mode(false,true) and not radio.radio_active)
	print("DRIVING RADIO QA PASSED: stereo loop, driver/traffic mute, pause/resume, exit and walking ambience")
	quit()
