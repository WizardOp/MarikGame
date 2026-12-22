extends CharacterBody3D

const Figure = preload("res://scripts/figure.gd")
const MAX_SLOPE := 0.88

var game
var role := ""
var variant := 0
var health := 100
var max_health := 100
var home := Vector3.ZERO
var home_yaw := 0.0
var waypoints := PackedVector3Array()
var route_index := 0
var role_state := "idle"
var figure: Node3D
var navigation: NavigationAgent3D
var speech: Label3D
var health_tag: Label3D
var callout: AudioStreamPlayer3D
var speech_time := 0.0
var repath_time := 0.0
var strike_time := 0.0
var strike_cooldown := 0.0
var strike_landed := false
var stagger_time := 0.0
var sit_at_home := false
var pushback := Vector3.ZERO
var movement_velocity := Vector3.ZERO
var flee_target := Vector3.ZERO
var flee_time := 0.0


func setup(world, job: String, look: int, spot: Vector3, yaw := 0.0) -> void:
	game = world
	role = job
	variant = look
	home = spot
	home_yaw = yaw
	global_position = spot
	rotation.y = yaw
	health = 100 if role == "player" else 60 if role == "gang" else 220 if role == "police" else 55
	max_health = health
	floor_max_angle = MAX_SLOPE
	floor_snap_length = 0.28
	collision_layer = 2 if role == "player" else 4
	collision_mask = 5 if role == "player" else 7
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.31
	capsule.height = 1.83
	var shape := CollisionShape3D.new()
	shape.shape = capsule
	shape.position.y = 0.92
	add_child(shape)
	figure = Figure.new()
	add_child(figure)
	figure.build(role, look)
	if role == "player":
		return

	navigation = NavigationAgent3D.new()
	navigation.path_desired_distance = 0.6
	navigation.target_desired_distance = 0.65
	add_child(navigation)
	speech = make_tag(2.40, 35, Color("#ffde99"))
	health_tag = make_tag(2.12, 24, Color("#ffae90"))
	if role == "gang" and variant == 0:
		callout = AudioStreamPlayer3D.new()
		callout.stream = preload("res://assets/gang_call.wav")
		callout.position.y = 1.65
		callout.unit_size = 12.0
		callout.max_distance = 55.0
		add_child(callout)


func make_tag(height: float, size: int, tint: Color) -> Label3D:
	var tag := Label3D.new()
	tag.position.y = height
	tag.pixel_size = 0.005
	tag.font_size = size
	tag.outline_size = 9
	tag.modulate = tint
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.visible = false
	add_child(tag)
	return tag


func say(caption: String, duration := 2.8) -> void:
	if speech:
		speech.text = caption
		speech_time = duration
		if callout:
			callout.play()


func hurt(amount: int, from: Vector3) -> void:
	if health <= 0:
		return
	health = maxi(0, health - amount)
	stagger_time = 0.19
	var away := flat(global_position - from).normalized()
	pushback = away * (3.4 if health > 0 else 5.2)
	if health == 0:
		role_state = "down"
		strike_time = 0.0
		collision_layer = 0
		collision_mask = 1
		game.actor_down(self)


func flee(threat: Vector3) -> void:
	if health <= 0:
		return
	var away := flat(global_position - threat).normalized()
	if away.is_zero_approx():
		away = Vector3.RIGHT
	flee_target = global_position + away.rotated(Vector3.UP, 0.37 if variant % 2 == 0 else -0.37) * 23.0
	flee_time = 5.5
	repath_time = 0.0
	role_state = "flee"


func set_state(value: String) -> void:
	if health > 0:
		role_state = value
		repath_time = 0.0


