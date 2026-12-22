extends Node3D

const Figure = preload("res://scripts/figure.gd")
const ImportedMap = preload("res://assets/map.glb")
const HOME := Vector3(-236.0, 0.1, 418.0)
const SPAWN := Vector3(-233.0, 0.12, 414.0)
const YARDS := [
	Vector3(-145, 0.08, 443),
	Vector3(-126, 0.08, 306),
	Vector3(-87, 0.08, 30),
	Vector3(234, 0.08, 332),
]
const YARD_NAMES := ["Южный двор", "Спортплощадка", "Старый сквер", "Восточная стоянка"]
const BENCH_SLOTS := [Vector3(-0.74, 0, 0.33), Vector3(0.74, 0, 0.33), Vector3(3.0, 0, 2.4), Vector3(-2.2, 0, 2.65)]

var colors := {}
var random := RandomNumberGenerator.new()
var window_batches := {}
var region: NavigationRegion3D


func build() -> void:
	random.seed = 67778
	colors = {
		"ground": grain(Color("#42464b"), 0.072, 0.0),
		"road": grain(Color("#343a46"), 0.064, 0.0),
		"walk": grain(Color("#747577"), 0.056, 1.65),
		"pedestrian_area": grain(Color("#747577"), 0.056, 1.65, 0.292),
		"court": grain(Color("#514d59"), 0.047, 2.1),
		"green": grain(Color("#415b54"), 0.085, 0.0),
		"wood": Figure.material(Color("#796250")),
		"metal": Figure.material(Color("#303949")),
		"cream": Figure.material(Color("#d7bea0")),
		"yellow": Figure.material(Color("#d8a76a")),
		"teal": Figure.material(Color("#497775")),
		"trunk": Figure.material(Color("#564c49")),
		"leaf": Figure.material(Color("#4b6a61")),
		"light_leaf": Figure.material(Color("#678374")),
		"dark_leaf": Figure.material(Color("#394e50")),
		"light": glow(Color("#ffe3a9"), 1.25),
		"cyan": glow(Color("#a4f3df"), 0.56),
		"glass": Figure.material(Color("#363d52")),
		"warm_glass": glow(Color("#eac18a"), 0.20),
		"red": Figure.material(Color("#b66c66")),
	}
	lighting()
	block(self, Vector3(0, -0.51, 0), Vector3(2900, 1.02, 2900), colors.ground, true)
	load_district()
	dress_home()
	get_parent().services.decorate(self)
	for i in range(YARDS.size()):
		dress_yard(i)
	bake_navigation()


func lighting() -> void:
	var environment := Environment.new()
	var sky := Sky.new()
	var gradient := ProceduralSkyMaterial.new()
	gradient.sky_top_color = Color("#284268")
	gradient.sky_horizon_color = Color("#c6a194")
	gradient.ground_horizon_color = Color("#c6a194")
	gradient.ground_bottom_color = Color("#44495b")
	gradient.sky_curve = 0.32
	gradient.sun_angle_max = 17.0
	gradient.sun_curve = 0.23
	sky.sky_material = gradient
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#b9c9ee")
	environment.ambient_light_energy = 0.63
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	environment.fog_light_color = Color("#a49cb1")
	environment.fog_sky_affect = 0.07
	environment.fog_density = 0.81
	environment.fog_depth_begin = 49.0
	environment.fog_depth_end = 330.0
	environment.fog_depth_curve = 1.35
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	add_child(world_environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-25, -127, 0)
	sun.light_color = Color("#ffd2ad")
	sun.light_energy = 0.89
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 118.0
	add_child(sun)


