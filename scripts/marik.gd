extends "res://scripts/actor.gd"

var stamina := 100.0
var stamina_delay := 0.0
var invulnerability := 0.0
var punch_time := 0.0
var landed := false
var guarding := false
var sprinting := false
var last_foot := 0.0
var aim_yaw := 0.0
var aim_pitch := -0.12
var camera: Camera3D
var camera_target := Vector3.ZERO
var photo_view := true
var view_hands: Node3D
var hand_pivots: Array[Node3D] = []
var held_preview: Node3D
var preview_name := ""
var hand_clock := 0.0


func setup_camera() -> void:
	aim_yaw = rotation.y
	camera = Camera3D.new()
	camera.fov = 70.0
	camera.near = 0.08
	camera.far = 440.0
	game.add_child(camera)
	camera.make_current()
	build_hands()
	camera_target = global_position + Vector3.UP * 1.44
	update_camera(1.0)


func mouse_look(relative: Vector2) -> void:
	aim_yaw = wrapf(aim_yaw - relative.x * 0.0030, -PI, PI)
	aim_pitch = clampf(aim_pitch - relative.y * 0.0026, -1.02, 0.56)


func take_hit(amount: int, source: Vector3) -> void:
	if game.services.god or invulnerability > 0.0 or health <= 0:
		return
	var incoming := flat(source - global_position).normalized()
	var forward := -global_transform.basis.z
	if guarding and forward.dot(incoming) > 0.10 and stamina >= 7.0:
		stamina -= 7.0
		stamina_delay = 0.65
		invulnerability = 0.32
		game.sound.play_cue("guard")
		game.hud.flash(Color("#78d8cd"), 0.34)
		return
	invulnerability = 0.53
	hurt(mini(amount, health - 1) if game.services.endless_health else amount, source)
	game.sound.play_cue("hit")
	game.hud.flash(Color("#d94759"), 0.78)


func heal(value: int) -> void:
	health = mini(max_health, health + value)
	game.sound.play_cue("heal")
	game.hud.flash(Color("#65d9ad"), 0.52)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(game):
		return
	if health <= 0:
		figure.animate(delta, 0.0, false, 0.0, false, false, true)
		return
	if not game.playing():
		return
	invulnerability = maxf(0.0, invulnerability - delta)
	stagger_time = maxf(0.0, stagger_time - delta)
	punch_time = maxf(0.0, punch_time - delta)
	stamina_delay = maxf(0.0, stamina_delay - delta)
	var input := Input.get_vector("walk_left", "walk_right", "walk_forward", "walk_back")
	var direction := Vector3(input.x, 0.0, input.y).rotated(Vector3.UP, aim_yaw)
	guarding = Input.is_action_pressed("guard") and punch_time <= 0.0 and stamina >= 1.0
	sprinting = Input.is_action_pressed("sprint") and input.length_squared() > 0.05 and stamina > 2.0 and not guarding and punch_time <= 0.0
	if sprinting:
		stamina = maxf(0.0, stamina - delta * 6.0)
		stamina_delay = 0.58
	elif stamina_delay <= 0.0:
		stamina = minf(100.0, stamina + delta * 23.0)

	if Input.is_action_just_pressed("punch") and punch_time <= 0.0 and not guarding and stamina >= 8.0:
		landed = false
		punch_time = 0.44
		stamina -= 8.0
		stamina_delay = 0.46
		rotation.y = aim_yaw
		game.sound.play_cue("swing")
	if punch_time > 0.0 and punch_time < 0.29 and not landed:
		landed = true
		game.player_punch()
	if guarding:
		face(Vector3.FORWARD.rotated(Vector3.UP, aim_yaw), delta)
	elif punch_time <= 0.0:
		face(direction, delta)

	if is_on_floor() and Input.is_action_just_pressed("jump") and not guarding:
		velocity.y = 6.1
		game.sound.play_cue("step")
	var speed := 7.15 if sprinting else 2.05 if guarding else 3.95
	if punch_time > 0.0:
		speed = 1.6
	if stagger_time > 0.0:
		speed *= 0.42
	move_body(delta, direction * speed * game.services.speed_factor(), 22.0 if is_on_floor() else 9.0)
	var ground_speed := flat(get_real_velocity()).length()
	if ground_speed > 1.0 and is_on_floor():
		last_foot += delta * ground_speed
		if last_foot >= 1.37:
			last_foot = 0.0
			game.sound.play_cue("step")
	var riding: bool = game.services.equipped
	var seated: bool = riding and game.services.vehicle_name != "Скейт"
	figure.animate(delta, 0.0 if riding else ground_speed, sprinting and not riding, punch_time / 0.44, guarding, seated, false)


