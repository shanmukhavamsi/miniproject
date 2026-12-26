extends AudioStreamPlayer
class_name DrivingRadio

# Original fallback + optional private, locally packaged MP3 segments +
# user-selected local audio. Never fetch music or send the file elsewhere.
const SONG:String="res://assets/driving_radio/coastline_afterglow.wav"
const PRIVATE_SINGLE:String="res://audio/user_radio.mp3"
const PRIVATE_PATTERN:String="res://audio/user_radio_%03d.mp3"
const PLAYER_FILE:String="user://coastline_custom_radio.mp3"
const CANDIDATE:String="user://coastline_radio_candidate.mp3"
const PREFS:String="user://coastline_radio.cfg"
const MAX_IMPORT_BYTES:int=192*1024*1024
var radio_active:bool=false
var defer_startup:bool=false
var radio_initialized:bool=false
var resume_at:float=0.0
var status_text:String="COASTLINE AFTERGLOW — ORIGINAL"
var playlist:Array[String]=[]
var segment_index:int=0
var import_worker:Thread
var picker:FileDialog

func _ready()->void:
	volume_db=-4.0
	finished.connect(_on_track_finished)
	if not defer_startup:_initialize_radio()

func _initialize_radio()->void:
	if radio_initialized:return
	radio_initialized=true
	var prefs:=ConfigFile.new()
	prefs.load(PREFS)
	var chosen:String=str(prefs.get_value("radio","mode","default"))
	if chosen=="original":
		_use_original()
	else:
		_use_packaged_or_original()
		if chosen=="custom" and FileAccess.file_exists(PLAYER_FILE):
			_begin_import(PLAYER_FILE,false)

func _stop_switch()->void:
	stop()
	radio_active=false
	resume_at=0.0
	stream=null

func _use_original()->void:
	_stop_switch()
	playlist.clear()
	var original:=ResourceLoader.load(SONG) as AudioStreamWAV
	if original==null:
		push_error("Missing original driving-radio track "+SONG)
		status_text="RADIO UNAVAILABLE"
		return
	var song:=original.duplicate() as AudioStreamWAV
	song.loop_mode=AudioStreamWAV.LOOP_FORWARD
	song.loop_begin=0
	song.loop_end=roundi(song.get_length()*song.mix_rate)
	stream=song
	status_text="COASTLINE AFTERGLOW — ORIGINAL"

func _use_packaged_or_original()->void:
	playlist.clear()
	for i in range(128):
		var path:String=PRIVATE_PATTERN%i
		if not _private_exists(path):break
		playlist.append(path)
	if playlist.is_empty() and _private_exists(PRIVATE_SINGLE):
		playlist.append(PRIVATE_SINGLE)
	if playlist.is_empty():
		_use_original()
		return
	if not _load_package_segment(0):
		_use_original()

func _private_exists(path:String)->bool:
	return FileAccess.file_exists(path) or ResourceLoader.exists(path)

func _load_package_segment(index:int)->bool:
	if playlist.is_empty():return false
	_stop_switch()
	segment_index=index%playlist.size()
	# Do not retain previously played MP3 resources in the resource cache.
	var chosen:AudioStreamMP3
	var path:String=playlist[segment_index]
	# Raw MP3 entries inserted into a private APK can remain unimported.
	# For normal Godot export prefer imported resources; otherwise use FileAccess.
	if FileAccess.file_exists(path):
		chosen=AudioStreamMP3.load_from_file(path)
	elif ResourceLoader.exists(path):
		chosen=ResourceLoader.load(path,"AudioStreamMP3",ResourceLoader.CACHE_MODE_IGNORE) as AudioStreamMP3
	if chosen==null or chosen.get_length()<=0.0:return false
	chosen.loop=playlist.size()==1
	stream=chosen
	status_text="PRIVATE RADIO — LOCAL MUSIC"
	return true

func _on_track_finished()->void:
	if not radio_active or playlist.size()<=1:return
	var index:int=(segment_index+1)%playlist.size()
	if not _load_package_segment(index):
		_use_original()
	# update_mode starts playback on the next physics frame if driving.

func _save_mode(mode:String)->void:
	var prefs:=ConfigFile.new()
	prefs.set_value("radio","mode",mode)
	if prefs.save(PREFS)!=OK:
		status_text+=" | NOT SAVED"

func select_original()->void:
	radio_initialized=true
	if import_worker!=null:return
	_use_original()
	_save_mode("original")

func select_default()->void:
	if import_worker!=null:return
	radio_initialized=true
	_use_packaged_or_original()
	_save_mode("default")