func load_district() -> void:
	var city := ImportedMap.instantiate()
	add_child(city)
	var building_colors := {
		"wall": "#9a827a", "roof": "#564c56", "gray": "#87838b",
		"maroon": "#956961", "778899": "#748394", "olive": "#838765",
		"e0ffff": "#759197", "9acd32": "#a49b73", "b22222": "#875658",
		"white": "#a6a2a3", "a9a9a9": "#777781",
	}
	for node in city.get_children():
		if not node is MeshInstance3D:
			continue
		var model := node as MeshInstance3D
		var is_building := String(model.name).begins_with("buildings")
		if not is_building:
			for child in model.get_children():
				if child is StaticBody3D:
					model.remove_child(child)
					child.queue_free()
			if String(model.name).begins_with("roads"):
				model.position.y -= 0.267
			elif String(model.name).begins_with("paths"):
				model.position.y -= 0.245
			else:
				model.position.y += 0.016
		for i in range(model.mesh.get_surface_count()):
			var source := model.mesh.surface_get_material(i)
			var key := String(source.resource_name) if source else ""
			var mat: Material
			if is_building:
				var color := Color(building_colors.get(key, "#9a827a"))
				mat = grain(color, 0.11, 0.0)
				if key != "roof":
					add_windows(model.mesh.surface_get_arrays(i))
			elif key.begins_with("roads"):
				mat = colors.road
			elif key == "areas_footway":
				mat = colors.pedestrian_area
			elif key.ends_with("footway"):
				mat = colors.walk
			else:
				mat = colors.green
			model.set_surface_override_material(i, mat)
	compile_windows()


func add_windows(arrays: Array) -> void:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for t in range(0, indices.size(), 3):
		var a := vertices[indices[t]]
		var b := vertices[indices[t + 1]]
		var c := vertices[indices[t + 2]]
		if a.x < -380.0 or a.x > 320.0 or a.z < -55.0 or a.z > 535.0:
			continue
		var bottom_y := minf(a.y, minf(b.y, c.y))
		var height := maxf(a.y, maxf(b.y, c.y)) - bottom_y
		if bottom_y > 0.5 or height < 2.8:
			continue
		var anchors: Array[Vector3] = []
		for point in [a, b, c]:
			if point.y < bottom_y + 0.15:
				anchors.append(point)
		if anchors.size() != 2:
			continue
		var width := anchors[0].distance_to(anchors[1])
		var normal := normals[indices[t]]
		if width < 4.0 or absf(normal.y) > 0.25:
			continue
		normal.y = 0.0
		normal = normal.normalized()
		var columns := int(width / 3.40)
		var rows := int((height - 0.43) / 3.0)
		var basis := Basis(Vector3.UP, atan2(normal.x, normal.z))
		for column in range(columns):
			var base := anchors[0].lerp(anchors[1], (float(column) + 0.5) / columns)
			for row in range(rows):
				var height_offset := Vector3.UP * (1.72 + row * 3.0)
				var lit := random.randf() < (0.23 if row > 0 else 0.14)
				var wide := 1.47 if row == 0 else 1.25
				var at := base + height_offset
				batch("metal", basis, at + normal * 0.033, Vector3(wide + 0.16, 1.35, 0.075))
				batch("warm_glass" if lit else "glass", basis, at + normal * 0.081, Vector3(wide, 1.19, 0.028))
				batch("metal", basis, at + normal * 0.10, Vector3(0.062, 1.2, 0.038))
			if columns > 1:
				batch("cream", basis, base + Vector3.UP * 0.25 + normal * 0.026, Vector3(width / columns + 0.015, 0.30, 0.069))
				for row in range(1, rows):
					var sill := base + Vector3.UP * (1.04 + row * 3.0) + normal * 0.102
					batch("cream", basis, sill, Vector3(1.48, 0.091, 0.16))


func batch(key: String, basis: Basis, at: Vector3, size: Vector3) -> void:
	if not window_batches.has(key):
		window_batches[key] = []
	window_batches[key].append(Transform3D(basis.scaled_local(size), at))


