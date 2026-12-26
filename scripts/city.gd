extends Node3D
class_name CoastCity

const PITCH:=78.0
const STREET:=18.0
var rand:=RandomNumberGenerator.new()
var mats:Dictionary={}
var windows:Array[Transform3D]=[]
var yellow_windows:Array[Transform3D]=[]
# Actual geography exported to the HUD rather than a fictitious grid.
var map_land_rects:Array[Rect2]=[]
var map_roads:Array[Rect2]=[]
var map_parks:Array[Rect2]=[]
var map_beaches:Array[Rect2]=[]
var map_districts:Dictionary={}
var traffic_loop_centers:Array[Vector3]=[]
var pedestrian_routes:Array[PackedVector3Array]=[]
var _batched_architecture:Dictionary={}
var _night_lamp_counter:int=0
var mobile_batching:bool=false
var mobile_batched_boxes:int=0
var mobile_batch_count:int=0
var desktop_batching:bool=false
var desktop_batched_shapes:int=0
var desktop_detail_batches:int=0
const WORLD_LIMIT:=410.0
var player_spawn:=Vector3(-20,.22,-19.4)
var car_spawn:=Vector3(-20,.18,-16)

func _ready()->void:
	rand.seed=23061998
	_prepare_mats()
	_build_world()

func _prepare_mats()->void:
	mats["road"]=_pbr_ground("asphalt",Color("686d73"),.23)
	mats["pavement"]=_pbr_ground("concrete",Color("d3cfc5"),.44)
	mats["sand"]=CityArt.material(Color("d9c398"),.95)
	mats["grass"]=CityArt.material(Color("477756"),.95)
	mats["line"]=CityArt.material(Color("faf8e7"),.9)
	mats["yellow"]=CityArt.material(Color("f9d35e"))
	mats["black"]=CityArt.material(Color("17232d"),.7)
	mats["steel"]=CityArt.material(Color("647987"),.34,.65)
	mats["lamp"]=CityArt.material(Color("ffeab3"),.15,0,true)
	mats["leaf"]=CityArt.material(Color("358263"),.95)
	mats["leaf_bright"]=CityArt.material(Color("55af75"),.95)
	mats["palm_foliage"]=CityArt.material(Color("#3c7356"),.95)
	(mats["palm_foliage"] as StandardMaterial3D).cull_mode=BaseMaterial3D.CULL_DISABLED
	mats["wood"]=CityArt.material(Color("92734e"))
	mats["blue_glass"]=CityArt.material(Color("5b8793"),.13,.35)
	mats["warm_glass"]=CityArt.material(Color("e3c494"),.21,.18,true)
	mats["white"]=CityArt.material(Color("deddd3"))
	mats["cream"]=CityArt.material(Color("c9c0a6"))
	mats["brown"]=CityArt.material(Color("9f7861"))
	mats["brick"]=CityArt.material(Color("c08973"))
	mats["teal"]=CityArt.material(Color("428a98"))
	mats["blue"]=CityArt.material(Color("688595"))
	mats["dark"]=CityArt.material(Color("495965"))
	mats["concrete"]=CityArt.material(Color("e6e6dd"))
	mats["accent"]=CityArt.material(Color("e4b96e"),.45)
	mats["verge"]=CityArt.material(Color("c8c9be"))
	mats["green_glow"]=CityArt.material(Color("59dfad"),.35,0,true)
	mats["tower_wall"]=CityArt.material(Color("b7c5c8"),.42,.22)
	mats["tower_dark"]=CityArt.material(Color("314553"),.37,.30)
	mats["tower_blue"]=CityArt.material(Color("688996"),.42,.15)
	mats["glass_deep"]=CityArt.material(Color("203f52"),.23,.58)
	mats["glass_sky"]=CityArt.material(Color("477c90"),.24,.48)
	mats["glass_slate"]=CityArt.material(Color("3f596d"),.27,.44)
	mats["hotel_cream"]=CityArt.material(Color("e6d9ba"),.75)
	mats["hotel_pink"]=CityArt.material(Color("dfb6ac"),.72)
	mats["hotel_mint"]=CityArt.material(Color("b3d4c3"),.69)
	mats["hotel_trim"]=CityArt.material(Color("80b3b5"),.48)
	mats["cream_trim"]=CityArt.material(Color("f3e1c5"),.62)
	mats["roof_tile"]=CityArt.material(Color("9a5944"),.85)
	mats["blue_roof"]=CityArt.material(Color("426b79"),.72)
	mats["lawn_path"]=CityArt.material(Color("e0c8a2"),.83)
	mats["wet_sand"]=CityArt.material(Color("bfab88"),.67)
	mats["boardwalk"]=CityArt.material(Color("ad967a"),.88)
	mats["rail"]=CityArt.material(Color("e1dcd1"),.42,.22)
	mats["port_red"]=CityArt.material(Color("a24937"),.79)
	mats["port_blue"]=CityArt.material(Color("395f82"),.73)
	mats["port_green"]=CityArt.material(Color("50705a"),.75)
	mats["port_yellow"]=CityArt.material(Color("b08c36"),.74)
	mats["runway"]=CityArt.material(Color("3b4248"),.93)
	mats["beacon"]=CityArt.material(Color("a5d8ee"),.32,0,true)
	mats["neon_pink"]=CityArt.material(Color("f3a2bd"),.34,0,true)
	for key in ["lamp","warm_glass","green_glow","beacon","neon_pink"]:
		(mats[key] as StandardMaterial3D).emission_energy_multiplier=.02

func _pbr_ground(kind:String,tint:Color,tiling:float)->StandardMaterial3D:
	var m:StandardMaterial3D=CityArt.material(tint,.92)
	var path:String="res://assets/materials/"+kind+"_"
	if ResourceLoader.exists(path+"color.jpg"):m.albedo_texture=load(path+"color.jpg")
	if ResourceLoader.exists(path+"normal.jpg"):
		m.normal_enabled=true
		m.normal_texture=load(path+"normal.jpg")
	m.normal_scale=.23
	if ResourceLoader.exists(path+"roughness.jpg"):
		m.roughness_texture=load(path+"roughness.jpg")
	m.uv1_triplanar=true
	m.uv1_world_triplanar=true
	m.uv1_scale=Vector3(tiling,tiling,tiling)
	return m

func _build_world()->void:
	_coastal_geography()
	for index in range(-2,3):
		var s:float=float(index)*PITCH
		_road_rect(Rect2(s-STREET*.5,-175,STREET,350))
		_road_rect(Rect2(-175,s-STREET*.5,346,STREET))
		for index2 in range(-2,2):
			var center:float=(float(index2)+.5)*PITCH
			for k in range(8):
				var offset:float=center-25.0+k*7
				CityArt.mesh_box(self,Vector3(s+.1,.018,offset),Vector3(.17,.012,3),mats["yellow"])
				CityArt.mesh_box(self,Vector3(offset,.02,s+.1),Vector3(3,.013,.17),mats["yellow"])
		for other in range(-2,3):
			_crosswalk(Vector3(s,0,float(other)*PITCH))
	for i in range(-2,2):
		for j in range(-2,2):
			_block((float(i)+.5)*PITCH,(float(j)+.5)*PITCH,i,j)
			if (i+j)%2==0:
				traffic_loop_centers.append(Vector3((float(i)+.5)*PITCH,0,(float(j)+.5)*PITCH))
	_add_windows()
	_build_waterfront()
	_build_airport()
	_build_port()
	_decorate()
	_street_surface_detail()
	_landmark()
	_flush_architecture()
	if mobile_batching:_batch_mobile_static_boxes()
	if desktop_batching:_batch_desktop_detail()
	_make_pedestrian_routes()

func _crosswalk(at:Vector3)->void:
	for i in range(7):
		var st:float=(float(i)-3)*2.4
		CityArt.mesh_box(self,at+Vector3(st,.036,11.2),Vector3(1.1,.018,3.6),mats["line"])
		CityArt.mesh_box(self,at+Vector3(st,.036,-11.2),Vector3(1.1,.018,3.6),mats["line"])
		CityArt.mesh_box(self,at+Vector3(11.2,.037,st),Vector3(3.6,.018,1.1),mats["line"])
		CityArt.mesh_box(self,at+Vector3(-11.2,.037,st),Vector3(3.6,.018,1.1),mats["line"])

func _block(cx:float,cz:float,i:int,j:int)->void:
	var block:=Node3D.new()
	block.name="District_%d_%d"%[i,j]
	block.position=Vector3(cx,0,cz)
	add_child(block)
	CityArt.walkable_box(block,Vector3(0,.09,0),Vector3(58.9,.18,58.9),mats["pavement"])
	for d in [-29.5,29.5]:
		CityArt.walkable_box(block,Vector3(d,.1,0),Vector3(.65,.23,59.5),mats["verge"])
		CityArt.walkable_box(block,Vector3(0,.1,d),Vector3(59.5,.23,.65),mats["verge"])
	var n:int=(i+2)*4+j+2
	if n==5:
		_parking_plaza(block)
		map_parks.append(Rect2(cx-28,cz-28,29,56))
	elif n==10:
		_park(block)
		_green_park_details(block)
		map_parks.append(Rect2(cx-28,cz-28,56,56))
	elif i>=0 and j<0:
		_build_downtown_block(block,n,i,j)
	elif i==1 and j>=0:
		_build_hotel_block(block,n,j)
	elif i<0 and j<=0:
		_build_villa_block(block,n)
	else:
		_build_market_block(block,n)
	for t in range(6):
		var side:int=t%4
		var v:float=-21.0+(float(t)/5)*43
		var pp:Vector3=Vector3(v,.21,-26.8) if side==0 else (Vector3(v,.21,26.8) if side==1 else (Vector3(-26.8,.21,v) if side==2 else Vector3(26.8,.21,v)))
		if rand.randf()<.78 and not (n==5 and pp.x>20 and pp.z>0):_palm(block,pp,rand.randf_range(5.3,7.8))
	# Keep street furniture inside sidewalk corners, never in traffic lanes.
	_street_furniture(block,Vector3(-26.5,.22,0),PI*.5,n)
	_street_furniture(block,Vector3(26.5,.22,0),-PI*.5,n+1)

