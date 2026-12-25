extends Node3D
class_name CityTraffic

var max_speed:float=8.7
var travel_axis:int=0
var direction_:int=1
var wheel_rig:Dictionary={}
var elapsed:float=0.0

func _ready()->void:
	var asset_path:String=HighDetail.BLACK if int(absf(position.x*17+position.z*23))%2==0 else HighDetail.GREEN
	var visual:Node3D=HighDetail.add_car(self,asset_path)
	wheel_rig=HighDetail.car_wheel_nodes(visual)

func _process(delta:float)->void:
	HighDetail.animate_wheels(wheel_rig,max_speed*float(direction_)*delta,0.0,delta)
	if travel_axis==0:
		position.z+=max_speed*float(direction_)*delta
		if position.z>185:position.z=-185
		elif position.z < -185:position.z=185
	else:
		position.x+=max_speed*float(direction_)*delta
		if position.x>185:position.x=-185
		elif position.x < -185:position.x=185