func compile_windows() -> void:
	for key in window_batches:
		var transforms: Array = window_batches[key]
		var unit := BoxMesh.new()
		unit.material = colors[key]
		var batch_mesh := MultiMesh.new()
		batch_mesh.transform_format = MultiMesh.TRANSFORM_3D
		batch_mesh.mesh = unit
		batch_mesh.instance_count = transforms.size()
		for i in range(transforms.size()):
			batch_mesh.set_instance_transform(i, transforms[i])
		var inst := MultiMeshInstance3D.new()
		inst.multimesh = batch_mesh
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(inst)
	window_batches.clear()


func dress_home() -> void:
	var entry := Figure.joint(self, Vector3(-242.7, 0, 418))
	entry.rotation.y = PI / 2.0
	block(entry, Vector3(0, 1.26, 0.24), Vector3(1.63, 2.5, 0.53), colors.metal, true)
	block(entry, Vector3(0, 0.02, 1.03), Vector3(2.42, 0.11, 1.76), colors.walk)
	block(entry, Vector3(0, 2.66, 0.78), Vector3(2.72, 0.17, 1.72), colors.teal)
	block(entry, Vector3(0, 2.76, 1.64), Vector3(2.57, 0.09, 0.063), colors.cyan)
	block(entry, Vector3(0.50, 1.12, 0.55), Vector3(0.12, 0.24, 0.071), colors.cream)
	var sign := Figure.joint(entry, Vector3(0, 3.11, 0.60))
	board(sign, "12", "ДОМ МАРИКА", 2.25)
	block(self, Vector3(-230.0, 0.022, 418.0), Vector3(22.0, 0.04, 2.65), colors.walk)
	block(self, Vector3(-219, 0.026, 425.5), Vector3(12.0, 0.05, 29.0), colors.walk)
	block(self, Vector3(-207.5, 0.02, 430.5), Vector3(9.0, 0.04, 19.0), colors.green)
	for spot in [Vector3(-214, 0, 405), Vector3(-215, 0, 441), Vector3(-203, 0, 415), Vector3(-204, 0, 440)]:
		tree(spot, 1.0 + random.randf() * 0.25)
	lamp(Vector3(-224.5, 0, 411), -PI / 2)
	lamp(Vector3(-223, 0, 440), PI / 2)
	lamp(Vector3(-214, 0, 402), 0.0)
	bench(Vector3(-218, 0.04, 424.4), -PI / 2)
	bench(Vector3(-218, 0.04, 433.5), -PI / 2)
	barrel(Vector3(-240, 0.01, 421.4), colors.teal)
	var home_light := OmniLight3D.new()
	home_light.light_color = Color("#ffd199")
	home_light.light_energy = 0.93
	home_light.omni_range = 6.4
	home_light.position = Vector3(0, 2.5, 1.10)
	entry.add_child(home_light)
	parked_car(Vector3(-225, 0.08, 426.5), colors.teal)
	parked_car(Vector3(-228, 0.08, 447.5), colors.red)
	var wayfinder := Figure.joint(self, Vector3(-221.5, 1.9, 416.5))
	wayfinder.rotation.y = -1.27
	block(wayfinder, Vector3(0, -0.98, 0), Vector3(0.097, 1.96, 0.12), colors.metal)
	board(wayfinder, "СЕВЕРНЫЙ", "ЮЖНЫЙ ДВОР  ›", 3.46)
	walkway(Vector3(-217, 0, 419), Vector3(-191, 0, 431))
	walkway(Vector3(-191, 0, 431), Vector3(-165, 0, 444))
	walkway(Vector3(-165, 0, 444), Vector3(-157, 0, 449))
	for spot in [Vector3(-190, 0, 438), Vector3(-175, 0, 451), Vector3(-174, 0, 428), Vector3(-161, 0, 425)]:
		tree(spot, random.randf_range(0.82, 1.18))
	for spot in [Vector3(-219, 0, 413), Vector3(-212, 0, 423), Vector3(-186, 0, 436), Vector3(-165, 0, 447)]:
		planter(spot)
	lamp(Vector3(-186, 0, 431.5), PI)
	lamp(Vector3(-167, 0, 437), PI)


