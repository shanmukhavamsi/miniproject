extends Node3D
class_name CoastCity

const PITCH:=78.0
const STREET:=18.0
var rand:=RandomNumberGenerator.new()
var mats:Dictionary={}
var windows:Array[Transform3D]=[]
var yellow_windows:Array[Transform3D]=[]
var player_spawn:=Vector3(5,.15,-3)
var car_spawn:=Vector3(10,0,-7)

func _ready()->void:
	rand.seed=23061998
	_prepare_mats()
	_build_world()

func _prepare_mats()->void:
	var asphalt:StandardMaterial3D=CityArt.material(Color("7d7c7a"),.96)
	if ResourceLoader.exists("res://assets/asphalt_color.jpg"):
		asphalt.albedo_texture=load("res://assets/asphalt_color.jpg")
		asphalt.uv1_triplanar=true
		asphalt.uv1_world_triplanar=true
		asphalt.uv1_scale=Vector3(.34,.34,.34)
	mats["road"]=asphalt
	mats["pavement"]=CityArt.material(Color("a9a9a3"),.91)
	mats["sand"]=CityArt.material(Color("bdac8f"))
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
	if n==5 or n==10:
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
		if rand.randf()<.78:_palm(block,pp,rand.randf_range(5.3,7.8))

func _building(parent:Node3D,base:Vector3,ht:float,variant:int)->void:
	var building:=Node3D.new()
	building.position=base
	building.name="Building_%02d"%variant
	parent.add_child(building)
	# Actual textured architectural meshes in alternate lots, not just box primitives.
	if variant%2==0:
		var asset_path:String="res://assets/city_building.glb" if variant%4==0 else "res://assets/corner_building.glb"
		var detailed_scene:PackedScene=load(asset_path) as PackedScene
		if detailed_scene!=null:
			var architecture:Node3D=detailed_scene.instantiate() as Node3D
			architecture.name="PBR_Architectural_Facade"
			architecture.scale=Vector3.ONE*12.8
			architecture.position=Vector3(0,.08,0)
			architecture.rotation.y=float(variant%4)*PI*.5
			building.add_child(architecture)
			CityArt.add_collision(building,Vector3(0,12,0),Vector3(18,24,18))
			# Street-level dressing around the actual GLB building.
			for side in [-1.0,1.0]:
				CityArt.mesh_box(building,Vector3(side*9.1,.5,-10.0),Vector3(1.15,.68,1.15),mats["cream"])
				CityArt.mesh_sphere(building,Vector3(side*9.1,1.14,-10.0),Vector3(1.25,1.55,1.25),mats["leaf"])
			CityArt.mesh_box(building,Vector3(0,.3,-9.7),Vector3(4.0,.1,1.7),mats["verge"])
			return
	var palette:Array=[mats["concrete"],mats["white"],mats["cream"],mats["teal"],mats["brick"],mats["blue"],mats["brown"],mats["dark"]]
	var wall:Material=palette[variant%palette.size()]
	CityArt.mesh_box(building,Vector3(0,ht/2,0),Vector3(22,ht,22),wall)
	CityArt.add_collision(building,Vector3(0,ht/2,0),Vector3(22,ht,22))
	CityArt.mesh_box(building,Vector3(0,ht+.24,0),Vector3(22.8,.48,22.8),mats["verge"])
	CityArt.mesh_box(building,Vector3(0,ht+1,0),Vector3(5,1.7,4),mats["steel"])
	for floor in range(1,int(ht/3.45)):
		var y:float=floor*3.25+1.45
		if y>ht-1:continue
		for wi in range(4):
			var p:float=-7.5+5.0*wi
			var global_base:Vector3=base+parent.position
			var group:Array[Transform3D]=[
				Transform3D(Basis().scaled(Vector3(2.25,1.68,.10)),Vector3(p,y,-11.06)+global_base),
				Transform3D(Basis().scaled(Vector3(2.25,1.68,.10)),Vector3(p,y,11.06)+global_base),
				Transform3D(Basis().scaled(Vector3(.10,1.68,2.25)),Vector3(-11.06,y,p)+global_base),
				Transform3D(Basis().scaled(Vector3(.10,1.68,2.25)),Vector3(11.06,y,p)+global_base)]
			if rand.randf()<.19:yellow_windows.append_array(group)
			else:windows.append_array(group)
		if floor%2==0:
			CityArt.mesh_box(building,Vector3(0,y-1.27,-11.15),Vector3(22.3,.10,.24),mats["verge"])
	CityArt.mesh_box(building,Vector3(0,1.62,-11.075),Vector3(14.5,2.8,.16),mats["blue_glass"])
	CityArt.mesh_box(building,Vector3(0,3.11,-11.62),Vector3(16,.3,2.1),mats["accent"] if variant%3==0 else mats["teal"])
	CityArt.mesh_box(building,Vector3(0,3.69,-11.25),Vector3(17,.92,.27),mats["black"])
	var stores:=["PALM STREET","WEST COAST","COFFEE CLUB","VINTAGE","MARKET 24","HIGH ROLLER","MOTEL","BEACH LIFE","FRESH MARKET","NIGHT DRIVE","CITY MOTORS","ARCADE"]
	CityArt.add_text(building,stores[variant%stores.size()],Vector3(0,3.7,-11.445),35,Color("fff3cb"))
	for d in [-5.8,5.8]:
		CityArt.mesh_box(building,Vector3(d,1.45,-11.18),Vector3(.12,2.4,.21),mats["steel"])
		CityArt.mesh_box(building,Vector3(d,1.7,-11.32),Vector3(.17,1.1,.13),mats["warm_glass"])
	for z in [-7.5,7.5]:
		CityArt.mesh_box(building,Vector3(11.22,2.95,z),Vector3(.42,1.55,1.76),mats["steel"])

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