func _physics_process(delta: float) -> void:
	if not is_instance_valid(game) or not game.playing():
		return
	stagger_time = maxf(0.0, stagger_time - delta)
	repath_time -= delta
	speech_time -= delta
	speech.visible = speech_time > 0 and health > 0
	var pursuit := role_state == "chase"
	var target: Vector3 = game.player.global_position
	var to_player := flat(target - global_position)
	var distance := to_player.length()
	if pursuit and role == "police" and not game.clear_line(global_position, target):
		target = game.last_seen
		to_player = flat(target - global_position)
		distance = to_player.length()
	health_tag.visible = health > 0 and distance < 10.0 and (pursuit or health < max_health)
	if health_tag.visible:
		health_tag.text = "%s  %d/%d" % ["ПАТРУЛЬ" if role == "police" else "БАНДИТ" if role == "gang" else "ПРОХОЖИЙ", health, max_health]

	var direction := Vector3.ZERO
	var pace := 0.0
	strike_cooldown = maxf(0.0, strike_cooldown - delta)
	if strike_time > 0.0:
		strike_time = maxf(0.0, strike_time - delta)
		if not strike_landed and strike_time < 0.28:
			strike_landed = true
			if distance < 1.58 and game.clear_line(global_position, target):
				game.player.take_hit(11 if role == "gang" else 8, global_position)

	match role_state:
		"chase":
			if role == "gang" and distance < 1.34 and strike_cooldown <= 0.0 and game.clear_line(global_position, target):
				strike_time = 0.58
				strike_cooldown = 1.05 + float(variant) * 0.09
				strike_landed = false
			if strike_time > 0.0 or distance < (1.34 if role == "gang" else 0.89):
				face(to_player, delta)
			else:
				var offset := to_player.normalized().cross(Vector3.UP) * (float(variant % 4) - 1.5) * 0.79
				direction = toward(target + offset * smoothstep(1.7, 7.0, distance), delta)
				pace = 4.85 if role == "police" else 4.15 + float(variant) * 0.12
		"return":
			if flat(home - global_position).length() < 0.72:
				set_state("idle" if waypoints.is_empty() else "patrol")
			else:
				direction = toward(home, delta)
				pace = 2.6
		"patrol":
			if not waypoints.is_empty():
				if flat(waypoints[route_index] - global_position).length() < 1.0:
					route_index = (route_index + 1) % waypoints.size()
					repath_time = 0.0
				direction = toward(waypoints[route_index], delta)
				pace = 1.65 + float(variant % 4) * 0.15
		"flee":
			flee_time -= delta
			if flee_time <= 0.0 or flat(flee_target - global_position).length() < 1.2:
				set_state("return")
			else:
				direction = toward(flee_target, delta)
				pace = 4.7
		"idle":
			rotation.y = lerp_angle(rotation.y, home_yaw, minf(delta * 6.0, 1.0))

	if not direction.is_zero_approx():
		face(direction, delta)
	move_body(delta, direction * pace if stagger_time <= 0.0 else Vector3.ZERO, 15.0)
	var speed := flat(get_real_velocity()).length()
	figure.animate(delta, speed, pace > 3.2, strike_time / 0.58, false, sit_at_home and role_state == "idle", health <= 0)


func toward(target: Vector3, delta: float) -> Vector3:
	if game.clear_line(global_position, target):
		return flat(target - global_position).normalized()
	if NavigationServer3D.map_get_iteration_id(navigation.get_navigation_map()) == 0:
		return Vector3.ZERO
	if repath_time <= 0.0:
		navigation.target_position = target
		repath_time = 0.27 + float(variant % 4) * 0.025 + delta
	if navigation.is_navigation_finished():
		return Vector3.ZERO
	return flat(navigation.get_next_path_position() - global_position).normalized()


func face(direction: Vector3, delta: float) -> void:
	if direction.length_squared() > 0.0001:
		rotation.y = lerp_angle(rotation.y, atan2(-direction.x, -direction.z), minf(delta * 12.0, 1.0))


func move_body(delta: float, target_speed: Vector3, acceleration: float) -> void:
	movement_velocity = movement_velocity.move_toward(target_speed, acceleration * delta)
	velocity.x = movement_velocity.x + pushback.x
	velocity.z = movement_velocity.z + pushback.z
	pushback = pushback.move_toward(Vector3.ZERO, delta * 17.0)
	if not is_on_floor():
		velocity.y -= 24.0 * delta
	elif velocity.y < 0.0:
		velocity.y = -0.3
	move_and_slide()


static func flat(value: Vector3) -> Vector3:
	return Vector3(value.x, 0.0, value.z)
