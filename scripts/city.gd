extends Node3D
class_name CoastCity

const PITCH:=78.0
const STREET:=18.0
var rand:=RandomNumberGenerator.new()
var mats:Dictionary={}
var windows:Array[Transform3D]=[]
var yellow_windows:Array[Transform3D]=[]
var player_spawn:=Vector3(-20,.22,-19.4)
var car_spawn:=Vector3(-20,.18,-16)

func _ready()->void:
	rand.seed=23061998
	_prepare_mats()
	_build_world()

func _prepare_mats()->void:
	mats["road"]=_pbr_ground("asphalt",Color("8d8c85"),.28)
	mats["pavement"]=_pbr_ground("concrete",Color("c4c2bd"),.52)
	mats["sand"]=CityArt.material(Color("b6aa91"),.92)
	mats["grass"]=CityArt.material(Color("58966d"))
	mats["line"]=CityArt.material(Color("faf8e7"),.9)
	mats["yellow"]=CityArt.material(Color("f9d35e"))
	mats["black"]=CityArt.material(Color("17232d"),.7)
	mats["steel"]=CityArt.material(Color("647987"),.34,.65)
	mats["lamp"]=CityArt.material(Color("ffeab3"),.15,0,true)
	mats["leaf"]=CityArt.material(Color("358263"),.95)
	mats["leaf_bright"]=CityArt.material(Color("55af75"),.95)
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

func _pbr_ground(kind:String,tint:Color,tiling:float)->StandardMaterial3D:
	var m:StandardMaterial3D=CityArt.material(tint,.92)
	var path:String="res://assets/materials/"+kind+"_"
	m.albedo_texture=load(path+"color.jpg")
	m.normal_enabled=true
	m.normal_texture=load(path+"normal.jpg")
	m.normal_scale=.55
	if ResourceLoader.exists(path+"roughness.jpg"):
		m.roughness_texture=load(path+"roughness.jpg")
	m.uv1_triplanar=true
	m.uv1_world_triplanar=true
	m.uv1_scale=Vector3(tiling,tiling,tiling)
	return m

func _build_world()->void:
	CityArt.mesh_box(self,Vector3(0,-.34,0),Vector3(440,.62,440),mats["sand"])
	CityArt.add_collision(self,Vector3(0,-.37,0),Vector3(450,.7,450))
	for index in range(-2,3):
		var s:float=float(index)*PITCH
		CityArt.mesh_box(self,Vector3(s,-.012,0),Vector3(STREET,.045,408),mats["road"])
		CityArt.mesh_box(self,Vector3(0,-.009,s),Vector3(408,.05,STREET),mats["road"])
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
	_add_windows()
	_background()
	_decorate()
	_street_surface_detail()
	_landmark()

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
	CityArt.mesh_box(block,Vector3(0,.09,0),Vector3(58.9,.18,58.9),mats["pavement"])
	for d in [-29.5,29.5]:
		CityArt.mesh_box(block,Vector3(d,.1,0),Vector3(.65,.23,59.5),mats["verge"])
		CityArt.mesh_box(block,Vector3(0,.1,d),Vector3(59.5,.23,.65),mats["verge"])
	var n:int=(i+2)*4+j+2
	if n==5:
		_parking_plaza(block)
	elif n==10:
		_park(block)
	else:
		for b in range(4):
			if n==3 and b==1:continue
			var px:float=-14.5 if b%2==0 else 14.5
			var pz:float=-14.5 if b<2 else 14.5
			var h:float=rand.randf_range(9,24)+(rand.randf_range(9,22) if (i+j+b)%4==0 else 0.0)
			_building(block,Vector3(px,.22,pz),h,b+n*3)
		if n%3==0:_tree(block,Vector3(0,.2,0))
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
	CityArt.mesh_box(building,Vector3(0,.12,front_z-.55),Vector3(minf(half_width*1.2,5.0),.20,1.0),mats["verge"])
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
	CityArt.mesh_box(parent,Vector3(14.5,.185,13),Vector3(27.0,.028,32.0),mats["road"])
	for z in [23.0,15.0,7.0]:
		# 3.8 m wide / 8 m long bays; the aisle is open toward the road.
		CityArt.mesh_box(parent,Vector3(15.0,.208,z-2.1),Vector3(8.0,.018,.12),mats["line"])
		CityArt.mesh_box(parent,Vector3(15.0,.208,z+2.1),Vector3(8.0,.018,.12),mats["line"])
		CityArt.mesh_box(parent,Vector3(11.0,.208,z),Vector3(.12,.018,4.2),mats["line"])
	# Parkland remains on the western half of this district, away from the aisle.
	CityArt.mesh_box(parent,Vector3(-13,.24,0),Vector3(28,.09,55),mats["grass"])
	for x in [-23.0,-9.0]:
		for z in [-20.0,-6.0,8.0,21.0]:
			_tree(parent,Vector3(x,.32,z))
	CityArt.mesh_box(parent,Vector3(13,.22,-10),Vector3(24,.08,12),mats["pavement"])
	CityArt.mesh_cylinder(parent,Vector3(9,1.2,-2.5),.065,.09,2.4,mats["steel"],8)
	CityArt.mesh_box(parent,Vector3(9,2.1,-2.5),Vector3(2.4,.72,.10),mats["teal"])
	CityArt.add_text(parent,"P  PARKING",Vector3(9,2.1,-2.56),21,Color.WHITE)
	CityArt.add_collision(parent,Vector3(9,1.2,-2.5),Vector3(.18,2.4,.18))