func _tree(parent:Node3D,p:Vector3)->void:
	CityArt.mesh_cylinder(parent,p+Vector3(0,1.4,0),.22,.32,2.8,mats["wood"],7)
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
	CityArt.mesh_box(root,Vector3(1.25,7.43,0),Vector3(2.5,.095,.1),mats["steel"])
	CityArt.mesh_box(root,Vector3(2.34,7.32,0),Vector3(.6,.07,.4),mats["lamp"])

func _traffic_light(pos:Vector3)->void:
	var root:=Node3D.new()
	root.position=pos
	add_child(root)
	CityArt.mesh_cylinder(root,Vector3(0,2.75,0),.095,.12,5.5,mats["steel"])
	CityArt.mesh_box(root,Vector3(0,5.7,0),Vector3(.65,1.5,.65),mats["black"])
	for y in [5.28,5.72,6.16]:
		var color_:Color=Color("d63835") if y>6 else (Color("e7c24b") if y>5.5 else Color("39b968"))
		CityArt.mesh_sphere(root,Vector3(0,y,-.36),Vector3(.34,.34,.1),CityArt.material(color_,.22,0,y<5.5))

func _bus_stop(pos:Vector3)->void:
	var root:=Node3D.new()
	root.position=pos
	add_child(root)
	CityArt.mesh_box(root,Vector3(0,2.85,0),Vector3(5.3,.28,2.5),mats["brown"])
	for x in [-2.4,2.4]:
		for z in [-.92,.92]:
			CityArt.mesh_box(root,Vector3(x,1.42,z),Vector3(.12,2.85,.11),mats["steel"])
	CityArt.mesh_box(root,Vector3(0,1.62,1),Vector3(4.8,2.3,.075),mats["blue_glass"])
	CityArt.mesh_box(root,Vector3(0,.65,-.25),Vector3(3.25,.14,.57),mats["wood"])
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
	CityArt.mesh_box(root,Vector3(0,17,0),Vector3(19.3,8.3,.5),mats["dark"])
	CityArt.mesh_box(root,Vector3(0,17,-.3),Vector3(18.5,7.6,.13),mats["teal"])
	CityArt.add_text(root,"MIDNIGHT SALE",Vector3(0,18.6,-.43),57,Color("ffdf86"))
	CityArt.add_text(root,"COASTLINE  50% OFF",Vector3(0,16.2,-.43),32,Color.WHITE)