func _building(parent:Node3D,base:Vector3,ht:float,variant:int)->void:
	var building:=Node3D.new()
	building.position=base
	building.name="RealArchitecturalBlock_%02d"%variant
	parent.add_child(building)
	var real_path:String=HighDetail.CORNER_BUILDING if variant%2==0 else HighDetail.CITY_BUILDING
	var real_height:float=minf(ht,28.0)
	HighDetail.add_building(building,real_path,real_height)
	# Use the actual GLB aspect ratio so the blocking wall matches the facade.
	var scale_factor:float=real_height/1.90
	var building_width:float=1.334 if variant%2==0 else 1.293
	var building_depth:float=1.198 if variant%2==0 else 1.150
	CityArt.add_collision(building,Vector3(0,real_height*.5,0),Vector3(building_width*scale_factor*.985,real_height*.99,building_depth*scale_factor*.985))
	# Scale entrance dressing with the actual approved facade, rather than placing
	# props at a fixed offset which can cut through the building or sidewalk.
	var half_width:float=building_width*scale_factor*.5
	var front_z:float=-building_depth*scale_factor*.5
	var storefronts:Array[String]=["PALM STREET","WEST COAST MARKET","COFFEE CLUB","CITY BOOKS","MARKET 24","COAST HOTEL","BEACH LIFE","FRESH MARKET","CITY MOTORS","ARCADE"]
	var sign_width:float=clampf(half_width*1.2,3.2,8.0)
	CityArt.mesh_box(building,Vector3(0,3.0,front_z-.10),Vector3(sign_width,.68,.14),mats["dark"])
	CityArt.add_text(building,storefronts[variant%storefronts.size()],Vector3(0,3.0,front_z-.19),22,Color("fff3cb"))
	# Narrow entrance platform and paired planted pots; they stay close to the facade.
	CityArt.walkable_box(building,Vector3(0,.12,front_z-.55),Vector3(minf(half_width*1.2,5.0),.20,1.0),mats["verge"])
	for side in [-1.0,1.0]:
		var pot_pos:=Vector3(side*minf(half_width*.60,4.0),.37,front_z-.65)
		CityArt.mesh_cylinder(building,pot_pos,.46,.34,.70,mats["brown"],12)
		CityArt.mesh_sphere(building,pot_pos+Vector3(0,.62,0),Vector3(.86,.92,.86),mats["leaf"])
		CityArt.add_collision(building,pot_pos+Vector3(0,.24,0),Vector3(.88,1.18,.88))

func _add_windows()->void:
	var cube:=BoxMesh.new()
	cube.size=Vector3.ONE
	for entry in [{"name":"Windows","transforms":windows,"mat":mats["blue_glass"]},{"name":"Lights","transforms":yellow_windows,"mat":mats["warm_glass"]}]:
		var multi:=MultiMesh.new()
		multi.transform_format=MultiMesh.TRANSFORM_3D
		multi.mesh=cube
		multi.instance_count=entry["transforms"].size()
		for k in range(entry["transforms"].size()):
			multi.set_instance_transform(k,entry["transforms"][k])
		var node:=MultiMeshInstance3D.new()
		node.multimesh=multi
		node.material_override=entry["mat"]
		node.name=entry["name"]
		add_child(node)

# East-side paved parking plaza gives players a safe starting area and
# driveway access, while the main city roadway remains completely clear.
func _parking_plaza(parent:Node3D)->void:
	CityArt.walkable_box(parent,Vector3(14.5,.185,13),Vector3(27.0,.028,32.0),mats["road"])
	for z in [23.0,15.0,7.0]:
		# 3.8 m wide / 8 m long bays; the aisle is open toward the road.
		CityArt.mesh_box(parent,Vector3(15.0,.208,z-2.1),Vector3(8.0,.018,.12),mats["line"])
		CityArt.mesh_box(parent,Vector3(15.0,.208,z+2.1),Vector3(8.0,.018,.12),mats["line"])
		CityArt.mesh_box(parent,Vector3(11.0,.208,z),Vector3(.12,.018,4.2),mats["line"])
	# Parkland remains on the western half of this district, away from the aisle.
	CityArt.walkable_box(parent,Vector3(-13,.24,0),Vector3(28,.09,55),mats["grass"])
	for x in [-23.0,-9.0]:
		for z in [-20.0,-6.0,8.0,21.0]:
			_tree(parent,Vector3(x,.32,z))
	CityArt.walkable_box(parent,Vector3(13,.22,-10),Vector3(24,.08,12),mats["pavement"])
	CityArt.mesh_cylinder(parent,Vector3(9,1.2,-2.5),.065,.09,2.4,mats["steel"],8)
	CityArt.mesh_box(parent,Vector3(9,2.1,-2.5),Vector3(2.4,.72,.10),mats["teal"])
	CityArt.add_text(parent,"P  PARKING",Vector3(9,2.1,-2.56),21,Color.WHITE)
	CityArt.add_collision(parent,Vector3(9,1.2,-2.5),Vector3(.18,2.4,.18))

func _park(parent:Node3D)->void:
	CityArt.walkable_box(parent,Vector3(0,.24,0),Vector3(55,.09,55),mats["grass"])
	CityArt.walkable_box(parent,Vector3(0,.3,0),Vector3(5,.06,55),mats["pavement"])
	CityArt.walkable_box(parent,Vector3(0,.31,0),Vector3(55,.06,5),mats["pavement"])
	for k in range(16):
		var x:float=-21+10.5*(k%4)
		var z:float=-21+10.5*int(k/4)
		if absf(x)<4 or absf(z)<4:continue
		_tree(parent,Vector3(x,.35,z))
	CityArt.mesh_cylinder(parent,Vector3(0,.63,0),3,3,.7,mats["cream"],24)
	CityArt.mesh_cylinder(parent,Vector3(0,1.02,0),2.55,2.55,.19,mats["blue_glass"],24)
	CityArt.add_collision(parent,Vector3(0,.76,0),Vector3(5.7,1.2,5.7))

func _tree(parent:Node3D,p:Vector3)->void:
	CityArt.mesh_cylinder(parent,p+Vector3(0,1.4,0),.22,.32,2.8,mats["wood"],7)
	CityArt.add_collision(parent,p+Vector3(0,1.45,0),Vector3(.58,2.9,.58))
	for i in range(5):
		var a:float=float(i)*TAU/5
		CityArt.mesh_sphere(parent,p+Vector3(cos(a)*.7,3.3+rand.randf(),sin(a)*.7),Vector3(2.8,2.6,2.8),mats["leaf"] if i%2==0 else mats["leaf_bright"])

func _palm(parent:Node3D,p:Vector3,h:float)->void:
	var root:=Node3D.new()
	root.position=p
	parent.add_child(root)
	var sway:float=rand.randf_range(-.40,.40)
	for seg in range(8):
		var t:float=(float(seg)+.5)/8.0
		var radius:float=lerpf(.23,.125,t)
		CityArt.mesh_cylinder(root,Vector3(sway*t*t,h*t,0),radius*.94,radius,h/8+.015,mats["wood"],10)
	var surface:=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var foliage:StandardMaterial3D=mats["palm_foliage"]
	for k in range(11):
		var a_:float=float(k)*TAU/11.0+rand.randf_range(-.18,.18)
		var axis:=Vector3(sin(a_),0,cos(a_))
		var side_axis:=Vector3(cos(a_),0,-sin(a_))
		var span:float=rand.randf_range(2.7,3.9)
		var arc:float=rand.randf_range(.55,1.15)
		var drop:float=rand.randf_range(1.05,2.05)
		for step in range(1,12):
			var t:float=float(step)/12.0
			var next_t:float=t+.065
			var stem:Vector3=Vector3(sway,h,0)+axis*span*t+Vector3.UP*(arc*sin(t*PI)-drop*t*t)
			var aft:Vector3=Vector3(sway,h,0)+axis*span*next_t+Vector3.UP*(arc*sin(next_t*PI)-drop*next_t*next_t)
			var width_:float=.08*sin(t*PI)
			for v:Vector3 in [stem-side_axis*width_,stem+side_axis*width_,aft-side_axis*width_*.8,aft-side_axis*width_*.8,stem+side_axis*width_,aft+side_axis*width_*.8]:
				surface.add_vertex(v)
			for side in [-1.0,1.0]:
				var length_:float=(.19+.85*sin(t*PI))*rand.randf_range(.88,1.05)
				var tip:Vector3=stem+side_axis*side*length_+axis*length_*.54-Vector3.UP*(.10+length_*.31)
				var mid:Vector3=stem.lerp(tip,.55)+Vector3.UP*.055
				var blade:float=.095*sin(t*PI)+.025
				for v:Vector3 in [stem,mid-axis*blade,tip,stem,tip,mid+axis*blade]:
					surface.add_vertex(v)
	surface.generate_normals()
	var leaves:=MeshInstance3D.new()
	leaves.mesh=surface.commit()
	leaves.material_override=foliage
	leaves.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(leaves)
	CityArt.mesh_sphere(root,Vector3(sway,h,0),Vector3(.46,.36,.46),mats["wood"])
	CityArt.add_collision(root,Vector3(0,h*.5,0),Vector3(.47,h,.47))

func _decorate()->void:
	for i in range(-2,3):
		for j in range(-2,3):
			var x:float=float(i)*PITCH
			var z:float=float(j)*PITCH
			_streetlight(Vector3(x+13.7,.25,z+15))
			_streetlight(Vector3(x-13.7,.25,z-15))
			if (i+j)%2==0:_bus_stop(Vector3(x+16,.2,z+23))
			if i>-2 and j<2:_traffic_light(Vector3(x+11.5,.1,z-11.5))

