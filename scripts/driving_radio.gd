extends AudioStreamPlayer
class_name DrivingRadio

# Coastline Afterglow: original instrumental vehicle radio.
# A single non-spatial stereo player deliberately replaces every audible
# engine while the player controls a vehicle; traffic sounds return on foot.
const SONG:String="res://assets/driving_radio/coastline_afterglow.wav"
var radio_active:bool=false
var resume_at:float=0.0

func _ready()->void:
	var original:=ResourceLoader.load(SONG) as AudioStreamWAV
	if original==null:
		push_error("Missing original driving-radio track "+SONG)
		return
	var song:=original.duplicate() as AudioStreamWAV
	song.loop_mode=AudioStreamWAV.LOOP_FORWARD
	song.loop_begin=0
	song.loop_end=roundi(song.get_length()*song.mix_rate)
	stream=song
	volume_db=-4.0

# Return whether all engine emitters must stay silent. The master gameplay
# loop applies this exact flag to every vehicle including NPCs.
func update_mode(driving:bool,paused_:bool)->bool:
	var should_play:bool=driving and not paused_
	if should_play and not radio_active and stream!=null:
		play(fposmod(resume_at,maxf(stream.get_length(),.01)))
		radio_active=true
	elif not should_play and radio_active:
		resume_at=get_playback_position()
		stop()
		radio_active=false
	return driving or paused_