func _park(parent:Node3D)->void:
	CityArt.mesh_box(parent,Vector3(0,.24,0),Vector3(55,.09,55),mats["grass"])
	CityArt.mesh_box(parent,Vector3(0,.3,0),Vector3(5,.06,55),mats["pavement"])
	CityArt.mesh_box(parent,Vector3(0,.31,0),Vector3(55,.06,5),mats["pavement"])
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
	for seg in range(5):
		var y:float=h*float(seg)/5
		CityArt.mesh_cylinder(root,Vector3(sin(y*.12)*.2,y+h/10,0),.13,.25,h/5,mats["wood"],8)
	for k in range(8):
		var a:float=float(k)*TAU/8
		var surf:=SurfaceTool.new()
		surf.begin(Mesh.PRIMITIVE_TRIANGLES)
		var pts:Array[Vector3]=[]
		for step in range(7):
			var t:float=float(step)/6
			pts.append(Vector3(sin(a)*3.65*t,h+.6*sin(t*PI)-1.55*t*t,cos(a)*3.65*t))
		for s in range(6):
			var d:Vector3=Vector3(cos(a),0,-sin(a))
			var w0:float=.42*sin(float(s)/6*PI)
			var w1:float=.42*sin(float(s+1)/6*PI)
			for v in [pts[s]+d*w0,pts[s]-d*w0,pts[s+1]+d*w1,pts[s+1]+d*w1,pts[s]-d*w0,pts[s+1]-d*w1]:
				surf.set_normal(Vector3.UP)
				surf.add_vertex(v)
		var mi:=MeshInstance3D.new()
		mi.mesh=surf.commit()
		mi.material_override=mats["leaf"] if k%3==0 else mats["leaf_bright"]
		mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	CityArt.mesh_sphere(root,Vector3(0,h,0),Vector3(.75,.5,.75),mats["wood"])
	CityArt.add_collision(root,Vector3(0,h*.5,0),Vector3(.43,h,.43))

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
	add_child(root)
	CityArt.mesh_cylinder(root,Vector3(0,3.7,0),.075,.15,7.4,mats["steel"],8)
	CityArt.add_collision(root,Vector3(0,3.7,0),Vector3(.27,7.4,.27))
	CityArt.mesh_box(root,Vector3(1.25,7.43,0),Vector3(2.5,.095,.1),mats["steel"])
	CityArt.mesh_box(root,Vector3(2.34,7.32,0),Vector3(.6,.07,.4),mats["lamp"])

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
