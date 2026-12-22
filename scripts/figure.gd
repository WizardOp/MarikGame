extends Node3D

var torso: Node3D
var head: Node3D
var arms: Array[Node3D] = []
var legs: Array[Node3D] = []
var knees: Array[Node3D] = []
var elbows: Array[Node3D] = []
var stride := 0.0
var age := 0.0


func build(role: String, variant: int) -> void:
	var marik := role == "player"
	var cop := role == "police"
	var gang := role == "gang"
	var feminine := not marik and variant % 2 == 1
	var tops := [Color("#8eabb7"), Color("#c27568"), Color("#768568"), Color("#b8996a"), Color("#6a819f"), Color("#9b769f")]
	var skins := [Color("#e8af87"), Color("#cc8f70"), Color("#a56d51"), Color("#e6bc9e")]
	var hairs := [Color("#b45c29"), Color("#6a3d2c"), Color("#26212b"), Color("#c89144")]
	var gang_tops := [Color("#343840"), Color("#553845"), Color("#393b37"), Color("#49434d")]
	var skin: StandardMaterial3D = material(skins[variant % skins.size()])
	var hair: StandardMaterial3D = material(hairs[variant % hairs.size()])
	var top_color: Color = tops[variant % tops.size()]
	if marik:
		top_color = Color("#171e29")
	elif cop:
		top_color = Color("#263b54")
	elif gang:
		top_color = gang_tops[variant % gang_tops.size()]
	var top := material(top_color, 0.48 if marik else 0.82)
	var trim := material(top_color.lightened(0.13))
	var pants := material(Color("#161c29") if marik or cop else Color("#313439") if gang else Color("#354754"))
	var shoe := material(Color("#242932"))
	var sole := material(Color("#acabb0") if marik else Color("#3d3837"))
	var white := material(Color("#eeece2"))
	var dark := material(Color("#24232b"))
	var lips := material(Color("#754d48"))
	var width := 0.49 if marik else 0.43 if feminine else 0.46

	torso = joint(self, Vector3(0, 0.94, 0))
	ellipsoid(torso, Vector3(0, 0.30, 0), Vector3(width + 0.01, 0.66, 0.32), top)
	ellipsoid(torso, Vector3(0, 0.04, 0.005), Vector3(width - 0.05, 0.23, 0.29), top)
	ellipsoid(torso, Vector3(0, 0.56, 0.035), Vector3(0.29, 0.18, 0.28), trim)
	ellipsoid(torso, Vector3(0, 0.61, 0), Vector3(0.20, 0.22, 0.20), skin)
	head = joint(torso, Vector3(0, 0.81, -0.015))
	ellipsoid(head, Vector3.ZERO, Vector3(0.35 if marik else 0.32, 0.40, 0.33), skin)
	ellipsoid(head, Vector3(0, -0.12, -0.025), Vector3(0.28, 0.20, 0.28), skin)
	for side in [-1, 1]:
		ellipsoid(head, Vector3(side * 0.167, -0.025, 0.005), Vector3(0.077, 0.115, 0.09), skin)
		ellipsoid(head, Vector3(side * 0.067, 0.021, -0.149), Vector3(0.09, 0.065, 0.035), white)
		ellipsoid(head, Vector3(side * 0.059, 0.018, -0.168), Vector3(0.034, 0.039, 0.021), dark)
		var brow := box(head, Vector3(side * 0.069, 0.075, -0.148), Vector3(0.089, 0.019, 0.018), hair)
		brow.rotation.z = side * 0.11
	ellipsoid(head, Vector3(0, -0.034, -0.169), Vector3(0.071, 0.105, 0.093), skin)
	ellipsoid(head, Vector3(0, -0.106, -0.156), Vector3(0.109, 0.025, 0.018), lips)

	if marik or cop or (gang and variant % 2 == 0):
		var cap := material(Color("#181d26") if marik or gang else Color("#233550"))
		ellipsoid(head, Vector3(0, 0.131, 0.011), Vector3(0.379, 0.22, 0.365), cap)
		ellipsoid(head, Vector3(0, 0.097, -0.185), Vector3(0.313, 0.042, 0.236), cap)
		if marik:
			fabric_print(head, preload("res://assets/print_cap.png"), Vector3(0,0.166,0.011), Vector3(0.379,0.22,0.365), 0.23, true)
		elif cop:
			lettering(head, "ППС", Vector3(0, 0.16, -0.175), 0.0017, true)
	elif gang:
		ellipsoid(head, Vector3(0, 0.135, 0.013), Vector3(0.36, 0.22, 0.35), top)
		box(head, Vector3(0, 0.085, -0.13), Vector3(0.27, 0.047, 0.063), trim)
	else:
		ellipsoid(head, Vector3(0, 0.135, 0.03), Vector3(0.355, 0.22, 0.36), hair)
		for i in range(3):
			var fringe := ellipsoid(head, Vector3(-0.109 + i * 0.076, 0.116, -0.114), Vector3(0.13, 0.146, 0.14), hair)
			fringe.rotation.z = -0.33
		if feminine:
			ellipsoid(head, Vector3(0, -0.058, 0.163), Vector3(0.21, 0.37, 0.18), hair)
			for side in [-1, 1]:
				ellipsoid(head, Vector3(side * 0.16, -0.085, 0.053), Vector3(0.118, 0.32, 0.19), hair)

	for side in [-1, 1]:
		var arm := joint(torso, Vector3(side * (width * 0.5 + 0.027), 0.46, 0))
		ellipsoid(arm, Vector3(0, -0.165, 0), Vector3(0.17, 0.42, 0.19), top)
		var elbow := joint(arm, Vector3(0,-0.27,0))
		elbows.append(elbow)
		ellipsoid(elbow, Vector3(0, -0.071, 0), Vector3(0.143, 0.30, 0.15), skin if role == "civilian" else top)
		ellipsoid(elbow, Vector3(0, -0.22, -0.012), Vector3(0.138, 0.16, 0.149), skin)
		arms.append(arm)
		var leg := joint(torso, Vector3(side * 0.12, -0.075, 0))
		ellipsoid(leg, Vector3(0, -0.179, 0), Vector3(0.207, 0.48, 0.215), pants)
		var knee := joint(leg, Vector3(0,-0.389,0))
		knees.append(knee)
		ellipsoid(knee, Vector3(0,-0.165,0), Vector3(0.175,0.42,0.18), pants)
		box(knee, Vector3(0, -0.407, -0.05), Vector3(0.194, 0.057, 0.335), sole)
		ellipsoid(knee, Vector3(0, -0.363, -0.058), Vector3(0.215, 0.16, 0.34), shoe)
		legs.append(leg)

	if marik:
		fabric_print(torso, preload("res://assets/print_jacket.png"), Vector3(0,0.36,0), Vector3(0.50,0.65,0.32), 0.34, true)
		var bag := material(Color("#1c222c"), 0.72)
		for side in [-1, 1]:
			box(torso, Vector3(side * 0.14, 0.32, -0.127), Vector3(0.037, 0.45, 0.083), dark)
		ellipsoid(torso, Vector3(0, 0.27, 0.174), Vector3(0.405, 0.52, 0.26), bag)
		ellipsoid(torso, Vector3(0, 0.189, 0.267), Vector3(0.328, 0.233, 0.092), trim)
		fabric_print(torso, preload("res://assets/print_bag.png"), Vector3(0,0.203,0.267), Vector3(0.328,0.233,0.092), 0.26, false)
	elif cop:
		box(torso, Vector3(0, 0.176, 0), Vector3(0.45, 0.075, 0.327), dark)
		lettering(torso, "ПОЛИЦИЯ", Vector3(0, 0.38, 0.153), 0.00198, false, Color("#bcd7f7"))
		box(torso, Vector3(-0.102, 0.418, -0.148), Vector3(0.038, 0.043, 0.023), material(Color("#eac477")))
	elif gang:
		ellipsoid(torso, Vector3(0, 0.48, 0.122), Vector3(0.34, 0.34, 0.235), trim)
		box(torso, Vector3(0, 0.28, -0.157), Vector3(0.021, 0.39, 0.018), dark)