func _process(delta: float) -> void:
	if camera and game.playing():
		update_camera(delta)


func update_camera(delta: float) -> void:
	var focus := global_position + Vector3.UP * 1.44
	camera_target = camera_target.lerp(focus, 1.0 - exp(-delta * 16.0))
	figure.visible = not photo_view
	view_hands.visible = photo_view
	if photo_view:
		var eyes := Basis.from_euler(Vector3(aim_pitch, aim_yaw, 0.0))
		camera.global_transform = Transform3D(eyes, focus + Vector3.UP * 0.26)
		animate_hands(delta)
		return
	var yaw := aim_yaw
	var basis := Basis.from_euler(Vector3(aim_pitch, yaw, 0.0))
	var distance := 4.28
	var look_at_point := camera_target + basis.x * 0.68
	var desired := look_at_point + basis.z * distance
	var query := PhysicsRayQueryParameters3D.create(camera_target, desired, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		var hit_pos: Vector3 = hit.position
		desired = hit_pos.move_toward(camera_target, 0.22)
	camera.global_position = desired
	camera.look_at(desired - basis.z, Vector3.UP)
	camera.fov = lerpf(camera.fov, 74.0 if sprinting else 68.0, minf(delta * 7.0, 1.0))


func build_hands() -> void:
	view_hands = Figure.joint(camera, Vector3.ZERO)
	var sleeve := Figure.material(Color("#252e3d"), 0.62)
	var skin := Figure.material(Color("#e8af87"))
	for i in range(2):
		var hand := Figure.joint(view_hands, Vector3.ZERO)
		var forearm := Figure.ellipsoid(hand, Vector3(0,-0.085,0.12), Vector3(0.13,0.15,0.29), sleeve)
		forearm.rotation.x = -0.5
		Figure.ellipsoid(hand, Vector3.ZERO, Vector3(0.115,0.12,0.14), skin)
		hand_pivots.append(hand)
	for mesh in view_hands.find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func animate_hands(delta: float) -> void:
	var title: String = game.services.weapon_name
	if title != preview_name:
		preview_name = title
		if is_instance_valid(held_preview):
			held_preview.queue_free()
			held_preview = null
		if is_instance_valid(game.services.weapon_model):
			held_preview = game.services.weapon_model.duplicate()
			hand_pivots[1].add_child(held_preview)
			held_preview.position = Vector3(0,0.065,-0.085)
			for mesh in held_preview.find_children("*", "MeshInstance3D", true, false):
				mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var speed := flat(get_real_velocity()).length()
	hand_clock += delta * (4.0 + speed)
	var bob := sin(hand_clock) * minf(speed * 0.005, 0.035)
	var strike := sin(clampf(punch_time / 0.44, 0.0, 1.0) * PI)
	for i in range(2):
		var side := -1.0 if i == 0 else 1.0
		var rest := Vector3(side * 0.26, -0.255 + bob * side, -0.58)
		if guarding:
			rest = Vector3(side * 0.11, -0.115 + side * 0.035, -0.45)
		elif i == 1:
			if title == "Пистолет":
				rest += Vector3(-0.09,0.07,strike * 0.11)
			else:
				rest += Vector3(-0.13,0.095,-0.30) * strike
		hand_pivots[i].position = hand_pivots[i].position.lerp(rest, minf(delta * 18.0, 1.0))
		hand_pivots[i].rotation.z = side * (0.50 if guarding else 0.12)