func dress_yard(index: int) -> void:
	var at: Vector3 = YARDS[index] - Vector3.UP * 0.08
	var place := Figure.joint(self, at)
	block(place, Vector3(0, 0.03, 2), Vector3(25, 0.059, 18), colors.road if index == 3 else colors.court)
	for x in [-12.5, 12.5]:
		block(place, Vector3(x, 0.046, 2), Vector3(0.22, 0.089, 18), colors.walk)
	for z in [-7, 11]:
		block(place, Vector3(0, 0.046, z), Vector3(25, 0.089, 0.21), colors.walk)
	for spot in [Vector3(-10.45, 0.06, 7.7), Vector3(9.8, 0.06, -6.0)]:
		planter(at + spot)
	bench(at + Vector3(0, 0.062, 0), 0.0)
	bench(at + Vector3(6.6, 0.062, 3.6), PI / 2)
	lamp(at + Vector3(-5.3, 0, -1.5), PI / 2)
	lamp(at + Vector3(9.5, 0, 8.6), -PI / 2)
	tree(at + Vector3(11.25, 0, -4.7), 1.07)
	tree(at + Vector3(-15, 0, 1.3), 1.15)
	tree(at + Vector3(14.5, 0, 9.1), 0.88)
	barrel(at + Vector3(-4.2, 0.06, -0.36), colors.teal)
	var yard_sign := Figure.joint(place, Vector3(-8.0, 1.8, -4.0))
	block(yard_sign, Vector3(0, -0.9, 0), Vector3(0.11, 1.8, 0.11), colors.metal)
	board(yard_sign, "%02d" % (index + 1), YARD_NAMES[index].to_upper(), 3.55)
	if index == 0 or index == 2:
		kiosk(at + Vector3(4.5, 0, -5.2), "КИОСК" if index == 0 else "КОФЕ", index)
	elif index == 1:
		for z in [0.0, 8.0]:
			var hoop := Figure.joint(place, Vector3(10, 0, z))
			block(hoop, Vector3(0, 1.50, 0), Vector3(0.12, 3.00, 0.12), colors.metal, true)
			block(hoop, Vector3(-0.29, 2.92, 0), Vector3(0.10, 0.82, 1.33), colors.cream)
			block(hoop, Vector3(-0.53, 2.69, 0), Vector3(0.46, 0.075, 0.42), colors.red)
		block(place, Vector3(5.5, 0.063, 5), Vector3(9.5, 0.011, 0.085), colors.cream)
	elif index == 3:
		for n in range(5):
			block(place, Vector3(3.1 + n * 1.75, 0.062, -4.4), Vector3(0.10, 0.014, 4.0), colors.cream)
		parked_car(at + Vector3(8.7, 0.06, -4.8), colors.teal)


func kiosk(at: Vector3, title: String, variation: int) -> void:
	var shop := Figure.joint(self, at)
	block(shop, Vector3(0, 1.22, 0), Vector3(4.7, 2.44, 2.96), colors.teal if variation == 0 else colors.red, true)
	block(shop, Vector3(0, 2.48, 0.17), Vector3(5.04, 0.18, 3.50), colors.metal)
	block(shop, Vector3(0, 1.57, 1.487), Vector3(3.20, 1.07, 0.045), colors.warm_glass)
	block(shop, Vector3(0, 1.00, 1.61), Vector3(3.37, 0.1, 0.38), colors.wood)
	for x in [-1.03, 0, 1.03]:
		block(shop, Vector3(x, 1.56, 1.521), Vector3(0.075, 1.10, 0.048), colors.metal)
	for i in range(8):
		block(shop, Vector3(-2.04 + i * 0.58, 2.18, 1.88), Vector3(0.58, 0.13, 0.86), colors.cream if i % 2 == 0 else colors.red)
	var sign := Figure.joint(shop, Vector3(0, 2.83, 1.1))
	board(sign, title, "СЕВЕРНЫЙ • 21:40", 3.02)


