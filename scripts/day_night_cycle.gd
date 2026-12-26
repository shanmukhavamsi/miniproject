extends Node3D
class_name CityDayNight

# Full calendar day in 12 real minutes. Start in clear coastal morning,
# then transition through long golden shadows, sunset, blue hour and night.
const DAY_SECONDS:float=720.0
const UPDATE_SECONDS:float=.45
const START_HOUR:float=7.35
const MAX_STREET_LIGHTS:int=12
const MAX_HEADLIGHTS:int=4
const MAX_REAR_SPILLS:int=2
const PALETTES:Array=[
	# hour, zenith, horizon, ground haze, cloud, sun tint, ambient tint,
	# key sunlight energy, ambient energy, night light intensity, fog density
	[0.0,"101c38","283955","111a2e","26334c","a7c3ff","819bc6",0.0,.35,1.0,.0024],
	[4.0,"17213e","3b4059","182338","343d57","abc6ff","8a9ac2",0.0,.36,1.0,.0026],
	[5.0,"384467","85617e","4d4c66","a77795","ffd0a9","b6a4bf",.04,.43,.82,.0028],
	[6.0,"496d9d","ffb17f","9a7981","f6b6a3","ffbb80","dfb7a4",.43,.54,.23,.0026],
	[7.5,"4385b6","c7d9da","a0a8a7","f4dfc5","ffe0ac","d3dce8",.96,.66,0.0,.0018],
	[10.0,"3f80b6","bdd9e2","a6b2b0","f3f5f1","fff0d6","dce9f5",1.16,.69,0.0,.0016],
	[13.0,"3479b1","bbd6e1","a4b0af","f4f5f2","fff5df","dce9f5",1.22,.69,0.0,.0016],
	[16.0,"4684b0","d3d8cb","b9b3a0","f4e6cd","ffdfac","e2dbce",1.04,.65,0.0,.0019],
	[17.5,"5278aa","ffbf83","a98b83","f6b19a","ffc07c","e3b7a6",.68,.58,.06,.0021],
	[18.45,"534f87","f28973","87616e","e5a0a1","ff9a65","cf9ca8",.24,.48,.43,.0027],
	[19.4,"24355d","54567e","37425f","555b7a","bdc7ff","a6a8d1",.015,.41,.89,.0028],
	[21.0,"12203e","2b3d5b","16223a","303c57","a9c4ff","869dc7",0.0,.35,1.0,.0025],
	[24.0,"101c38","283955","111a2e","26334c","a7c3ff","819bc6",0.0,.35,1.0,.0024]
]

var hour:float=START_HOUR
var sun:DirectionalLight3D
var moon:DirectionalLight3D
var world:WorldEnvironment
var atmosphere:ShaderMaterial
var night_level:float=0.0
var _elapsed:float=0.0
var _focus:Vector3=Vector3.ZERO
var _driven:Node3D
var _street_lights:Array[Light3D]=[]
var _emission:Dictionary={}
var _vehicle_beams:Dictionary={}
var _rear_spills:Dictionary={}

func _ready()->void:
	name="CoastalDayNight"
	world=WorldEnvironment.new()
	world.name="CoastalAtmosphere"
	world.environment=Environment.new()
	var env:Environment=world.environment
	env.background_mode=Environment.BG_SKY
	var sky:=Sky.new()
	# Low-resolution, incremental radiance avoids re-rendering heavy
	# environment reflections at gameplay frame rate on Android.
	sky.radiance_size=Sky.RADIANCE_SIZE_64
	sky.process_mode=Sky.PROCESS_MODE_INCREMENTAL
	atmosphere=ShaderMaterial.new()
	atmosphere.shader=preload("res://scripts/coastal_sky.gdshader")
	sky.sky_material=atmosphere
	env.sky=sky
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_sky_contribution=0.10
	env.reflected_light_source=Environment.REFLECTION_SOURCE_BG
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	env.fog_enabled=true
	env.fog_sky_affect=.08
	env.fog_light_energy=.30
	add_child(world)
	sun=DirectionalLight3D.new()
	sun.name="Sun"
	sun.shadow_enabled=true
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance=110.0
	sun.directional_shadow_split_1=.28
	sun.shadow_bias=.055
	sun.shadow_normal_bias=1.0
	sun.sky_mode=DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(sun)
	moon=DirectionalLight3D.new()
	moon.name="Moonlight"
	moon.shadow_enabled=false
	moon.light_color=Color("a7c3f5")
	moon.sky_mode=DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(moon)
	set_hour(hour)

func clock_text()->String:
	var minutes:int=int(floor(hour*60.0))%1440
	return "%02d:%02d" % [int(minutes/60.0),minutes%60]

func set_hour(value:float)->void:
	hour=fposmod(value,24.0)
	if atmosphere!=null:
		_apply_palette()
		_apply_local_lights()

