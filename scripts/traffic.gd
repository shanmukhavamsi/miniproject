extends Node3D
class_name CityTraffic

var max_speed:float=8.7
var travel_axis:int=0
var direction_:int=1

func _ready()->void:
	var path:String="res://assets/black_sedan.glb" if (int(absf(position.x*17+position.z*23))%2==0) else "res://assets/green_sedan.glb"
	var scene:PackedScene=load(path) as PackedScene
	if scene!=null:
		var visual:Node3D=scene.instantiate() as Node3D
		visual.scale=Vector3.ONE*2.42
		visual.position=Vector3(0,.67,0)
		add_child(visual)
	else:
		CityArt.make_car(self,CityArt.material(Color("4a6654"),.26,.35),CityArt.material(Color("2d424a"),.08,.2),CityArt.material(Color("202628")),CityArt.material(Color("c1c8cb"),.15,.65),CityArt.material(Color("fff4da"),.1,0,true))

func _process(delta:float)->void:
	if travel_axis==0:
		position.z+=max_speed*float(direction_)*delta
		if position.z>185:position.z=-185
		elif position.z < -185:position.z=185
	else:
		position.x+=max_speed*float(direction_)*delta
		if position.x>185:position.x=-185
		elif position.x < -185:position.x=185