func animate(delta: float, speed: float, running: bool, punch: float, guard: bool, sitting: bool, down: bool) -> void:
	age += delta
	var gait := clampf(speed / 3.0, 0.0, 1.0)
	stride += delta * (5.0 + speed * 1.24)
	var swing := sin(stride) * gait * (0.74 if running else 0.49)
	var bob := sin(age * 2.4) * 0.012 + absf(cos(stride)) * gait * 0.044
	var attack := sin(clampf(punch, 0.0, 1.0) * PI)
	var windup := smoothstep(0.57, 0.90, punch) * (1.0 - smoothstep(0.90, 1.0, punch))
	var torso_height := 0.59 if sitting else 0.94 + bob
	torso.position.y = lerpf(torso.position.y, torso_height, minf(delta * 14.0, 1.0))
	torso.rotation.x = lerpf(torso.rotation.x, (-0.12 if running else 0.0) - attack * 0.13, minf(delta * 12.0, 1.0))
	torso.rotation.y = attack * 0.45 - windup * 0.69 + sin(stride) * gait * 0.08
	rotation.z = move_toward(rotation.z, -1.48 if down else 0.0, delta * 4.5)
	position.y = move_toward(position.y, 0.23 if down else 0.0, delta * 1.5)
	head.rotation.x = sin(age * 2.1) * 0.026 + (0.10 if running else 0.0)
	for i in range(2):
		var step := swing * (1.0 if i == 0 else -1.0)
		legs[i].rotation.x = lerpf(legs[i].rotation.x, 0.98 if sitting else step, minf(delta * 18.0, 1.0))
		var arm_angle := -step * 0.85
		if sitting:
			arm_angle = 0.27
		if guard:
			arm_angle = 1.49
		if i == 1:
			arm_angle += attack * 1.81 - windup * 0.94
		arms[i].rotation.x = lerpf(arms[i].rotation.x, arm_angle, minf(delta * 22.0, 1.0))
		var side := 1.0 if i == 0 else -1.0
		arms[i].rotation.z = lerpf(arms[i].rotation.z, side * (0.50 if guard else -0.11), minf(delta * 16.0, 1.0))
		elbows[i].rotation.x = lerpf(elbows[i].rotation.x, 1.10 if guard else 0.25 + gait * 0.32 + (windup - attack * 0.2 if i == 1 else 0.0), minf(delta * 18.0, 1.0))
		knees[i].rotation.x = lerpf(knees[i].rotation.x, -1.35 if sitting else -maxf(0.0, -step) * 1.15, minf(delta * 20.0, 1.0))