func _streetlight(pos:Vector3)->void:
	var root:=Node3D.new()
	root.position=pos
	var local_x:float=fposmod(pos.x+39.0,78.0)-39.0
	if local_x>0:root.rotation.y=PI
	add_child(root)
	CityArt.mesh_cylinder(root,Vector3(0,3.7,0),.075,.15,7.4,mats["steel"],8)
	CityArt.add_collision(root,Vector3(0,3.7,0),Vector3(.27,7.4,.27))
	CityArt.mesh_box(root,Vector3(1.25,7.43,0),Vector3(2.5,.095,.1),mats["steel"])
	var bulb:=CityArt.mesh_box(root,Vector3(2.34,7.32,0),Vector3(.6,.07,.4),mats["lamp"])
	bulb.add_to_group("night_emissives")
	_night_lamp_counter+=1
	# Keep mobile light count modest; all fixtures still glow at night.
	var light:=SpotLight3D.new()
	light.position=Vector3(2.34,7.18,0)
	light.rotation.x=-PI*.5
	light.spot_range=19.0
	light.spot_angle=56.0
	light.light_energy=.8
	light.light_color=Color("ffe8b0")
	light.shadow_enabled=false
	light.visible=false
	light.add_to_group("night_lights")
	root.add_child(light)

func _traffic_light(pos:Vector3)->void:
	var root:=Node3D.new()
	root.position=pos
	add_child(root)
	CityArt.mesh_cylinder(root,Vector3(0,2.75,0),.095,.12,5.5,mats["steel"])
	CityArt.add_collision(root,Vector3(0,2.75,0),Vector3(.33,5.5,.33))
	CityArt.mesh_box(root,Vector3(0,5.7,0),Vector3(.65,1.5,.65),mats["black"])
	for y in [5.28,5.72,6.16]:
		var color_:Color=Color("d63835") if y>6 else (Color("e7c24b") if y>5.5 else Color("39b968"))
		CityArt.mesh_sphere(root,Vector3(0,y,-.36),Vector3(.34,.34,.1),CityArt.material(color_,.22,0,y<5.5))

func _bus_stop(pos:Vector3)->void:
	var root:=Node3D.new()
	root.position=pos
	add_child(root)
	CityArt.mesh_box(root,Vector3(0,2.85,0),Vector3(5.3,.28,2.5),mats["brown"])
	CityArt.add_collision(root,Vector3(0,2.85,0),Vector3(5.3,.28,2.5))
	for x in [-2.4,2.4]:
		for z in [-.92,.92]:
			CityArt.mesh_box(root,Vector3(x,1.42,z),Vector3(.12,2.85,.11),mats["steel"])
			CityArt.add_collision(root,Vector3(x,1.42,z),Vector3(.22,2.85,.22))
	CityArt.mesh_box(root,Vector3(0,1.62,1),Vector3(4.8,2.3,.075),mats["blue_glass"])
	CityArt.add_collision(root,Vector3(0,1.62,1),Vector3(4.8,2.3,.13))
	CityArt.mesh_box(root,Vector3(0,.65,-.25),Vector3(3.25,.14,.57),mats["wood"])
	CityArt.add_collision(root,Vector3(0,.65,-.25),Vector3(3.25,.14,.57))
	CityArt.add_text(root,"CITY LINE",Vector3(2.43,1.8,-.68),18,Color("ffeccb"),Vector3(0,-PI/2,0))

func _background()->void:
	for k in range(24):
		var a:float=float(k)*TAU/24
		var d:float=211+rand.randf_range(4,50)
		var pos:Vector3=Vector3(cos(a)*d,0,sin(a)*d)
		var rise:float=rand.randf_range(14,65)
		CityArt.mesh_box(self,pos+Vector3(0,rise/2,0),Vector3(rand.randf_range(20,45),rise,rand.randf_range(20,45)),mats["blue"] if k%2==0 else mats["cream"])
	for n in range(22):
		var x:float=-250+n*23
		var ht:float=rand.randf_range(15,52)
		CityArt.mesh_cylinder(self,Vector3(x,ht/2,255),rand.randf_range(18,26),rand.randf_range(23,40),ht,mats["sand"],7)

func _landmark()->void:
	var root:=Node3D.new()
	root.position=Vector3(102,0,-41)
	add_child(root)
	for post in [-7.8,7.8]:
		CityArt.mesh_cylinder(root,Vector3(post,8.4,0),.2,.26,16.8,mats["steel"],9)
		CityArt.add_collision(root,Vector3(post,8.4,0),Vector3(.45,16.8,.45))
	CityArt.mesh_box(root,Vector3(0,17,0),Vector3(19.3,8.3,.5),mats["dark"])
	CityArt.add_collision(root,Vector3(0,17,0),Vector3(19.3,8.3,.5))
	CityArt.mesh_box(root,Vector3(0,17,-.3),Vector3(18.5,7.6,.13),mats["teal"])
	CityArt.add_text(root,"MIDNIGHT SALE",Vector3(0,18.6,-.43),57,Color("ffdf86"))
	CityArt.add_text(root,"COASTLINE  50% OFF",Vector3(0,16.2,-.43),32,Color.WHITE)

# Batched low-profile road details: avoid one draw call per paint stripe.
func _detail_boxes(group_name:String,transforms:Array[Transform3D],material:Material)->void:
	if transforms.is_empty():return
	var cube:=BoxMesh.new()
	cube.size=Vector3.ONE
	var mesh:=MultiMesh.new()
	mesh.transform_format=MultiMesh.TRANSFORM_3D
	mesh.mesh=cube
	mesh.instance_count=transforms.size()
	for k in range(transforms.size()):
		mesh.set_instance_transform(k,transforms[k])
	var display:=MultiMeshInstance3D.new()
	display.name=group_name
	display.multimesh=mesh
	display.material_override=material
	display.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(display)

func _street_surface_detail()->void:
	var edge_lines:Array[Transform3D]=[]
	var drains:Array[Transform3D]=[]
	var drain_slots:Array[Transform3D]=[]
	var reflective_markers:Array[Transform3D]=[]
	# White shoulder lines cover only between junction crosswalks.
	for index in range(-2,3):
		var street:float=float(index)*PITCH
		for span in range(-2,2):
			var center:float=(float(span)+.5)*PITCH
			for side in [-1.0,1.0]:
				edge_lines.append(Transform3D(Basis().scaled(Vector3(.12,.012,49.0)),Vector3(street+side*8.0,.032,center)))
				edge_lines.append(Transform3D(Basis().scaled(Vector3(49.0,.012,.12)),Vector3(center,.033,street+side*8.0)))
				for along in [-18.0,18.0]:
					var pos:=Vector3(street+side*8.65,.026,center+along)
					var pos2:=Vector3(center+along,.027,street+side*8.65)
					drains.append(Transform3D(Basis().scaled(Vector3(.48,.014,.92)),pos))
					drains.append(Transform3D(Basis().scaled(Vector3(.92,.014,.48)),pos2))
					for n in range(5):
						var offset:float=(float(n)-2.0)*.15
						drain_slots.append(Transform3D(Basis().scaled(Vector3(.40,.012,.036)),pos+Vector3(0,.012,offset)))
						drain_slots.append(Transform3D(Basis().scaled(Vector3(.036,.012,.40)),pos2+Vector3(offset,.012,0)))
			for k in range(5):
				var location:float=center-20.0+k*10.0
				reflective_markers.append(Transform3D(Basis().scaled(Vector3(.12,.025,.30)),Vector3(street+.1,.041,location)))
				reflective_markers.append(Transform3D(Basis().scaled(Vector3(.30,.025,.12)),Vector3(location,.042,street+.1)))
	_detail_boxes("RoadShoulderPaint",edge_lines,mats["line"])
	_detail_boxes("RoadsideDrainGrates",drains,mats["steel"])
	_detail_boxes("DrainSlots",drain_slots,mats["black"])
	_detail_boxes("LaneReflectors",reflective_markers,mats["yellow"])

func _street_furniture(parent:Node3D,pos:Vector3,orientation:float,variant:int)->void:
	var fixture:=Node3D.new()
	fixture.name="SidewalkFurniture_%d"%variant
	fixture.position=pos
	fixture.rotation.y=orientation
	parent.add_child(fixture)
	# Slatted seats, steel supports and a litter bin give a convincing street
	# silhouette while remaining solid and inexpensive on Android.
	for x in [-.74,.74]:
		CityArt.mesh_box(fixture,Vector3(x,.27,0),Vector3(.13,.54,.55),mats["steel"])
	for slat in range(5):
		CityArt.mesh_box(fixture,Vector3(0,.58,-.27+slat*.135),Vector3(1.95,.07,.105),mats["wood"])
	for slat in range(4):
		CityArt.mesh_box(fixture,Vector3(0,.80+slat*.13,.29),Vector3(1.95,.09,.075),mats["wood"])
	CityArt.add_collision(fixture,Vector3(0,.67,0),Vector3(1.95,1.34,.68))
	CityArt.mesh_cylinder(fixture,Vector3(1.55,.46,0),.31,.28,.91,mats["dark"],12)
	CityArt.mesh_cylinder(fixture,Vector3(1.55,.95,0),.34,.34,.11,mats["steel"],12)
	CityArt.add_collision(fixture,Vector3(1.55,.50,0),Vector3(.68,1.0,.68))
	if variant%3==0:
		CityArt.mesh_cylinder(fixture,Vector3(-1.55,1.2,0),.055,.075,2.4,mats["steel"],8)
		CityArt.mesh_box(fixture,Vector3(-1.55,2.15,0),Vector3(.64,.70,.08),mats["teal"])
		CityArt.add_text(fixture,"P",Vector3(-1.55,2.15,-.05),25,Color.WHITE)
		CityArt.add_collision(fixture,Vector3(-1.55,1.2,0),Vector3(.17,2.4,.17))

# ----- CITY GEOGRAPHY: a connected coastal metropolis; no copied game map -----
func _land_rect(rect:Rect2,mat:Material)->void:
	map_land_rects.append(rect)
	var center:=Vector3(rect.get_center().x,-.34,rect.get_center().y)
	CityArt.mesh_box(self,center,Vector3(rect.size.x,.64,rect.size.y),mat)
	CityArt.add_collision(self,center,Vector3(rect.size.x,.64,rect.size.y))

