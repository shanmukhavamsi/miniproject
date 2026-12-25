extends Node3D
class_name CityPedestrian

var rng:=RandomNumberGenerator.new()
var home:Vector3
var speed:float
var model:Node3D
var destination:Vector3
var anim_state:Dictionary={}

func _ready()->void:
	rng.seed=int(absf(global_position.x*918+global_position.z*327))+1024
	home=global_position
	speed=rng.randf_range(.85,1.43)
	model=Node3D.new()
	model.name="DetailedPedestrian"
	add_child(model)
	var chosen:String=HighDetail.RUNNER if rng.randi()%2==0 else HighDetail.MAN
	anim_state=HighDetail.add_character(model,chosen)
	HighDetail.play_clip(anim_state,"Walk")
	_find_dest()

func _find_dest()->void:
	var step:float=rng.randf_range(7,17)
	var axis:Vector3=Vector3(1,0,0) if rng.randi()%2==0 else Vector3(0,0,1)
	destination=home+axis*(step if rng.randf()<.5 else -step)

func _process(delta:float)->void:
	var d:Vector3=destination-global_position
	if d.length()<.6:
		_find_dest()
		return
	var direction_:Vector3=d.normalized()
	global_position+=direction_*speed*delta
	model.rotation.y=lerp_angle(model.rotation.y,atan2(-direction_.x,-direction_.z),delta*4)