static func material(color: Color, roughness := 0.83) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	return mat


static func joint(parent: Node3D, at: Vector3) -> Node3D:
	var node := Node3D.new()
	parent.add_child(node)
	node.position = at
	return node


static func ellipsoid(parent: Node3D, at: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radial_segments = 10
	mesh.rings = 5
	return piece(parent, at, size, mesh, mat)


static func box(parent: Node3D, at: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	return piece(parent, at, size, BoxMesh.new(), mat)


static func piece(parent: Node3D, at: Vector3, size: Vector3, mesh: PrimitiveMesh, mat: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = mat
	parent.add_child(instance)
	instance.position = at
	instance.scale = size
	return instance


static func lettering(parent: Node3D, caption: String, at: Vector3, pixels: float, front: bool, tint := Color("#fff4d8")) -> Label3D:
	var label := Label3D.new()
	label.text = caption
	label.font_size = 56
	label.pixel_size = pixels
	label.modulate = tint
	label.outline_size = 4
	label.outline_modulate = Color("#34313b")
	label.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	parent.add_child(label)
	label.position = at
	label.rotation.y = PI if front else 0.0
	return label


static func fabric_print(parent: Node3D, texture: Texture2D, at: Vector3, dimensions: Vector3, width: float, front: bool) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for column in range(10):
		for uv in [Vector2(column,0),Vector2(column+1,0),Vector2(column+1,1),
				Vector2(column,0),Vector2(column+1,1),Vector2(column,1)]:
			var u: float = uv.x / 10.0
			var x := (u - 0.5) * width * (-1.0 if front else 1.0)
			var depth := (dimensions.z * 0.5 * sqrt(maxf(0.0,1.0 - pow(x / (dimensions.x * 0.5), 2))) + 0.006) * (-1.0 if front else 1.0)
			surface.set_uv(Vector2(u,uv.y))
			surface.add_vertex(at + Vector3(x,(0.5 - uv.y) * width * 0.28125,depth))
	var instance := MeshInstance3D.new()
	instance.mesh = surface.commit()
	var ink := material(Color.WHITE)
	ink.albedo_texture = texture
	ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	ink.cull_mode = BaseMaterial3D.CULL_DISABLED
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	instance.material_override = ink
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