func _road_rect(rect:Rect2)->void:
	map_roads.append(rect)
	CityArt.walkable_box(self,Vector3(rect.get_center().x,-.008,rect.get_center().y),Vector3(rect.size.x,.048,rect.size.y),mats["road"])

func _coastal_geography()->void:
	# Water is visible all around the three landmasses. Bridge decks are real
	# flat collision surfaces, permitting existing non-rigidbody driving.
	var plane:=PlaneMesh.new()
	plane.size=Vector2(2900,2900)
	var water:=MeshInstance3D.new()
	water.name="OceanWithShoreFoam"
	water.mesh=plane
	water.position.y=-.69
	water.material_override=_water_material()
	water.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)
	_land_rect(Rect2(-185,-182,380,364),mats["pavement"])
	_land_rect(Rect2(-382,-109,161,218),mats["pavement"])
	_land_rect(Rect2(-12,224,180,108),mats["pavement"])
	map_districts={
		"COAST INTERNATIONAL AIRPORT":Rect2(-382,-109,161,218),
		"ATLANTIC CARGO PORT":Rect2(-12,224,180,108),
		"MARINA BEACH & BOARDWALK":Rect2(166,-182,29,364),
		"SKYLINE DISTRICT":Rect2(10,-147,137,137),
		"ART DECO BOULEVARD":Rect2(88,10,78,137),
		"PALM GARDENS":Rect2(-147,-147,137,215),
		"CENTRAL PARK":Rect2(10,10,59,59)
	}
	# Sea walls leave the west and south bridge entrances open.
	_seawall(Vector3(-184,0,-96),Vector3(1.0,1.12,172.0))
	_seawall(Vector3(-184,0,96),Vector3(1.0,1.12,172.0))
	_seawall(Vector3(5,0,-181),Vector3(378.0,1.12,1.0))
	_seawall(Vector3(-59,0,181),Vector3(251.0,1.12,1.0))
	_seawall(Vector3(143,0,181),Vector3(101.0,1.12,1.0))
	# Shoreline safety barrier lies just beyond the wet sand: the beach itself
	# is fully walkable. Low buoys make this boundary legible.
	CityArt.add_collision(self,Vector3(194.8,.9,0),Vector3(.4,2,363))
	for z in range(-170,171,20):
		var buoy:=Vector3(194.3,.29,float(z))
		_box(self,buoy,Vector3(.35,.57,.35),"port_yellow")
	_bridge(Rect2(-223,-10.6,42,21.2),true)
	_bridge(Rect2(67.4,179,21.2,48),false)

func _water_material()->ShaderMaterial:
	var shader:=Shader.new()
	shader.code="""shader_type spatial;
render_mode cull_disabled;
varying vec2 coast_pos;
float dist_box(vec2 p,vec2 center,vec2 half_size){
	vec2 d=abs(p-center)-half_size;
	return length(max(d,vec2(0.0)));
}
float hash_wave(vec2 p){
	return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);
}
float ripple_noise(vec2 p){
	vec2 i=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);
	return mix(mix(hash_wave(i),hash_wave(i+vec2(1.,0.)),f.x),mix(hash_wave(i+vec2(0.,1.)),hash_wave(i+vec2(1.,1.)),f.x),f.y);
}
void vertex(){ coast_pos=(MODEL_MATRIX*vec4(VERTEX,1.0)).xz; }
void fragment(){
	float d=min(dist_box(coast_pos,vec2(5.,0.),vec2(190.,182.)),
		min(dist_box(coast_pos,vec2(-301.5,0.),vec2(80.5,109.)),
			dist_box(coast_pos,vec2(78.,278.),vec2(90.,54.))));
	// Warped, irregular parallel wave crests break up the former grid.
	float wind=ripple_noise(coast_pos*.045+vec2(TIME*.023,-TIME*.012));
	float crest=sin(dot(coast_pos,vec2(.16,.34))+wind*5.3-TIME*.69);
	float secondary=sin(dot(coast_pos,vec2(-.29,.21))+wind*3.7+TIME*.47);
	float ripple=(crest*.65+secondary*.35)*.028;
	float shallow=exp(-d*.035);
	vec3 sea=mix(vec3(.018,.085,.13),vec3(.035,.21,.22),shallow);
	float foam=pow(max(0.,sin(d*.91-TIME*.68+wind*4.)),10.)*exp(-d*.42)*.26;
	ALBEDO=mix(sea*(.96+ripple*1.1),vec3(.38,.53,.53),foam);
	ROUGHNESS=.38;
	SPECULAR=.43;
	NORMAL=normalize(NORMAL+vec3(ripple*.18,0.,ripple*.13));
}
"""
	var mat:=ShaderMaterial.new()
	mat.shader=shader
	return mat

func _seawall(pos:Vector3,dims:Vector3)->void:
	_box(self,pos+Vector3(0,dims.y*.5,0),dims,"concrete")
	_box(self,pos+Vector3(0,dims.y+.05,0),Vector3(dims.x+.14,.18,dims.z+.14),"rail")
	CityArt.add_collision(self,pos+Vector3(0,dims.y*.5,0),dims)

func _bridge(rect:Rect2,horizontal:bool)->void:
	var center:=rect.get_center()
	var base:=Vector3(center.x,-.27,center.y)
	var deck:=Vector3(rect.size.x,.5,rect.size.y)
	map_land_rects.append(rect)
	CityArt.mesh_box(self,base,deck,mats["concrete"])
	CityArt.add_collision(self,base,deck)
	_road_rect(rect.grow_individual(0,-1.7,0,-1.7) if horizontal else rect.grow_individual(-1.7,0,-1.7,0))
	var length_:float=rect.size.x if horizontal else rect.size.y
	var half_width:float=(rect.size.y if horizontal else rect.size.x)*.5
	for side in [-1.0,1.0]:
		var rail_pos:=Vector3(center.x,.85,center.y+side*(half_width-.3)) if horizontal else Vector3(center.x+side*(half_width-.3),.85,center.y)
		var rail_dim:=Vector3(length_,.18,.22) if horizontal else Vector3(.22,.18,length_)
		_box(self,rail_pos,rail_dim,"rail")
		CityArt.add_collision(self,rail_pos-Vector3(0,.20,0),Vector3(length_,1.5,.28) if horizontal else Vector3(.28,1.5,length_))
		for k in range(6):
			var t:float=(float(k)/5.0-.5)*length_
			var pp:=rail_pos+Vector3(t,-.4,0) if horizontal else rail_pos+Vector3(0,-.4,t)
			_box(self,pp,Vector3(.23,1,.23),"steel")
	# Arched bridge superstructure framing the skyline; overhead clearance 9m.
	for t in [-length_*.29,length_*.29]:
		var p:=Vector3(center.x+t,0,center.y) if horizontal else Vector3(center.x,0,center.y+t)
		for side in [-1.0,1.0]:
			var foot:=p+Vector3(0,0,side*(half_width-.5)) if horizontal else p+Vector3(side*(half_width-.5),0,0)
			_box(self,foot+Vector3(0,5.2,0),Vector3(.48,10.4,.48),"steel")
			CityArt.add_collision(self,foot+Vector3(0,5.2,0),Vector3(.48,10.4,.48))
			_box(self,foot+Vector3(0,-1.65,0),Vector3(1.9,2.7,1.9),"concrete")
		_box(self,p+Vector3(0,10.25,0),Vector3(.46,.38,2*half_width) if horizontal else Vector3(2*half_width,.38,.46),"steel")
	for k in range(1,6):
		var t:float=(float(k)/6-.5)*length_
		var pp:=Vector3(center.x+t,.035,center.y) if horizontal else Vector3(center.x,.035,center.y+t)
		_box(self,pp,Vector3(3.2,.02,.13) if horizontal else Vector3(.13,.02,3.2),"yellow")

func district_name_at(pos:Vector3)->String:
	var p:=Vector2(pos.x,pos.z)
	for label in map_districts:
		if (map_districts[label] as Rect2).has_point(p):return str(label)
	if p.x < -180 and absf(p.y)<11:return "WEST BAY BRIDGE"
	if p.y > 178 and absf(p.x-78)<11:return "HARBOR CAUSEWAY"
	return "COASTLINE CITY"

# CityArt collision bodies remain individual, but visual facade components are
# packed into MultiMeshes per material, dramatically reducing Android draws.
func _box(parent:Node3D,pos:Vector3,dims:Vector3,mat_key:String,rotation_:Vector3=Vector3.ZERO)->void:
	if not _batched_architecture.has(mat_key):
		_batched_architecture[mat_key]=[]
	var local:=Transform3D(Basis.from_euler(rotation_)*Basis.from_scale(dims),pos)
	(_batched_architecture[mat_key] as Array).append(parent.global_transform*local)

# Batch the visible terrain exactly as before; physics remains independent.
func _terrain_box(parent:Node3D,pos:Vector3,dims:Vector3,mat_key:String)->void:
	_box(parent,pos,dims,mat_key)
	CityArt.add_walkable_surface(parent,pos,dims)

