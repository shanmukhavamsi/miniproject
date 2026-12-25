extends Node3D
class_name CityPedestrian

const MODEL_PATH:String="res://assets/man_average.glb"
var rng:=RandomNumberGenerator.new()
var home:Vector3
var speed:float
var walk_anim:float=0
var rig:Dictionary
var model:Node3D
var destination:Vector3
var anim:AnimationPlayer
var detailed:bool=false

func _ready()->void:
	rng.seed=int(absf(global_position.x*918+global_position.z*327))+1024
	home=global_position
	speed=rng.randf_range(.7,1.4)
	model=Node3D.new()
	add_child(model)
	var scene:PackedScene=load(MODEL_PATH) as PackedScene
	if scene!=null:
		var visual:Node3D=scene.instantiate() as Node3D
		visual.rotation.y=PI
		visual.scale=Vector3.ONE*rng.randf_range(.93,1.07)
		model.add_child(visual)
		anim=visual.find_child("AnimationPlayer",true,false) as AnimationPlayer
		if anim!=null:
			for a:String in anim.get_animation_list():
				if a=="Walk" or a.ends_with("/Walk"):
					anim.play(a)
					break
		detailed=true
	if not detailed:
		var palette:Array=[Color("468c86"),Color("d3b08b"),Color("e8dfd4"),Color("8a536d"),Color("5f7482"),Color("364c5a")]
		rig=CityArt.build_character(model,CityArt.material(palette[rng.randi_range(0,palette.size()-1)]),CityArt.material(Color("b98e72")),CityArt.material(Color("34444f")),CityArt.material(Color("aab3b8")),CityArt.material(Color("4c382e")))
	_find_dest()

func _find_dest()->void:
	var step:float=rng.randf_range(5,18)
	var axis:Vector3=Vector3(1,0,0) if rng.randi()%2==0 else Vector3(0,0,1)
	destination=home+axis*(step if rng.randf()<.5 else -step)

func _process(delta:float)->void:
	var delta_pos:Vector3=destination-global_position
	if delta_pos.length()<.5:
		_find_dest()
		return
	var dir:Vector3=delta_pos.normalized()
	global_position+=dir*speed*delta
	model.rotation.y=lerp_angle(model.rotation.y,atan2(-dir.x,-dir.z),delta*3.5)
	if not detailed:
		walk_anim+=delta*6.5
		var sw:float=sin(walk_anim)*.3
		rig["left_leg"].rotation.x=sw
		rig["right_leg"].rotation.x=-sw
		rig["left_arm"].rotation.x=-sw*.8
		rig["right_arm"].rotation.x=sw*.8
