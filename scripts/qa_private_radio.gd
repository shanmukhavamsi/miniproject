extends SceneTree
func _initialize()->void:call_deferred("_run")

func _run()->void:
	var radio:=DrivingRadio.new()
	root.add_child(radio)
	assert(radio.stream is AudioStreamMP3)
	assert(radio.playlist.size()==2)
	assert(radio.segment_index==0)
	assert(radio.update_mode(true,false) and radio.radio_active)
	assert(radio.update_mode(true,true) and not radio.radio_active and not radio.playing)
	assert(radio.update_mode(true,false) and radio.radio_active)
	radio._on_track_finished()
	assert(radio.segment_index==1 and not radio.radio_active)
	assert(radio.update_mode(true,false) and radio.radio_active)
	radio._on_track_finished()
	assert(radio.segment_index==0 and not radio.radio_active)
	assert(not radio.update_mode(false,false))
	radio.select_original()
	assert(radio.stream is AudioStreamWAV and radio.playlist.is_empty())
	radio.import_file("res://audio/user_radio_001.mp3")
	for i in range(600):
		await process_frame
		if radio.import_worker==null:break
	assert(radio.import_worker==null and radio.stream is AudioStreamMP3)
	assert(FileAccess.file_exists(DrivingRadio.PLAYER_FILE))
	assert(radio.status_text=="MY RADIO — PRIVATE MP3")
	assert(radio.update_mode(true,false) and radio.radio_active)
	assert(not radio.update_mode(false,false) and not radio.radio_active and not radio.playing)
	# Reinstantiate to confirm persistent app-private selected file is used.
	radio.queue_free()
	await process_frame
	var reloaded:=DrivingRadio.new()
	root.add_child(reloaded)
	for i in range(600):
		await process_frame
		if reloaded.import_worker==null:break
	assert(reloaded.stream is AudioStreamMP3 and reloaded.status_text=="MY RADIO — PRIVATE MP3")
	print("PRIVATE RADIO QA PASSED: raw unimported MP3 segments, loop progression, pause/resume, original fallback, private import & persistence")
	quit()