# Native Storage Access Framework document picker on Android 10+.
# User explicitly chooses a local MP3; never ask for general storage access.
func request_import()->void:
	_initialize_radio()
	if import_worker!=null:return
	if picker==null:
		picker=FileDialog.new()
		picker.name="LocalRadioFilePicker"
		picker.title="Choose your MP3 radio file"
		picker.access=FileDialog.ACCESS_FILESYSTEM
		picker.file_mode=FileDialog.FILE_MODE_OPEN_FILE
		picker.use_native_dialog=true
		picker.filters=PackedStringArray(["*.mp3;MP3 audio;audio/mpeg"])
		picker.file_selected.connect(import_file)
		add_child(picker)
	picker.popup_centered_ratio(.80)

func import_file(path:String)->void:
	_begin_import(path,true)

func _begin_import(path:String,copy_local:bool)->void:
	if import_worker!=null:return
	status_text="LOADING PRIVATE MP3 — PLEASE WAIT"
	import_worker=Thread.new()
	if import_worker.start(_read_mp3.bind(path,copy_local))!=OK:
		import_worker=null
		status_text="COULD NOT START IMPORT — RADIO UNCHANGED"

# Worker owns its file handles. Copy in chunks to private app storage,
# keeping previous radio intact until a valid new MP3 is ready.
func _read_mp3(path:String,copy_local:bool)->Dictionary:
	var file:=FileAccess.open(path,FileAccess.READ)
	if file==null:return {"error":"CANNOT OPEN MP3 — RADIO UNCHANGED"}
	var length_:int=file.get_length()
	if length_>MAX_IMPORT_BYTES:
		file.close()
		return {"error":"MP3 EXCEEDS 192 MB — USE A SMALLER FILE"}
	var load_path:String=path
	if copy_local:
		var output:=FileAccess.open(CANDIDATE,FileAccess.WRITE)
		if output==null:
			file.close()
			return {"error":"NO SPACE FOR MP3 — RADIO UNCHANGED"}
		var total:int=0
		while not file.eof_reached():
			var chunk:PackedByteArray=file.get_buffer(1024*1024)
			if chunk.is_empty():break
			total+=chunk.size()
			if total>MAX_IMPORT_BYTES:
				file.close()
				output.close()
				DirAccess.remove_absolute(CANDIDATE)
				return {"error":"MP3 EXCEEDS 192 MB — USE A SMALLER FILE"}
			output.store_buffer(chunk)
			if output.get_error()!=OK:
				file.close()
				output.close()
				DirAccess.remove_absolute(CANDIDATE)
				return {"error":"COULD NOT SAVE MP3 — RADIO UNCHANGED"}
		file.close()
		output.close()
		load_path=CANDIDATE
	else:
		file.close()
	# Godot decodes MP3 at playback; compressed file bytes remain in memory.
	# Single imports are capped; packaged sound can be split into many
	# segments so only a few MB need be loaded at once.
	var audio:=AudioStreamMP3.load_from_file(load_path)
	if audio==null or audio.get_length()<=0.0:
		if copy_local:DirAccess.remove_absolute(CANDIDATE)
		return {"error":"INVALID MP3 — RADIO UNCHANGED"}
	audio.loop=true
	if copy_local:
		if DirAccess.rename_absolute(CANDIDATE,PLAYER_FILE)!=OK:
			DirAccess.remove_absolute(CANDIDATE)
			return {"error":"COULD NOT SAVE MP3 — RADIO UNCHANGED"}
	return {"audio":audio}

func _process(_delta:float)->void:
	if import_worker==null or import_worker.is_alive():return
	var result:Dictionary=import_worker.wait_to_finish()
	import_worker=null
	if result.has("audio"):
		_stop_switch()
		playlist.clear()
		stream=result["audio"] as AudioStreamMP3
		status_text="MY RADIO — PRIVATE MP3"
		_save_mode("custom")
	else:
		status_text=str(result.get("error","MP3 IMPORT FAILED"))

func _exit_tree()->void:
	if import_worker!=null:
		import_worker.wait_to_finish()
		import_worker=null

# All engine emitters are silent while driving; original or private music
# starts, pauses/resumes, and stops on vehicle exit just as before.
func update_mode(driving:bool,paused_:bool)->bool:
	var should_play:bool=driving and not paused_
	if should_play and not radio_initialized:_initialize_radio()
	if should_play and not radio_active and stream!=null:
		play(fposmod(resume_at,maxf(stream.get_length(),.01)))
		radio_active=true
	elif not should_play and radio_active:
		resume_at=get_playback_position()
		stop()
		radio_active=false
	return driving or paused_