func parked_car(at: Vector3, paint: Material) -> void:
	var car := Figure.joint(self, at)
	block(car, Vector3(0, 0.62, 0), Vector3(1.65, 0.62, 3.58), paint, true)
	block(car, Vector3(0, 1.04, 0.24), Vector3(1.42, 0.50, 1.77), colors.glass)
	block(car, Vector3(0, 1.32, 0.27), Vector3(1.47, 0.10, 1.64), paint)
	for side in [-1, 1]:
		for z in [-1.07, 1.07]:
			var wheel := cylinder(car, Vector3(side * 0.79, 0.33, z), 0.33, 0.33, 0.27, colors.metal)
			wheel.rotation.z = PI / 2.0
		block(car, Vector3(side * 0.56, 0.64, -1.798), Vector3(0.31, 0.17, 0.057), colors.light)
		block(car, Vector3(side * 0.57, 0.61, 1.798), Vector3(0.29, 0.16, 0.057), colors.red)


func board(root: Node3D, upper: String, lower: String, width: float) -> void:
	block(root, Vector3.ZERO, Vector3(width, 0.74, 0.11), colors.metal)
	block(root, Vector3(0, 0.34, 0.059), Vector3(width, 0.035, 0.020), colors.cyan)
	Figure.lettering(root, upper, Vector3(0, 0.125, 0.071), 0.0065, false)
	Figure.lettering(root, lower, Vector3(0, -0.166, 0.071), 0.0039, false, Color("#b4dfd6"))


func lamp(at: Vector3, yaw: float) -> void:
	var pole := Figure.joint(self, at)
	pole.rotation.y = yaw
	block(pole, Vector3(0, 0.115, 0), Vector3(0.42, 0.228, 0.42), colors.walk, true)
	block(pole, Vector3(0, 1.89, 0), Vector3(0.113, 3.73, 0.113), colors.metal)
	block(pole, Vector3(0, 3.69, 0.35), Vector3(0.104, 0.085, 0.79), colors.metal)
	block(pole, Vector3(0, 3.67, 0.72), Vector3(0.38, 0.11, 0.59), colors.metal)
	block(pole, Vector3(0, 3.603, 0.72), Vector3(0.30, 0.048, 0.45), colors.light)
	var bulb := OmniLight3D.new()
	bulb.position = Vector3(0, 3.47, 0.72)
	bulb.light_color = Color("#ffca93")
	bulb.light_energy = 0.76
	bulb.omni_range = 9.0
	bulb.distance_fade_enabled = true
	bulb.distance_fade_begin = 42.0
	bulb.distance_fade_length = 22.0
	pole.add_child(bulb)


func bench(at: Vector3, yaw: float) -> void:
	var seat := Figure.joint(self, at)
	seat.rotation.y = yaw
	for x in [-0.90, 0.90]:
		block(seat, Vector3(x, 0.23, -0.10), Vector3(0.10, 0.46, 0.59), colors.metal)
		block(seat, Vector3(x, 0.64, -0.28), Vector3(0.08, 0.76, 0.08), colors.metal)
	for i in range(4):
		block(seat, Vector3(0, 0.477, -0.205 + i * 0.133), Vector3(2.40, 0.08, 0.114), colors.wood)
	for i in range(3):
		block(seat, Vector3(0, 0.68 + i * 0.124, -0.29), Vector3(2.40, 0.106, 0.065), colors.wood)


func barrel(at: Vector3, paint: Material) -> void:
	cylinder(self, at + Vector3.UP * 0.42, 0.32, 0.258, 0.84, paint)
	cylinder(self, at + Vector3.UP * 0.85, 0.35, 0.35, 0.08, colors.metal)


func walkway(from: Vector3, to: Vector3) -> void:
	var center := (from + to) * 0.5 + Vector3.UP * 0.035
	var angle := atan2(from.x - to.x, from.z - to.z)
	block(self, center, Vector3(2.36, 0.061, from.distance_to(to) + 0.88), colors.walk).rotation.y = angle