func tick(delta:float,focus_position:Vector3,driven_vehicle:Node3D=null)->void:
	# Called by the game only outside the pause menu, so world clock and
	# lighting remain frozen while the player uses pause/radio.
	hour=fposmod(hour+delta*24.0/DAY_SECONDS,24.0)
	_focus=focus_position
	_driven=driven_vehicle
	_elapsed+=delta
	if _elapsed>=UPDATE_SECONDS:
		_elapsed=fposmod(_elapsed,UPDATE_SECONDS)
		_apply_palette()
		_apply_local_lights()

func _apply_palette()->void:
	var a:Array=PALETTES[0]
	var b:Array=PALETTES[1]
	for i:int in range(PALETTES.size()-1):
		if hour>=float(PALETTES[i][0]) and hour<float(PALETTES[i+1][0]):
			a=PALETTES[i]
			b=PALETTES[i+1]
			break
	var mix_:float=smoothstep(float(a[0]),float(b[0]),hour)
	var colors:Array[Color]=[]
	for index:int in range(1,7):
		colors.append(Color(a[index]).lerp(Color(b[index]),mix_))
	var sunlight:float=lerpf(float(a[7]),float(b[7]),mix_)
	var ambient:float=lerpf(float(a[8]),float(b[8]),mix_)
	night_level=lerpf(float(a[9]),float(b[9]),mix_)
	var fog:float=lerpf(float(a[10]),float(b[10]),mix_)

	# East (+X) at sunrise, southward arc overhead, west (-X) at sunset.
	# The declination prevents the sun vector from becoming exactly vertical.
	var solar:float=(hour-6.0)*TAU/24.0
	var sun_dir:=Vector3(cos(solar),sin(solar)*.94,sin(solar)*.342).normalized()
	var moon_dir:Vector3=-sun_dir
	_aim_directional(sun,sun_dir)
	_aim_directional(moon,moon_dir)
	sun.light_energy=sunlight*.76
	sun.light_color=colors[4]
	sun.shadow_enabled=sunlight>.07
	moon.light_energy=night_level*.14
	world.environment.ambient_light_color=colors[5]
	world.environment.ambient_light_energy=ambient*.72
	world.environment.fog_density=fog*.39
	world.environment.fog_light_color=colors[1].lerp(colors[0],.35).darkened(.15)
	atmosphere.set_shader_parameter("top_color",colors[0])
	atmosphere.set_shader_parameter("horizon_color",colors[1])
	atmosphere.set_shader_parameter("ground_color",colors[2])
	atmosphere.set_shader_parameter("cloud_color",colors[3])
	atmosphere.set_shader_parameter("glow_color",colors[4])
	atmosphere.set_shader_parameter("sun_direction",sun_dir)
	atmosphere.set_shader_parameter("moon_direction",moon_dir)
	atmosphere.set_shader_parameter("sun_strength",clampf(sunlight*1.25,0.0,1.1))
	atmosphere.set_shader_parameter("night_strength",night_level)
	atmosphere.set_shader_parameter("cloud_offset",hour*.035)

func _aim_directional(light:DirectionalLight3D,direction:Vector3)->void:
	# Directional lights cast in local -Z; orientation points away from the
	# sun/moon and toward the scene, so shadows move coherently with sky.
	light.look_at(-direction,Vector3.UP)

func refresh_targets()->void:
	# Collect groups after world generation. Lights/facade emissives are
	# intentionally inexpensive, shadowless and shared by city glass batches.
	_street_lights.clear()
	_emission.clear()
	for n:Node in get_tree().get_nodes_in_group("night_lights"):
		if n is Light3D:
			var lamp:=n as Light3D
			if not lamp.has_meta("night_energy"):
				lamp.set_meta("night_energy",maxf(lamp.light_energy,.1))
			_street_lights.append(lamp)
	for n:Node in get_tree().get_nodes_in_group("night_emissives"):
		if n is GeometryInstance3D:
			var g:=n as GeometryInstance3D
			_register_emission(g.material_override,n)
			if n is MeshInstance3D:
				var m:=n as MeshInstance3D
				if m.mesh!=null:
					for i:int in range(m.mesh.get_surface_count()):
						_register_emission(m.get_active_material(i),n)
	for car:Node in get_tree().get_nodes_in_group("cars"):
		if car is Node3D and not _vehicle_beams.has(car):
			var actor:=car as Node3D
			var beam:=_make_beam(actor)
			_vehicle_beams[actor]=beam
			if actor.has_method("vehicle_light_anchor"):
				_rear_spills[actor]=_make_rear_spill(actor)
	_apply_local_lights()

func _register_emission(material:Material,node:Node)->void:
	if not (material is BaseMaterial3D):return
	var mat:=material as BaseMaterial3D
	if not mat.emission_enabled:return
	if _emission.has(mat):return
	var day:float=float(node.get_meta("night_emission_day",.025))
	var night:float=float(node.get_meta("night_emission_night",maxf(mat.emission_energy_multiplier,1.6)))
	_emission[mat]=Vector2(day,night)

