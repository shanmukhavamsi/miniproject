extends RefCounted
class_name CityArt

static func material(color: Color, rough: float = 0.78, metal: float = 0.0, glow: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	if glow:
		m.emission_enabled = true
		m.emission = Color(color.r, color.g, color.b)
		m.emission_energy_multiplier = 1.25
	return m

static func textured(path: String, tint: Color = Color.WHITE, triplanar: bool = false) -> StandardMaterial3D:
	var m := material(tint)
	if ResourceLoader.exists(path):
		var tex := load(path)
		if tex:
			m.albedo_texture = tex
			m.uv1_triplanar = triplanar
			m.uv1_world_triplanar = triplanar
	return m

static func mesh_box(parent: Node3D, pos: Vector3, dims: Vector3, mat: Material, name: String = "Box") -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = name
	var mesh := BoxMesh.new()
	mesh.size = dims
	node.mesh = mesh
	node.material_override = mat
	node.position = pos
	parent.add_child(node)
	return node

static func mesh_cylinder(parent: Node3D, pos: Vector3, rtop: float, rbot: float, height: float, mat: Material, sides: int = 9) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = rtop
	mesh.bottom_radius = rbot
	mesh.height = height
	mesh.radial_segments = sides
	node.mesh = mesh
	node.material_override = mat
	node.position = pos
	parent.add_child(node)
	return node

static func mesh_sphere(parent: Node3D, pos: Vector3, scale_vec: Vector3, mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 12
	mesh.rings = 6
	node.mesh = mesh
	node.material_override = mat
	node.position = pos
	node.scale = scale_vec
	parent.add_child(node)
	return node

static func quad(parent: Node3D, pos: Vector3, dimensions: Vector2, material_: Material, rotation_: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = dimensions
	mi.mesh = mesh
	mi.material_override = material_
	mi.position = pos
	mi.rotation = rotation_
	parent.add_child(mi)
	return mi

static func add_text(parent: Node3D, words: String, where: Vector3, size: int, color: Color = Color.WHITE, basis: Vector3 = Vector3.ZERO) -> Label3D:
	var text3 := Label3D.new()
	text3.text = words
	text3.font_size = size
	text3.pixel_size = 0.0065
	text3.position = where
	text3.rotation = basis
	text3.modulate = color
	text3.outline_size = 3
	text3.no_depth_test = false
	parent.add_child(text3)
	return text3

static func add_collision(parent: Node3D, pos: Vector3, dims: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = dims
	shape.shape = box
	body.add_child(shape)
	parent.add_child(body)

# Terrain overlays must support feet at their visible top. They remain on a
# separate physics layer so the existing vehicle hull sweeps (mask 1) do not
# suddenly treat ordinary curbs as obstacles.
static func add_walkable_surface(parent: Node3D, pos: Vector3, dims: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = "WalkableTerrain"
	body.collision_layer = 2
	body.collision_mask = 0
	body.position = pos
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = dims
	shape.shape = box
	body.add_child(shape)
	parent.add_child(body)

static func walkable_box(parent:Node3D,pos:Vector3,dims:Vector3,mat:Material)->void:
	mesh_box(parent,pos,dims,mat)
	add_walkable_surface(parent,pos,dims)

# Capsule feet cannot climb vertical curb edges using move_and_slide alone.
# Only query a step when ordinary movement hit a wall/curb in the prior
# tick, avoiding a ray for every walking NPC on level ground. Remain grounded
# and moving, and
# validate both upward clearance and horizontal motion against all solids.
static func step_onto_terrain(body:CharacterBody3D,motion:Vector3,radius:float)->void:
	if not body.is_on_floor() or not body.is_on_wall() or body.velocity.y>0 or motion.length_squared()<.000001:return
	var ahead:Vector3=body.global_position+motion.normalized()*(radius+motion.length()+.04)
	var query:=PhysicsRayQueryParameters3D.create(ahead+Vector3.UP*.49,ahead-Vector3.UP*.10,2)
	var hit:Dictionary=body.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():return
	var point:Vector3=hit["position"]
	var rise:float=point.y-body.global_position.y
	if rise<.025 or rise>.45:return
	var up:=Vector3.UP*(rise+.006)
	var start:Transform3D=body.global_transform
	if body.test_move(start,up):return
	var elevated:=start.translated(up)
	if body.test_move(elevated,motion):return
	body.global_position+=up

# Once exiting a vehicle, put the capsule above a raised ground surface
# before re-enabling terrain collision. Seating offsets remain untouched.
static func clear_terrain_overlap(body:CharacterBody3D)->void:
	var p:Vector3=body.global_position
	var ray:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*.60,p-Vector3.UP*.20,2)
	var hit:Dictionary=body.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():return
	var ground:Vector3=hit["position"]
	if ground.y>p.y and ground.y-p.y<=.60:
		body.global_position.y=ground.y+.006

static func build_character(parent: Node3D, jacket: Material, skin: Material, trousers: Material, sneakers: Material, hair: Material) -> Dictionary:
	mesh_box(parent, Vector3(0, 1.32, 0), Vector3(0.68, 0.77, 0.34), jacket, "Jacket")
	mesh_box(parent, Vector3(0, 0.99, 0.01), Vector3(0.6, 0.12, 0.35), trousers, "Waist")
	mesh_cylinder(parent, Vector3(0, 1.83, 0), 0.125, 0.13, 0.18, skin)
	mesh_sphere(parent, Vector3(0, 2.00, 0), Vector3(0.48, 0.55, 0.44), skin)
	mesh_sphere(parent, Vector3(0, 2.215, -0.05), Vector3(0.48, 0.22, 0.43), hair)
	mesh_box(parent, Vector3(0.01, 1.38, -0.184), Vector3(0.055, 0.53, 0.017), CityArt.material(Color("2c8d75")))
	var leg_left := Node3D.new()
	leg_left.name = "LeftLeg"
	leg_left.position = Vector3(-0.19, 0.95, 0)
	parent.add_child(leg_left)
	mesh_cylinder(leg_left, Vector3(0, -0.35, 0), 0.145, 0.13, 0.65, trousers)
	mesh_box(leg_left, Vector3(0, -0.73, -0.095), Vector3(0.255, 0.16, 0.43), sneakers)
	var leg_right := Node3D.new()
	leg_right.name = "RightLeg"
	leg_right.position = Vector3(0.19, 0.95, 0)
	parent.add_child(leg_right)
	mesh_cylinder(leg_right, Vector3(0, -0.35, 0), 0.145, 0.13, 0.65, trousers)
	mesh_box(leg_right, Vector3(0, -0.73, -0.095), Vector3(0.255, 0.16, 0.43), sneakers)
	var arm_left := Node3D.new()
	arm_left.name = "LeftArm"
	arm_left.position = Vector3(-0.43, 1.67, 0)
	parent.add_child(arm_left)
	mesh_cylinder(arm_left, Vector3(0, -0.27, 0), 0.135, 0.115, 0.5, jacket)
	mesh_sphere(arm_left, Vector3(0, -0.58, 0), Vector3(0.21, 0.28, 0.20), skin)
	var arm_right := Node3D.new()
	arm_right.name = "RightArm"
	arm_right.position = Vector3(0.43, 1.67, 0)
	parent.add_child(arm_right)
	mesh_cylinder(arm_right, Vector3(0, -0.27, 0), 0.135, 0.115, 0.5, jacket)
	mesh_sphere(arm_right, Vector3(0, -0.58, 0), Vector3(0.21, 0.28, 0.20), skin)
	return {"left_leg":leg_left,"right_leg":leg_right,"left_arm":arm_left,"right_arm":arm_right}

static func make_car(parent: Node3D, paint: Material, glass: Material, tire: Material, chrome: Material, lights: Material) -> Node3D:
	var body := Node3D.new()
	parent.add_child(body)
	mesh_box(body, Vector3(0, 0.64, 0), Vector3(2.16, 0.53, 4.7), paint, "Bodywork")
	mesh_box(body, Vector3(0, 0.73, -1.8), Vector3(2.05, 0.11, 0.95), paint, "Hood")
	mesh_box(body, Vector3(0, 0.75, 1.78), Vector3(2.1, 0.13, 0.87), paint, "Trunk")
	mesh_box(body, Vector3(0, 1.2, 0.1), Vector3(1.87, 0.55, 2.45), paint, "RoofAssembly")
	mesh_box(body, Vector3(0, 1.51, 0.1), Vector3(1.78, 0.075, 1.90), paint, "Roof")
	mesh_box(body, Vector3(0, 1.15, -1.19), Vector3(1.8, 0.58, 0.08), glass, "Windshield")
	mesh_box(body, Vector3(0, 1.16, 1.35), Vector3(1.8, 0.56, 0.08), glass, "RearGlass")
	for x in [-1.03, 1.03]:
		mesh_box(body, Vector3(x, 1.18, 0.08), Vector3(0.06, 0.41, 2.16), glass, "SideWindows")
		mesh_box(body, Vector3(x * 1.1, 0.92, -0.45), Vector3(0.16, 0.12, 0.26), chrome, "Mirror")
		for z in [-1.52, 1.55]:
			var wheel := mesh_cylinder(body, Vector3(x * 1.09, 0.45, z), 0.43, 0.43, 0.23, tire, 16)
			wheel.rotation.z = PI / 2.0
			var rim := mesh_cylinder(body, Vector3(x * 1.21, 0.45, z), 0.23, 0.23, 0.028, chrome, 10)
			rim.rotation.z = PI / 2.0
		for z in [-2.37, 2.37]:
			mesh_box(body, Vector3(x * 0.73, 0.77, z), Vector3(0.4, 0.16, 0.055), lights if z < 0.0 else CityArt.material(Color("dc302e"), 0.2, 0, true))
	mesh_box(body, Vector3(0, 0.39, -2.38), Vector3(1.35, 0.14, 0.11), chrome, "FrontGrille")
	mesh_box(body, Vector3(0, 0.68, 2.39), Vector3(0.55, 0.19, 0.035), CityArt.material(Color("e0e5f2")), "LicensePlate")
	return body