func _flush_architecture()->void:
	if mobile_batching:
		var groups:Dictionary={}
		for key:Variant in _batched_architecture:
			for xf:Transform3D in _batched_architecture[key]:
				var cell:=Vector2i(floori(xf.origin.x/78.0),floori(xf.origin.z/78.0))
				var unique:String=str(key)+"_"+str(cell.x)+"_"+str(cell.y)
				if not groups.has(unique):groups[unique]={"mat":key,"items":[]}
				(groups[unique]["items"] as Array).append(xf)
		for unique:String in groups:
			var key:String=str(groups[unique]["mat"])
			var instances:Array=groups[unique]["items"]
			var geo:=_mobile_box_batch("CityBatched_"+unique,instances,mats[key],GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if key in ["glass_sky","glass_deep","glass_slate","warm_glass","lamp","beacon","neon_pink","green_glow","line","yellow"] else GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
			if key in ["warm_glass","lamp","beacon","neon_pink","green_glow"]:geo.add_to_group("night_emissives")
		_batched_architecture.clear()
		return
	var cube:=BoxMesh.new()
	cube.size=Vector3.ONE
	for key in _batched_architecture:
		var instances:Array=_batched_architecture[key]
		if instances.is_empty():continue
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=cube
		mm.instance_count=instances.size()
		for index in range(instances.size()):
			mm.set_instance_transform(index,instances[index])
		var geo:=MultiMeshInstance3D.new()
		geo.name="CityBatched_"+str(key)
		geo.multimesh=mm
		geo.material_override=mats[key]
		if key in ["glass_sky","glass_deep","glass_slate","warm_glass","lamp","beacon","neon_pink","green_glow","line","yellow"]:
			geo.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if key in ["warm_glass","lamp","beacon","neon_pink","green_glow"]:
			geo.add_to_group("night_emissives")
		add_child(geo)
	_batched_architecture.clear()

func _mobile_box_batch(label:String,instances:Array,mat:Material,shadow:int)->MultiMeshInstance3D:
	var cube:=BoxMesh.new()
	cube.size=Vector3.ONE
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.mesh=cube
	mm.instance_count=instances.size()
	for i:int in range(instances.size()):mm.set_instance_transform(i,instances[i])
	var geo:=MultiMeshInstance3D.new()
	geo.name=label
	geo.multimesh=mm
	geo.material_override=mat
	geo.cast_shadow=shadow
	add_child(geo)
	return geo

func _batch_mobile_static_boxes()->void:
	# Static geometry only. Same transform, dimensions, material, colliders.
	var groups:Dictionary={}
	for n:Node in find_children("*","MeshInstance3D",true,false):
		var mi:=n as MeshInstance3D
		if not mi.mesh is BoxMesh or mi.material_override==null or not mi.visible or mi.get_child_count()>0 or not mi.get_groups().is_empty():continue
		var dims:Vector3=(mi.mesh as BoxMesh).size
		if maxf(dims.x,maxf(dims.y,dims.z))>48.0:continue
		var pos:Vector3=mi.global_position
		var key:String=str(mi.material_override.get_instance_id())+"_"+str(mi.cast_shadow)+"_"+str(floori(pos.x/78.0))+"_"+str(floori(pos.z/78.0))
		if not groups.has(key):groups[key]={"mat":mi.material_override,"shadow":mi.cast_shadow,"transforms":[],"nodes":[]}
		(groups[key]["transforms"] as Array).append(mi.global_transform*Transform3D(Basis.from_scale(dims),Vector3.ZERO))
		(groups[key]["nodes"] as Array).append(mi)
	for key:String in groups:
		var entry:Dictionary=groups[key]
		var nodes:Array=entry["nodes"]
		if nodes.size()<3:continue
		_mobile_box_batch("MobileStatic_"+key,entry["transforms"],entry["mat"],entry["shadow"])
		mobile_batch_count+=1
		mobile_batched_boxes+=nodes.size()
		for n:Node in nodes:n.free()

# Spatially batch the exact existing static geometry: every cylinder segment,
# palm frond and sphere remains at its original mesh resolution and transform.
# Collect no collision or animated geometry. Keep opaque materials, shadows,
# world-coordinate UVs and individual chunk bounds for camera frustum culling.
func _batch_desktop_detail()->void:
	var merged:Dictionary={}
	var instanced:Dictionary={}
	for n:Node in find_children("*","MeshInstance3D",true,false):
		var mi:=n as MeshInstance3D
		if mi.mesh==null or not mi.visible or mi.get_child_count()>0 or not mi.get_groups().is_empty():continue
		var mat:=mi.material_override as BaseMaterial3D
		if mat==null or mat.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED:continue
		if not (mi.mesh is SphereMesh or mi.mesh is CylinderMesh or (mi.mesh is ArrayMesh and mat==mats["palm_foliage"])):continue
		if mi.mesh.get_surface_count()!=1:continue
		if mi.mesh is ArrayMesh and (mi.mesh as ArrayMesh).surface_get_primitive_type(0)!=Mesh.PRIMITIVE_TRIANGLES:continue
		var xf:Transform3D=global_transform.affine_inverse()*mi.global_transform
		var cell:=Vector2i(floori(xf.origin.x/78.0),floori(xf.origin.z/78.0))
		var key:String="%s/%s/%s/%s/%s/%s"%[mat.get_instance_id(),mi.cast_shadow,mi.layers,mi.gi_mode,cell.x,cell.y]
		if mi.mesh is SphereMesh:
			# All exact radius/height/radial/ring/hemisphere combinations use
			# their original mesh. Nonuniform instance scale preserves the
			# original tree ellipsoid rather than regenerating its vertices.
			var sphere:=mi.mesh as SphereMesh
			key+="/sphere/%s/%s/%s/%s/%s"%[sphere.radius,sphere.height,sphere.radial_segments,sphere.rings,sphere.is_hemisphere]
			if not instanced.has(key):instanced[key]={"mesh":mi.mesh,"mat":mat,"shadow":mi.cast_shadow,"layers":mi.layers,"gi":mi.gi_mode,"items":[],"nodes":[]}
			(instanced[key]["items"] as Array).append(xf)
			(instanced[key]["nodes"] as Array).append(mi)
		elif mi.mesh is CylinderMesh or (mi.mesh is ArrayMesh and mat==mats["palm_foliage"]):
			# SurfaceTool's normal transform is correct for unit bases only;
			# leave any nonuniformly scaled unique mesh untouched.
			var sc:Vector3=xf.basis.get_scale()
			if not sc.is_equal_approx(Vector3.ONE) or xf.basis.determinant()<0.99:continue
			var format_key:String=""
			for a:Variant in mi.mesh.surface_get_arrays(0):
				format_key+="1" if a!=null and a.size()>0 else "0"
			key+="/surface/"+format_key
			if not merged.has(key):merged[key]={"mat":mat,"shadow":mi.cast_shadow,"layers":mi.layers,"gi":mi.gi_mode,"items":[],"nodes":[]}
			(merged[key]["items"] as Array).append(xf)
			(merged[key]["nodes"] as Array).append(mi)
	for key:String in instanced:
		var entry:Dictionary=instanced[key]
		var nodes:Array=entry["nodes"]
		if nodes.size()<2:continue
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=entry["mesh"]
		mm.instance_count=nodes.size()
		for i:int in range(nodes.size()):mm.set_instance_transform(i,entry["items"][i])
		var geo:=MultiMeshInstance3D.new()
		geo.name="DesktopFoliageInstances"
		geo.multimesh=mm
		geo.material_override=entry["mat"]
		geo.cast_shadow=entry["shadow"]
		geo.layers=entry["layers"]
		geo.gi_mode=entry["gi"]
		add_child(geo)
		desktop_batched_shapes+=nodes.size()
		desktop_detail_batches+=1
		for n:Node in nodes:n.free()
	for key:String in merged:
		var entry:Dictionary=merged[key]
		var nodes:Array=entry["nodes"]
		if nodes.size()<3:continue
		var surface:=SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i:int in range(nodes.size()):
			surface.append_from((nodes[i] as MeshInstance3D).mesh,0,entry["items"][i])
		var mesh:=surface.commit()
		if mesh==null or mesh.get_surface_count()!=1:continue
		var geo:=MeshInstance3D.new()
		geo.name="DesktopStaticDetail"
		geo.mesh=mesh
		geo.material_override=entry["mat"]
		geo.cast_shadow=entry["shadow"]
		geo.layers=entry["layers"]
		geo.gi_mode=entry["gi"]
		add_child(geo)
		desktop_batched_shapes+=nodes.size()
		desktop_detail_batches+=1
		for n:Node in nodes:n.free()


func _solid_box(parent:Node3D,pos:Vector3,dims:Vector3,key:String)->void:
	_box(parent,pos,dims,key)
	CityArt.add_collision(parent,pos,dims)

func _front_text(parent:Node3D,words:String,p:Vector3,size_:int,color_:Color)->void:
	CityArt.add_text(parent,words,p,size_,color_)

func _facade_windows(root:Node3D,w:float,d:float,bottom:float,stories:int,story_ht:float,variant:int)->void:
	var cols:int=maxi(3,int(w/2.5))
	var rows_side:int=maxi(3,int(d/2.5))
	for floor_ in range(stories):
		var y:float=bottom+(float(floor_)+.5)*story_ht
		for side in [-1.0,1.0]:
			for col in range(cols):
				var x:float=(float(col)+.5)/float(cols)*w-w*.5
				var k:String="warm_glass" if (floor_*5+col*7+variant+int(side))%11==0 else ("glass_deep" if (col+variant)%3==0 else "glass_sky")
				_box(root,Vector3(x,y,side*(d*.5+.04)),Vector3(w/float(cols)*.73,story_ht*.71,.095),k)
			for col in range(rows_side):
				var z:float=(float(col)+.5)/float(rows_side)*d-d*.5
				var k:String="warm_glass" if (floor_*7+col*3+variant)%13==0 else ("glass_slate" if side<0 else "glass_sky")
				_box(root,Vector3(side*(w*.5+.04),y,z),Vector3(.095,story_ht*.71,d/float(rows_side)*.72),k)
		if floor_%3==0:
			_box(root,Vector3(0,y-story_ht*.43,0),Vector3(w+.19,.15,d+.19),"tower_wall")

func _tower(parent:Node3D,position_:Vector3,w:float,d:float,h:float,variant:int)->void:
	var tower:=Node3D.new()
	tower.name="SkylineTower_%d"%variant
	tower.position=position_
	parent.add_child(tower)
	var facade:String="tower_wall" if variant%3==0 else ("tower_dark" if variant%3==1 else "tower_blue")
	var podium_height:float=5.0
	_solid_box(tower,Vector3(0,podium_height*.5,0),Vector3(w+2.0,podium_height,d+2.0),"tower_wall")
	_solid_box(tower,Vector3(0,(h-podium_height)*.5+podium_height,0),Vector3(w,h-podium_height,d),facade)
	_facade_windows(tower,w,d,5.0,int((h-5.0)/2.9),2.9,variant)
	# Detailed retail glazing and framed entrance strips around the podium.
	for side in [-1.0,1.0]:
		for k in range(4):
			var x:float=(float(k)-1.5)*(w/4)
			_box(tower,Vector3(x,2.1,side*(d*.5+1.04)),Vector3(w*.20,2.55,.12),"glass_deep")
		_box(tower,Vector3(0,4.43,side*(d*.5+1.6)),Vector3(w+1.8,.28,1.2),"steel")
	for x in [-w*.5+.15,w*.5-.15]:
		for z in [-d*.5+.15,d*.5-.15]:
			_box(tower,Vector3(x,h*.5,z),Vector3(.33,h,.33),"cream_trim" if variant%2==0 else "steel")
	_box(tower,Vector3(0,h+.25,0),Vector3(w+.35,.5,d+.35),"tower_wall")
	# Different roof silhouettes: tiered crown, glazing cube or service plant.
	if variant%3==0:
		_solid_box(tower,Vector3(0,h+2.0,0),Vector3(w*.65,3.8,d*.64),"tower_dark")
		_box(tower,Vector3(0,h+4.1,0),Vector3(w*.70,.45,d*.69),"rail")
	elif variant%3==1:
		_solid_box(tower,Vector3(1,h+2.0,0),Vector3(w*.58,3.8,d*.60),"glass_sky")
		_box(tower,Vector3(0,h+6,0),Vector3(.32,5,.32),"steel")
		_box(tower,Vector3(0,h+8.6,0),Vector3(.55,.36,.55),"beacon")
	else:
		_box(tower,Vector3(0,h+1.4,0),Vector3(w*.48,2.8,d*.4),"dark")
		for n in range(3):
			_box(tower,Vector3(float(n)-1.0,h+.6,d*.26),Vector3(.72,1.2,1.1),"steel")
	var names:Array[String]=["ATLANTIC BANK","BAY EXCHANGE","CORAL MEDIA","SEABREEZE CENTER","HARBOR TOWER","OCEANIC GROUP"]
	_front_text(tower,names[variant%names.size()],Vector3(0,3.6,d*.5+1.10),29,Color("e5ebee"))

func _build_downtown_block(block:Node3D,n:int,i:int,j:int)->void:
	# Different combinations of narrow and wider towers, with a public plaza
	# between them. Heights remain well within the camera's draw distance.
	for b in range(3):
		var p:=Vector3(-13.7,.22,-13.7) if b==0 else (Vector3(13.7,.22,-10.5) if b==1 else Vector3(-10.8,.22,13.5))
		var ht:float=33.0+float((n*11+b*13)%38)
		_tower(block,p,15.0+float((n+b)%3)*1.5,15.4+float((n+b*2)%3)*1.6,ht,n*4+b)
	_solid_box(block,Vector3(14,.41,14),Vector3(17,.4,17),"concrete")
	for t in [-6.0,6.0]:
		_box(block,Vector3(14+t,.92,20.0),Vector3(1.5,1.1,1.5),"concrete")
		_tree(block,Vector3(14+t,1.46,20.0))
	_box(block,Vector3(14,.7,13),Vector3(4.8,.6,4.8),"steel")
	_box(block,Vector3(14,1.04,13),Vector3(4.3,.09,4.3),"glass_sky")

func _hotel(parent:Node3D,position_:Vector3,n:int)->void:
	var h:=Node3D.new()
	h.name="ArtDecoHotel_%d"%n
	h.position=position_
	h.rotation.y=PI*.5
	parent.add_child(h)
	var main_key:String=["hotel_cream","hotel_pink","hotel_mint"][n%3]
	var w:float=22.0
	var d:float=16.0
	var height_:float=13.0+float(n%3)*3.0
	_solid_box(h,Vector3(0,height_*.5,0),Vector3(w,height_,d),main_key)
	# Soft corner towers, tiered setbacks, horizontal eyebrows and vertical fins.
	for side in [-1.0,1.0]:
		CityArt.mesh_cylinder(h,Vector3(side*(w*.5-1.25),height_*.5,d*.5-1.5),1.75,1.75,height_,mats[main_key],20)
		CityArt.add_collision(h,Vector3(side*(w*.5-1.25),height_*.5,d*.5-1.5),Vector3(2.7,height_,2.7))
	_box(h,Vector3(0,height_+.2,0),Vector3(w+1.1,.47,d+.8),"cream_trim")
	_solid_box(h,Vector3(0,height_+1.0,0),Vector3(w*.66,1.8,d*.70),main_key)
	_box(h,Vector3(0,height_+2.1,0),Vector3(w*.7,.24,d*.73),"hotel_trim")
	var levels:int=int((height_-3.4)/2.7)
	for level in range(levels):
		var y:float=4.55+float(level)*2.7
		for col in range(7):
			var x:float=(float(col)-3.0)*2.65
			var mat_key:String="warm_glass" if (level+col+n)%7==0 else "glass_slate"
			_box(h,Vector3(x,y,d*.5+.09),Vector3(1.75,1.55,.12),mat_key)
			_box(h,Vector3(x,y+1.0,d*.5+.24),Vector3(2.18,.16,.42),"cream_trim")
			_box(h,Vector3(x,y,-d*.5-.05),Vector3(1.75,1.55,.10),mat_key)
		for side in [-1.0,1.0]:
			for col in range(5):
				var z:float=(float(col)-2)*2.6
				_box(h,Vector3(side*(w*.5+.06),y,z),Vector3(.12,1.55,1.65),"glass_slate")
		_box(h,Vector3(0,y+.95,d*.5+.17),Vector3(w-1.1,.12,.35),"hotel_trim")
	for x in [-2.45,0.0,2.45]:
		_box(h,Vector3(x,height_*.56,d*.5+.19),Vector3(.27,height_*.84,.35),"cream_trim")
	_box(h,Vector3(0,2.0,d*.5+.10),Vector3(4.35,3.3,.16),"glass_deep")
	_box(h,Vector3(0,3.2,d*.5+1.0),Vector3(6.8,.38,2.2),"hotel_trim")
	_box(h,Vector3(0,3.37,d*.5+2.14),Vector3(6.9,.11,.14),"neon_pink" if n%2==0 else "beacon")
	var names:Array[String]=["THE BELMAR","PALM TERRACE","CORAL HOTEL","BAY VISTA","SEASIDE SUITES","SUNSET INN"]
	_front_text(h,names[n%names.size()],Vector3(0,height_+2.45,d*.34+.2),39,Color("fff4ce"))
	_front_text(h,"HOTEL  •  CAFE",Vector3(0,2.85,d*.5+.24),22,Color("f5e7d1"))
	# Cloth awnings at both sides of the entrance.
	for side in [-1.0,1.0]:
		_box(h,Vector3(side*7.1,3.0,d*.5+.82),Vector3(4.7,.16,1.9),"hotel_trim",Vector3(-.17,0,0))
		_box(h,Vector3(side*7.1,2.2,d*.5+.10),Vector3(4.4,1.65,.14),"glass_deep")

func _build_hotel_block(block:Node3D,n:int,j:int)->void:
	_hotel(block,Vector3(11,.22,-14),n)
	_hotel(block,Vector3(11,.22,14),n+1)
	# Terraces west of the hotels leave a clear path through the block.
	_terrain_box(block,Vector3(-15,.22,0),Vector3(19,.12,43),"lawn_path")
	for z in [-18.0,-5.0,8.0,20.0]:
		_cafe_table(block,Vector3(-17,.28,z),n+int(z))

func _cafe_table(parent:Node3D,pos:Vector3,variant:int)->void:
	_box(parent,pos+Vector3(0,.8,0),Vector3(1.25,.10,1.25),"wood")
	_solid_box(parent,pos+Vector3(0,.4,0),Vector3(.3,.8,.3),"steel")
	for side in [-1.0,1.0]:
		_solid_box(parent,pos+Vector3(side*.95,.44,0),Vector3(.55,.85,.58),"wood")
	CityArt.mesh_cylinder(parent,pos+Vector3(0,1.55,0),.045,.045,3.1,mats["steel"],8)
	CityArt.mesh_cylinder(parent,pos+Vector3(0,2.9,0),.1,1.45,.62,mats["hotel_trim"] if variant%2==0 else mats["hotel_pink"],16)

func _villa(parent:Node3D,pos:Vector3,n:int)->void:
	var h:=Node3D.new()
	h.name="GardenVilla_%d"%n
	h.position=pos
	parent.add_child(h)
	var w:float=12.8
	var d:float=10.2
	var ht:float=5.5+float(n%2)*2.4
	_solid_box(h,Vector3(0,ht*.5,0),Vector3(w,ht,d),"hotel_cream" if n%2==0 else "hotel_mint")
	var roof_height:float=2.1
	for side in [-1.0,1.0]:
		_box(h,Vector3(side*w*.25,ht+roof_height*.5,0),Vector3(w*.55,.31,d+1.1),"roof_tile" if n%3!=0 else "blue_roof",Vector3(0,0,-side*.31))
	_box(h,Vector3(0,ht+roof_height*.87,0),Vector3(.28,.30,d+1.16),"roof_tile")
	for col in [-3.7,3.7]:
		_box(h,Vector3(col,2.1,d*.5+.07),Vector3(2.25,1.65,.12),"glass_slate")
		_box(h,Vector3(col,1.1,d*.5+.20),Vector3(2.55,.18,.45),"cream_trim")
	if ht>6:
		_box(h,Vector3(0,ht-1.7,d*.5+.08),Vector3(4.7,1.8,.14),"glass_sky")
		_box(h,Vector3(0,ht-2.8,d*.5+.65),Vector3(5.3,.20,1.3),"cream_trim")
	_box(h,Vector3(0,1.25,d*.5+.07),Vector3(1.45,2.4,.13),"wood")
	_terrain_box(h,Vector3(0,.12,d*.5+1.4),Vector3(3.0,.25,2.6),"concrete")
	_box(h,Vector3(0,2.62,d*.5+.95),Vector3(3.3,.18,1.8),"blue_roof")
	for side in [-1.0,1.0]:
		_box(h,Vector3(side*(w*.5+.06),2.3,0),Vector3(.12,1.65,2.5),"glass_sky")

func _build_villa_block(block:Node3D,n:int)->void:
	_terrain_box(block,Vector3(0,.22,0),Vector3(52.0,.12,52.0),"grass")
	map_parks.append(Rect2(block.position.x-26,block.position.z-26,52,52))
	_terrain_box(block,Vector3(0,.30,0),Vector3(5,.08,53),"lawn_path")
	_terrain_box(block,Vector3(0,.30,0),Vector3(53,.08,5),"lawn_path")
	for b in range(4):
		var p:=Vector3(-14.0 if b%2==0 else 14.0,.20,-13.5 if b<2 else 13.5)
		_villa(block,p,n*4+b)
		var x:float=p.x+(-7.8 if p.x<0 else 7.8)
		_tree(block,Vector3(x,.3,p.z+5.8))
	for p in [Vector3(-8,.3,-23),Vector3(8,.3,23),Vector3(-23,.3,5),Vector3(23,.3,-5)]:
		_box(block,p,Vector3(3.5,.40,1.4),"leaf")

func _build_market_block(block:Node3D,n:int)->void:
	for b in range(4):
		# Real approved architectural models on some corners, new mixed-use
		# midrises with ground floor shops elsewhere.
		var p:=Vector3(-14.5 if b%2==0 else 14.5,.22,-14.5 if b<2 else 14.5)
		if b==0 or b==3:
			_building(block,p,19+float((n+b)%7),n*4+b)
		else:
			_tower(block,p,14.0,14.0,16.0+float((n+b)%6),n*4+b)
	_terrain_box(block,Vector3(0,.28,0),Vector3(5.0,.1,52.0),"lawn_path")

func _green_park_details(parent:Node3D)->void:
	# Running paths, landscaped planters, and an ornamental fountain.
	for side in [-1.0,1.0]:
		_terrain_box(parent,Vector3(side*23,.34,0),Vector3(2.2,.07,47),"lawn_path")
		_terrain_box(parent,Vector3(0,.34,side*23),Vector3(47,.07,2.2),"lawn_path")
		for z in [-15.0,15.0]:
			_box(parent,Vector3(side*18,.66,z),Vector3(3.5,.65,1.4),"leaf")
	CityArt.mesh_cylinder(parent,Vector3(0,1.12,0),.48,.68,1.4,mats["cream"],18)
	CityArt.mesh_cylinder(parent,Vector3(0,1.81,0),1.08,1.25,.20,mats["steel"],20)
	CityArt.mesh_cylinder(parent,Vector3(0,2.09,0),.22,.14,.56,mats["glass_sky"],14)

func _build_waterfront()->void:
	# The east edge is the public beach, not another ring of generic blocks.
	_terrain_box(self,Vector3(184.9,.012,0),Vector3(19.5,.065,362),"sand")
	_terrain_box(self,Vector3(192.8,.054,0),Vector3(4.0,.035,362),"wet_sand")
	_terrain_box(self,Vector3(170.9,.10,0),Vector3(9.2,.22,360),"boardwalk")
	map_beaches.append(Rect2(176,-181,19,362))
	# Curved-looking dunes/soft landscaping clusters at the beach ends.
	for z in [-164.0,158.0]:
		for k in range(5):
			CityArt.mesh_sphere(self,Vector3(181.0+float(k%2)*6.0,.25,z+float(k)*3),Vector3(4.7,.65,5.5),mats["sand"])
	for k in range(12):
		var z:float=-167.0+float(k)*30.0
		_palm(self,Vector3(174.0,.20,z),7.0+float(k%3)*.7)
		# Boardwalk slats and curb detail. Fixtures do not extend onto road.
		_box(self,Vector3(166.7,.225,z),Vector3(.13,.02,28),"line")
		_box(self,Vector3(175.0,.22,z),Vector3(.18,.02,28),"cream_trim")
		if k%2==0:
			_streetlight(Vector3(167.8,.22,z-5.0))
			_street_furniture(self,Vector3(171.9,.25,z+6.0),PI*.5,k)
	for k in range(9):
		var z:float=-141+float(k)*34.0
		_beach_umbrella(Vector3(184.5,.1,z),k)
		_beach_umbrella(Vector3(189.1,.1,z+8),k+1)
	for z in [-104.0,90.0]:
		_lifeguard(Vector3(187,.12,z))
	# Beach volleyball court, clearly a non-traffic space.
	for x in [180.1,189.9]:
		_box(self,Vector3(x,.092,35),Vector3(.10,.02,16),"cream_trim")
	for z in [27.0,43.0]:
		_box(self,Vector3(185,.092,z),Vector3(9.9,.02,.1),"cream_trim")
	for x in [179.9,190.1]:
		_solid_box(self,Vector3(x,1.4,35),Vector3(.09,2.8,.09),"steel")
	for z in range(9):
		_box(self,Vector3(180.5+float(z)*1.1,2.18,35),Vector3(.055,.68,.06),"cream_trim")
	for y in [1.85,2.18,2.51]:
		_box(self,Vector3(185,y,35),Vector3(10.2,.05,.055),"cream_trim")
	# Promenade entry gateway and route identification.
	_box(self,Vector3(170.7,3.3,-10),Vector3(6.8,.78,.32),"teal")
	for side in [-1.0,1.0]:
		_solid_box(self,Vector3(170.7+side*3.15,1.65,-10),Vector3(.18,3.3,.18),"steel")
	_front_text(self,"MARINA BEACH",Vector3(170.7,3.3,-9.81),38,Color("fff1d6"))

func _beach_umbrella(pos:Vector3,variant:int)->void:
	var key:String=["hotel_trim","port_red","cream_trim","port_yellow"][variant%4]
	CityArt.mesh_cylinder(self,pos+Vector3(0,1.23,0),.036,.043,2.45,mats["steel"],7)
	CityArt.mesh_cylinder(self,pos+Vector3(0,2.3,0),.1,1.55,.67,mats[key],16)
	for side in [-1.0,1.0]:
		var chair:=pos+Vector3(side*.77,.28,.78)
		_box(self,chair,Vector3(.60,.11,1.65),"rail")
		_box(self,chair+Vector3(0,.24,.46),Vector3(.60,.10,.72),"hotel_trim",Vector3(.70,0,0))

func _lifeguard(pos:Vector3)->void:
	var hut:=Node3D.new()
	hut.position=pos
	hut.rotation.y=-PI*.5
	hut.name="BeachLifeguard"
	add_child(hut)
	for side in [-1.0,1.0]:
		for z in [-1.4,1.4]:
			_solid_box(hut,Vector3(side*1.6,.7,z),Vector3(.22,1.4,.22),"wood")
	_solid_box(hut,Vector3(0,2.25,0),Vector3(3.4,2.0,3.0),"hotel_mint")
	_box(hut,Vector3(0,3.45,0),Vector3(4.2,.32,3.65),"port_red")
	_box(hut,Vector3(0,2.65,1.53),Vector3(2.65,.85,.12),"glass_sky")
	_terrain_box(hut,Vector3(0,1.26,2.0),Vector3(3.8,.2,1.10),"boardwalk")
	for k in range(5):
		_box(hut,Vector3(0,float(k)*.25,3.3-float(k)*.28),Vector3(1.1,.12,.28),"wood")
	_front_text(hut,"LIFE GUARD",Vector3(0,3.35,1.58),24,Color("fff9e4"))

func _build_airport()->void:
	# Airport island spans 161x218m. Civilian terminal, runway, taxiway,
	# service apron and bridge approach are all drivable and have geometry.
	_road_rect(Rect2(-185,-9,14,18))
	_road_rect(Rect2(-270,-9,49,18))
	_road_rect(Rect2(-273,-92,16,184))
	_road_rect(Rect2(-309,-88,12,176))
	_road_rect(Rect2(-337,-9,40,18))
	_terrain_box(self,Vector3(-335,.027,0),Vector3(22,.065,190),"runway")
	map_roads.append(Rect2(-346,-95,22,190))
	for z in range(-75,76,12):
		_box(self,Vector3(-335,.067,float(z)),Vector3(.55,.02,5.7),"line")
	for side in [-1.0,1.0]:
		var x:float=-335+side*10.45
		_box(self,Vector3(x,.065,0),Vector3(.28,.025,186),"line")
		for z in range(-92,93,12):
			_box(self,Vector3(x+side*.44,.16,float(z)),Vector3(.23,.20,.23),"beacon")
		for k in range(8):
			_box(self,Vector3(-335+(float(k)-3.5)*2.25,.075,side*87.5),Vector3(1.55,.025,5.3),"line")
		CityArt.add_text(self,"18" if side<0 else "36",Vector3(-335,.08,side*80.0),150,Color.WHITE,Vector3(-PI*.5,0 if side>0 else PI,0))
	_terrain_box(self,Vector3(-296,.033,49),Vector3(26,.07,78),"runway")
	_box(self,Vector3(-296,.066,49),Vector3(.18,.027,75),"yellow")
	var terminal:=Node3D.new()
	terminal.position=Vector3(-241,.08,-45)
	terminal.name="InternationalTerminal"
	add_child(terminal)
	_solid_box(terminal,Vector3(0,3.9,0),Vector3(27.8,7.8,35.0),"tower_wall")
	for z in [-11.0,-3.7,3.7,11.0]:
		_box(terminal,Vector3(-14.0,3.15,z),Vector3(.14,4.8,6.7),"glass_sky")
		_box(terminal,Vector3(14.0,3.15,z),Vector3(.14,4.8,6.7),"glass_deep")
		for x in [-8.0,0.0,8.0]:
			_box(terminal,Vector3(x,3.1,17.56),Vector3(7.35,4.8,.12),"glass_sky")
	_box(terminal,Vector3(0,7.98,0),Vector3(30.0,.42,37.0),"cream_trim")
	_box(terminal,Vector3(0,6.28,18.7),Vector3(27.8,.36,2.4),"steel")
	_box(terminal,Vector3(0,6.48,19.86),Vector3(27.9,.12,.14),"beacon")
	_front_text(terminal,"COAST INTERNATIONAL",Vector3(0,6.85,17.62),46,Color("edf4f5"))
	_front_text(terminal,"DEPARTURES   /   ARRIVALS",Vector3(0,5.6,17.65),28,Color("ece1c4"))
	# Terminal forecourt and marked parking/taxi pickup lanes (empty).
	_terrain_box(self,Vector3(-242,.045,-19),Vector3(35,.09,13),"pavement")
	for z in [-23.0,-17.0]:
		_box(self,Vector3(-242,.103,z),Vector3(31,.025,.16),"yellow")
	for x in [-252.0,-228.8]:
		_solid_box(self,Vector3(x,.65,-16),Vector3(.35,1.25,.35),"steel")
	# Air traffic control tower visible above the terminals.
	var atc:=Vector3(-243,0,37)
	CityArt.mesh_cylinder(self,atc+Vector3(0,9.0,0),1.8,2.6,18,mats["concrete"],14)
	CityArt.add_collision(self,atc+Vector3(0,9,0),Vector3(4.0,18,4.0))
	CityArt.mesh_cylinder(self,atc+Vector3(0,18.9,0),4.25,3.6,3.4,mats["glass_sky"],12)
	CityArt.mesh_cylinder(self,atc+Vector3(0,20.7,0),4.45,4.45,.32,mats["steel"],12)
	_box(self,atc+Vector3(0,22.25,0),Vector3(.24,2.9,.24),"steel")
	_box(self,atc+Vector3(0,23.78,0),Vector3(.45,.28,.45),"beacon")
	for z in [68.0,-80.0]:
		_warehouse(Vector3(-245,.0,z),26,18,7,"port_blue","AIRPORT SERVICES")
	# Perimeter seawalls and safety fence, except bridge opening.
	_seawall(Vector3(-381,0,0),Vector3(1,1.18,216))
	_seawall(Vector3(-301.5,0,-108),Vector3(157,1.18,1))
	_seawall(Vector3(-301.5,0,108),Vector3(157,1.18,1))
	_seawall(Vector3(-222,0,-59),Vector3(1,1.18,98))
	_seawall(Vector3(-222,0,59),Vector3(1,1.18,98))
	for z in [-82.0,-37.0,24.0,83.0]:
		_streetlight(Vector3(-258,.1,z))
	CityArt.add_text(self,"WEST BAY AIRPORT",Vector3(-229,3.0,10.8),39,Color.WHITE,Vector3(0,PI,0))

func _warehouse(pos:Vector3,w:float,d:float,h:float,key:String,label:String)->void:
	var root:=Node3D.new()
	root.position=pos
	root.name="Warehouse"
	add_child(root)
	_solid_box(root,Vector3(0,h*.5,0),Vector3(w,h,d),key)
	_box(root,Vector3(0,h+.2,0),Vector3(w+.5,.4,d+.5),"steel")
	# Corrugated sidewall seams, rolling shutters and upper industrial glazing.
	for x in range(int(-w*.5+1),int(w*.5),2):
		_box(root,Vector3(float(x),h*.5,d*.5+.065),Vector3(.12,h,.12),"steel")
	for side in [-1.0,1.0]:
		_box(root,Vector3(side*w*.25,h*.28,d*.5+.10),Vector3(w*.27,h*.48,.18),"dark")
		for y in range(1,int(h*.48),1):
			_box(root,Vector3(side*w*.25,float(y),d*.5+.21),Vector3(w*.27,.09,.07),"steel")
		_box(root,Vector3(side*w*.25,h*.78,d*.5+.10),Vector3(w*.29,h*.19,.10),"glass_sky")
	_front_text(root,label,Vector3(0,h-.5,d*.5+.13),28,Color("f5ead7"))

func _build_port()->void:
	_road_rect(Rect2(69,174,18,10))
	_road_rect(Rect2(69,221,18,91))
	_road_rect(Rect2(-5,239,166,14))
	_road_rect(Rect2(-5,299,166,14))
	_terrain_box(self,Vector3(78,.029,278),Vector3(161,.065,79),"pavement")
	# Asphalt overlays above the apron base.
	for x in [77.9]:
		_terrain_box(self,Vector3(x,.071,279),Vector3(18,.04,80),"road")
	_terrain_box(self,Vector3(78,.071,306),Vector3(166,.04,14),"road")
	for z in range(230,314,9):
		_box(self,Vector3(78,.10,float(z)),Vector3(.14,.025,3.4),"yellow")
	for z in [262.5,287.5]:
		_warehouse(Vector3(21,0,z),38,16,8,"port_blue","BAY LOGISTICS")
		_warehouse(Vector3(137,0,z),36,16,8.0,"port_green","CARGO TRANSIT")
	# Stacked freight containers with corrugation, doors and locking columns.
	for x in [48.0,58.5,98.0,108.5]:
		for z in [263.0,274.5,286.0]:
			var tag:int=int(x+z)
			_shipping_container(Vector3(x,.02,z),tag,0)
			if tag%3!=0:_shipping_container(Vector3(x,2.68,z),tag+2,1)
	# A gantry crane pair at the harbor edge; piers are actual colliders.
	for x in [34.0,128.0]:
		_gantry(Vector3(x,0,319))
	# Bollards and seawalls frame the pier, with the bridge gap retained.
	_seawall(Vector3(-11,0,278),Vector3(1,1.0,106))
	_seawall(Vector3(167,0,278),Vector3(1,1.0,106))
	_seawall(Vector3(28,0,225),Vector3(78,1.0,1))
	_seawall(Vector3(128,0,225),Vector3(78,1.0,1))
	_seawall(Vector3(78,0,331),Vector3(178,1.0,1))
	for x in [8.0,42.0,112.0,150.0]:
		_streetlight(Vector3(x,.15,308))
		CityArt.mesh_cylinder(self,Vector3(x,.4,328.5),.3,.4,.8,mats["steel"],9)
		CityArt.add_collision(self,Vector3(x,.4,328.5),Vector3(.75,.8,.75))
	var office:=Vector3(49,0,231)
	_solid_box(self,office+Vector3(0,2.25,0),Vector3(17,4.5,7.5),"hotel_cream")
	_box(self,office+Vector3(0,2.5,3.8),Vector3(13.0,1.75,.12),"glass_sky")
	_front_text(self,"ATLANTIC PORT",office+Vector3(0,4.1,3.82),31,Color("344653"))

func _shipping_container(pos:Vector3,number_:int,level:int)->void:
	var key:String=["port_red","port_blue","port_green","port_yellow"][number_%4]
	_solid_box(self,pos+Vector3(0,1.31,0),Vector3(6.0,2.62,2.55),key)
	for side in [-1.0,1.0]:
		for k in range(12):
			_box(self,pos+Vector3((float(k)-5.5)*.46,1.3,side*1.29),Vector3(.07,2.4,.08),"steel")
	for x in [-2.94,2.94]:
		for z in [-1.23,1.23]:
			_box(self,pos+Vector3(x,1.3,z),Vector3(.15,2.62,.15),"dark")
	_box(self,pos+Vector3(3.045,1.3,0),Vector3(.10,2.44,.08),"steel")
	for z in [-.61,.61]:
		_box(self,pos+Vector3(3.08,1.3,z),Vector3(.08,2.17,.07),"rail")
		_box(self,pos+Vector3(3.10,.86,z+.14),Vector3(.10,.08,.29),"rail")

func _gantry(pos:Vector3)->void:
	var crane:=Node3D.new()
	crane.name="HarborGantryCrane"
	crane.position=pos
	add_child(crane)
	for side in [-1.0,1.0]:
		var leg:=Vector3(side*7.0,6.5,0)
		_solid_box(crane,leg,Vector3(1.0,13,.95),"port_red")
		_solid_box(crane,Vector3(side*7,.65,0),Vector3(2.1,1.3,3.6),"steel")
		_box(crane,Vector3(side*4.2,10.5,0),Vector3(.46,7.3,.46),"port_red",Vector3(0,0,side*.67))
	_box(crane,Vector3(0,13.0,0),Vector3(17.0,1.2,1.0),"port_red")
	_box(crane,Vector3(0,12.9,5.0),Vector3(1,1.0,11),"port_red")
	_box(crane,Vector3(0,11.1,5.0),Vector3(1.4,1.0,1.4),"steel")
	for side in [-1.0,1.0]:
		_box(crane,Vector3(side*.38,8.5,5.0),Vector3(.065,4.6,.065),"steel")
	_box(crane,Vector3(0,6.07,5.0),Vector3(2.5,.25,1.0),"port_yellow")

func _make_pedestrian_routes()->void:
	# Fixed short sidewalk routes avoid walking randomly into traffic.
	# Two endpoints each: one straight segment, reverse when reaching end.
	for block in [Vector2(-39,-39),Vector2(39,-39),Vector2(117,-39),Vector2(-39,39),Vector2(39,39),Vector2(117,39),Vector2(117,117)]:
		var xx:float=block.x
		var zz:float=block.y
		pedestrian_routes.append(PackedVector3Array([Vector3(xx+28.2,.22,zz-18),Vector3(xx+28.2,.22,zz-6)]))
		pedestrian_routes.append(PackedVector3Array([Vector3(xx-15,.22,zz+28.3),Vector3(xx+15,.22,zz+28.3)]))
	for z in [-130.0,-70.0,10.0,67.0,133.0]:
		pedestrian_routes.append(PackedVector3Array([Vector3(169.6,.25,z-8),Vector3(169.6,.25,z+8)]))
	pedestrian_routes.append(PackedVector3Array([Vector3(-253,.15,-14),Vector3(-236,.15,-14)]))
	pedestrian_routes.append(PackedVector3Array([Vector3(59.5,.12,231),Vector3(66,.12,231)]))
