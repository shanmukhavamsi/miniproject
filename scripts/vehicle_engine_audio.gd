extends Node3D
class_name VehicleEngineAudio

# Original per-model loops, imported as mono PCM. All sound sources are spatial.
# Crossfaded load transition, smoothed RPM; mute and release distant emitters
# instead of mixing all 30 channels continuously on mobile.
var idle:AudioStreamPlayer3D
var load_player:AudioStreamPlayer3D
var vehicle_kind:String="car"
var pitch:float=0.97
var load_mix:float=0.0
var previous_speed:float=0.0
var level:float=0.0
var active:bool=false
var audio_paused:bool=false

static var cached_streams:Dictionary={}

func _voice(path:String)->AudioStreamWAV:
	if cached_streams.has(path):return cached_streams[path] as AudioStreamWAV
	var source:=ResourceLoader.load(path) as AudioStreamWAV
	if source==null:
		push_error("Missing vehicle engine sound "+path)
		return null
	var stream:=source.duplicate() as AudioStreamWAV
	stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin=0
	# Generator writes 16-bit mono and default WAV import preserves PCM.
	stream.loop_end=roundi(stream.get_length()*stream.mix_rate)
	cached_streams[path]=stream
	return stream

func _player(path:String)->AudioStreamPlayer3D:
	var p:=AudioStreamPlayer3D.new()
	p.stream=_voice(path)
	p.attenuation_model=AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	p.unit_size=6.0
	p.max_distance=48.0
	p.max_db=0.0
	p.volume_db=-80.0
	p.panning_strength=0.9
	p.doppler_tracking=AudioStreamPlayer3D.DOPPLER_TRACKING_PHYSICS_STEP
	add_child(p)
	return p

func setup(model_key:String,kind_:String)->void:
	vehicle_kind=kind_
	var base:String="res://assets/vehicle_audio/"+model_key
	idle=_player(base+"_idle.wav")
	load_player=_player(base+"_load.wav")

func set_audio_paused(value:bool)->void:
	if audio_paused==value:return
	audio_paused=value
	if value:
		if idle!=null:idle.stop()
		if load_player!=null:load_player.stop()
		level=0.0
		active=false

func update_engine(delta:float,running:bool,driven:bool,speed:float,top_speed:float,distance_:float)->void:
	if idle==null or load_player==null:return
	if audio_paused:return
	var absolute_speed:float=absf(speed)
	var acceleration_:float=(absolute_speed-previous_speed)/maxf(delta,.001)
	previous_speed=absolute_speed
	var audible:bool=running and (driven or distance_<42.0)
	# Smooth changing exhaust pulses through approximate automatic gear ratios.
	var ratio:float=clampf(absolute_speed/maxf(top_speed,1.0),0.0,1.0)
	var gear_count:float=3.0 if vehicle_kind=="bus" else 5.0
	var transmission:float=ratio*gear_count
	var gear_phase:float=fposmod(transmission,1.0) if ratio<.985 else .97
	var rev_target:float=1.0+(0.83 if vehicle_kind=="bus" else (1.65 if vehicle_kind=="bike" else 1.15))*clampf(gear_phase*.66+ratio*.34,0.0,1.0)
	if speed<0.0:rev_target=1.0+clampf(absolute_speed/9.0,0.0,1.0)*.8
	var demand:float=clampf(ratio*.52+maxf(acceleration_,0.0)*.06,0.0,1.0)
	pitch=lerpf(pitch,rev_target,clampf(delta*4.0,0.0,1.0))
	load_mix=lerpf(load_mix,demand,clampf(delta*5.0,0.0,1.0))
	level=move_toward(level,1.0 if audible else 0.0,delta*4.0)
	if audible and not idle.playing:
		# Desynchronize each vehicle using its world position.
		var start:float=fposmod(global_position.x*.173+global_position.z*.193,1.8)
		idle.play(start)
		load_player.play(start)
	if level<.001 and not audible:
		if idle.playing:idle.stop()
		if load_player.playing:load_player.stop()
		active=false
		return
	active=true
	var primary:float=db_to_linear(-5.0 if driven else -21.0)*level
	var distance_fade:float=1.0 if driven else 1.0-smoothstep(30.0,42.0,distance_)
	primary*=distance_fade
	# Linear crossfade caps combined peak; prevents extra gain when crossfading.
	idle.volume_db=linear_to_db(maxf(primary*(1.0-load_mix),.0001))
	load_player.volume_db=linear_to_db(maxf(primary*load_mix,.0001))
	idle.pitch_scale=maxf(.75,pitch)
	load_player.pitch_scale=maxf(.75,pitch)