func planter(at: Vector3) -> void:
	var bed := Figure.joint(self, at)
	block(bed, Vector3(0, 0.15, 0), Vector3(2.44, 0.28, 1.06), colors.walk, true)
	block(bed, Vector3(0, 0.294, 0), Vector3(2.28, 0.08, 0.90), colors.green)
	for i in range(5):
		var shape := SphereMesh.new()
		shape.radial_segments = 6
		shape.rings = 3
		var spot := Vector3(-0.88 + i * 0.44, 0.46, 0.12 if i % 2 == 0 else -0.12)
		Figure.piece(bed, spot, Vector3(0.57, 0.44 + i % 2 * 0.11, 0.64), shape, colors.leaf if i % 2 == 0 else colors.light_leaf)


func tree(at: Vector3, size: float) -> void:
	var root := Figure.joint(self, at)
	cylinder(root, Vector3.UP * 1.11 * size, 0.145 * size, 0.229 * size, 2.22 * size, colors.trunk)
	block(root, Vector3.UP * 0.73 * size, Vector3(0.35, 1.46, 0.35) * size, colors.trunk, true).visible = false
	var shapes := [[-0.60, 2.58, -0.08, 1.84], [0.69, 2.71, 0.03, 1.75],
		[0.05, 3.10, 0.48, 1.93], [-0.08, 3.55, -0.18, 1.75], [0.01, 2.64, -0.61, 1.55]]
	for i in range(shapes.size()):
		var a: Array = shapes[i]
		var mesh := SphereMesh.new()
		mesh.radial_segments = 7
		mesh.rings = 3
		var leaf: Material = colors.light_leaf if i == 3 else colors.dark_leaf if i == 4 else colors.leaf
		var foliage := Figure.piece(root, Vector3(a[0], a[1], a[2]) * size,
			Vector3(a[3], 1.61, a[3] * 0.9) * size, mesh, leaf)
		foliage.rotation.y = random.randf_range(-PI, PI)


func bake_navigation() -> void:
	region = NavigationRegion3D.new()
	add_child(region)
	var mesh := NavigationMesh.new()
	mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	mesh.cell_size = 0.50
	mesh.cell_height = 0.25
	mesh.agent_height = 2.0
	mesh.agent_radius = 0.50
	mesh.agent_max_climb = 0.25
	mesh.filter_baking_aabb = AABB(Vector3(-340, -1, -64), Vector3(653, 11, 579))
	region.navigation_mesh = mesh
	var source := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(mesh, source, self)
	NavigationServer3D.bake_from_source_geometry_data(mesh, source)


static func block(parent: Node3D, at: Vector3, size: Vector3, mat: Material, solid := false) -> MeshInstance3D:
	var mesh := Figure.box(parent, at, size, mat)
	if solid:
		var body := StaticBody3D.new()
		body.position = at
		var geometry := BoxShape3D.new()
		geometry.size = size
		var collider := CollisionShape3D.new()
		collider.shape = geometry
		body.add_child(collider)
		parent.add_child(body)
	return mesh


static func cylinder(parent: Node3D, at: Vector3, top: float, base: float, height: float, mat: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = base
	mesh.height = height
	mesh.radial_segments = 8
	return Figure.piece(parent, at, Vector3.ONE, mesh, mat)


static func glow(color: Color, strength: float) -> StandardMaterial3D:
	var mat := Figure.material(color)
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = strength
	return mat


static func grain(color: Color, strength: float, paving: float, height_offset := 0.0) -> ShaderMaterial:
	var shader := preload("res://scripts/grain.gdshader")
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("tint", color)
	material.set_shader_parameter("grain_strength", strength)
	material.set_shader_parameter("paving", paving)
	material.set_shader_parameter("height_offset", height_offset)
	return material
