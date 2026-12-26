extends SceneTree

# Fixture uses the production controller and shader with lightweight
# geometry rather than importing the full fleet just to validate lighting.
class FixtureVehicle extends Node3D:
	func vehicle_length()->float:return 4.5
	func vehicle_height()->float:return 1.5
	func is_bike()->bool:return false

func _initialize()->void:
	call_deferred("_test")

func _fail(reason:String)->void:
	push_error("DAY NIGHT QA FAILED: "+reason)
	quit(1)

func _visible(nodes:Array)->int:
	var total:int=0
	for n:Node in nodes:
		if n is Node3D and n.visible:total+=1
	return total

func _test()->void:
	var holder:=Node3D.new()
	root.add_child(holder)
	var cycle:=CityDayNight.new()
	holder.add_child(cycle)
	var lamp_nodes:Array[SpotLight3D]=[]
	for i:int in range(16):
		var lamp:=SpotLight3D.new()
		lamp.light_energy=.85
		lamp.position=Vector3(float(i)*2.5,6,0)
		lamp.shadow_enabled=false
		lamp.visible=false
		lamp.add_to_group("night_lights")
		holder.add_child(lamp)
		lamp_nodes.append(lamp)
	var glass:=MeshInstance3D.new()
	glass.mesh=BoxMesh.new()
	var mat:=StandardMaterial3D.new()
	mat.emission_enabled=true
	mat.emission=Color("ffdb92")
	mat.emission_energy_multiplier=1.8
	glass.material_override=mat
	glass.add_to_group("night_emissives")
	holder.add_child(glass)
	var traffic:Array[FixtureVehicle]=[]
	for i:int in range(5):
		var car:=FixtureVehicle.new()
		car.position=Vector3(float(i)*2.0,0,1.0)
		car.add_to_group("cars")
		car.add_to_group("traffic")
		holder.add_child(car)
		traffic.append(car)
	var parked:=FixtureVehicle.new()
	parked.add_to_group("cars")
	parked.position=Vector3(1,0,2)
	holder.add_child(parked)
	cycle.refresh_targets()
	var beams:Array[Node]=[]
	for car:Node in traffic:
		beams.append(car.get_node("NightHeadlampBeam"))
	beams.append(parked.get_node("NightHeadlampBeam"))

	cycle.set_hour(6.0)
	var direction_morning:Vector3=cycle.atmosphere.get_shader_parameter("sun_direction")
	if direction_morning.x<.96 or cycle.clock_text()!="06:00":
		_fail("sunrise east axis or clock mismatch")
		return
	cycle.set_hour(12.0)
	var direction_noon:Vector3=cycle.atmosphere.get_shader_parameter("sun_direction")
	if direction_noon.y<.80 or cycle.sun.light_energy<.80 or not cycle.sun.shadow_enabled:
		_fail("daytime sun height or illuminated shadows")
		return
	if _visible(lamp_nodes)!=0 or _visible(beams)!=0 or mat.emission_energy_multiplier>.08:
		_fail("daylight leaves night lamps, windows or headlights on")
		return
	var horizon_day:Color=cycle.atmosphere.get_shader_parameter("horizon_color")
	cycle.set_hour(17.5)
	var evening:Color=cycle.atmosphere.get_shader_parameter("horizon_color")
	if evening.r<=evening.b or (absf(evening.r-horizon_day.r)+absf(evening.g-horizon_day.g)+absf(evening.b-horizon_day.b))<.08:
		_fail("sunset horizon should be warmer than daylight")
		return
	cycle.set_hour(18.0)
	var direction_evening:Vector3=cycle.atmosphere.get_shader_parameter("sun_direction")
	if direction_evening.x>-.96:
		_fail("sunset not westward")
		return
	cycle.set_hour(0.0)
	if cycle.sun.light_energy>.02 or cycle.sun.shadow_enabled or cycle.moon.light_energy<.10 or cycle.night_level<.95:
		_fail("night key light state")
		return
	if mat.emission_energy_multiplier<1.5 or _visible(lamp_nodes)!=CityDayNight.MAX_STREET_LIGHTS or _visible(beams)!=CityDayNight.MAX_HEADLIGHTS:
		_fail("night switch or light budget failed: "+str([mat.emission_energy_multiplier,_visible(lamp_nodes),_visible(beams)]))
		return
	if parked.get_node("NightHeadlampBeam").visible:
		_fail("parked vehicle headlights should remain off")
		return
	cycle.tick(.5,Vector3.ZERO,parked)
	if not parked.get_node("NightHeadlampBeam").visible or _visible(beams)!=CityDayNight.MAX_HEADLIGHTS:
		_fail("driven vehicle headlight priority failed")
		return
	cycle.tick(.5,Vector3(500,0,500),null)
	if _visible(lamp_nodes)!=0 or _visible(beams)!=0:
		_fail("far lights exceed mobile budget")
		return
	cycle.set_hour(23.99)
	cycle.tick(1.0,Vector3.ZERO,null)
	if cycle.hour>0.10:
		_fail("clock does not repeat across midnight")
		return
	print("DAY NIGHT QA PASSED: solar orbit, sunrise, warm sunset, night, switching windows, bounded street lights and priority headlights")
	quit(0)