func _make_beam(actor:Node3D)->SpotLight3D:
	var beam:=SpotLight3D.new()
	beam.name="NightHeadlampBeam"
	beam.visible=false
	beam.shadow_enabled=false
	beam.light_color=Color("fff2db")
	beam.light_energy=1.9
	var length_:float=float(actor.call("vehicle_length")) if actor.has_method("vehicle_length") else 4.4
	var height_:float=float(actor.call("vehicle_height")) if actor.has_method("vehicle_height") else 1.5
	var bike:bool=bool(actor.call("is_bike")) if actor.has_method("is_bike") else false
	beam.position=actor.call("vehicle_light_anchor",true) if actor.has_method("vehicle_light_anchor") else Vector3(0,clampf(height_*.43,.55,1.3),-length_*.48)
	beam.rotation.x=-.085
	beam.spot_range=26.0 if not bike else 19.0
	beam.spot_angle=41.0 if not bike else 31.0
	beam.spot_attenuation=1.18
	beam.spot_angle_attenuation=1.4
	actor.add_child(beam)
	return beam

func _make_rear_spill(actor:Node3D)->OmniLight3D:
	var lamp:=OmniLight3D.new()
	lamp.name="NightRearRedSpill"
	lamp.visible=false
	lamp.shadow_enabled=false
	lamp.light_color=Color("ff2115")
	lamp.light_energy=.20
	lamp.omni_range=3.0
	lamp.omni_attenuation=1.75
	lamp.position=actor.call("vehicle_light_anchor",false)
	actor.add_child(lamp)
	return lamp

func _apply_local_lights()->void:
	for material:Variant in _emission.keys():
		if not is_instance_valid(material):continue
		var limits:Vector2=_emission[material]
		material.emission_energy_multiplier=lerpf(limits.x,limits.y,night_level)
	# A dozen closest lamps cast localized pools. Farther lamps remain
	# visibly lit through emissive meshes, without costly Omni lights.
	var nearby:Array[Light3D]=[]
	for lamp:Light3D in _street_lights:
		if not is_instance_valid(lamp):continue
		lamp.visible=false
		if night_level>.06 and lamp.global_position.distance_squared_to(_focus)<65.0*65.0:
			nearby.append(lamp)
	nearby.sort_custom(func(a:Light3D,b:Light3D)->bool:
		return a.global_position.distance_squared_to(_focus)<b.global_position.distance_squared_to(_focus))
	for i:int in range(mini(MAX_STREET_LIGHTS,nearby.size())):
		var lamp:Light3D=nearby[i]
		lamp.light_energy=float(lamp.get_meta("night_energy",1.0))*night_level
		lamp.visible=true
	# One beam per nearby moving vehicle and the currently driven vehicle;
	# parked cars are dark. This prevents a large mobile light budget spike.
	var headlights:Array[Node3D]=[]
	for actor:Variant in _vehicle_beams.keys():
		if not is_instance_valid(actor):
			_vehicle_beams.erase(actor)
			continue
		if actor.has_method("set_vehicle_night_level"):actor.call("set_vehicle_night_level",night_level)
		var beam:SpotLight3D=_vehicle_beams[actor]
		if not is_instance_valid(beam):continue
		if actor.has_method("vehicle_light_anchor"):beam.position=actor.call("vehicle_light_anchor",true)
		beam.visible=false
		if night_level>.12 and (actor==_driven or (actor.is_in_group("traffic") and actor.global_position.distance_squared_to(_focus)<48.0*48.0)):
			headlights.append(actor)
	headlights.sort_custom(func(a:Node3D,b:Node3D)->bool:
		if a==_driven:return b!=_driven
		if b==_driven:return false
		return a.global_position.distance_squared_to(_focus)<b.global_position.distance_squared_to(_focus))
	for i:int in range(mini(MAX_HEADLIGHTS,headlights.size())):
		var beam:SpotLight3D=_vehicle_beams[headlights[i]]
		beam.light_energy=1.9*night_level
		beam.visible=true
	# Only two nearby active vehicles receive subtle actual red road spill.
	# Their emissive red lenses (and all parked lenses) are independent of
	# this budget and follow the brake input immediately.
	var eligible:Array[Node3D]=[]
	for actor:Variant in _rear_spills.keys():
		if not is_instance_valid(actor):
			_rear_spills.erase(actor)
			continue
		var red:OmniLight3D=_rear_spills[actor]
		if not is_instance_valid(red):continue
		red.visible=false
		if night_level>.12 and (actor==_driven or (actor.is_in_group("traffic") and actor.global_position.distance_squared_to(_focus)<24.0*24.0)):
			eligible.append(actor)
	eligible.sort_custom(func(a:Node3D,b:Node3D)->bool:
		if a==_driven:return b!=_driven
		if b==_driven:return false
		return a.global_position.distance_squared_to(_focus)<b.global_position.distance_squared_to(_focus))
	for i:int in range(mini(MAX_REAR_SPILLS,eligible.size())):
		var actor:Node3D=eligible[i]
		var red:OmniLight3D=_rear_spills[actor]
		red.position=actor.call("vehicle_light_anchor",false)
		var braking:bool=bool(actor.call("vehicle_is_braking")) if actor.has_method("vehicle_is_braking") else false
		red.light_energy=(.75 if braking else .19)*night_level
		red.visible=true
