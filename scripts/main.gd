extends Node3D

const District = preload("res://scripts/district.gd")
const Actor = preload("res://scripts/actor.gd")
const Marik = preload("res://scripts/marik.gd")
const HUD = preload("res://scripts/hud.gd")
const Sound = preload("res://scripts/sound.gd")
const ESCAPE_TIME := 2.8
const SEARCH_TIME := 4.5
const ARREST_TIME := 2.65
const PATROL_BASES := [
	Vector3(-179, 0.12, 424), Vector3(-161, 0.12, 320), Vector3(-69, 0.12, 51), Vector3(262, 0.12, 345),
]
const CIVILIAN_PATHS := [
	[Vector2(-218, 403), Vector2(-226, 428), Vector2(-225, 457)],
	[Vector2(-212, 445), Vector2(-198, 445), Vector2(-181, 429)],
	[Vector2(-163, 428), Vector2(-119, 420), Vector2(-108, 446)],
	[Vector2(-166, 452), Vector2(-145, 469), Vector2(-121, 456)],
	[Vector2(-162, 282), Vector2(-160, 320), Vector2(-151, 338)],
	[Vector2(-144, 279), Vector2(-117, 282), Vector2(-104, 293)],
	[Vector2(-96, 330), Vector2(-120, 330), Vector2(-148, 322)],
	[Vector2(-111, 1), Vector2(-103, 13), Vector2(-99, 52)],
	[Vector2(-66, 22), Vector2(-68, 51), Vector2(-79, 67)],
	[Vector2(-105, 68), Vector2(-83, 68), Vector2(-63, 63)],
	[Vector2(213, 299), Vector2(242, 306), Vector2(258, 321)],
	[Vector2(256, 361), Vector2(227, 358), Vector2(209, 353)],
	[Vector2(198, 344), Vector2(195, 315), Vector2(207, 299)],
	[Vector2(270, 310), Vector2(271, 344), Vector2(275, 367)],
]

const Services = preload("res://scripts/services.gd")
var services: Node
const Tutorial = preload("res://scripts/tutorial.gd")
var tutorial: Node3D

var district: Node3D
var player: CharacterBody3D
var hud: Control
var sound: Node
var gangs: Array[Dictionary] = []
var civilians: Array[CharacterBody3D] = []
var officers: Array[CharacterBody3D] = []
var menu := ""
var wanted := 0
var last_seen := Vector3.ZERO
var hidden_time := 0.0
var arrest := 0.0
var siren_time := 0.0
var assaults := 0
var elapsed := 0.0
var nearest_yard := 0
var map_open := false
var toast := ""
var toast_time := 0.0
var toast_tint := Color("#eac18a")
var aim_marker := false
var home_near := false
var active_index := -1


func _ready() -> void:
	install_input()
	district = District.new()
	district.name = "District"
	add_child(district)
	services = Services.new()
	add_child(services)
	services.game = self
	district.build()
	tutorial = Tutorial.new()
	add_child(tutorial)
	tutorial.game = self
	tutorial.build()
	sound = Sound.new()
	add_child(sound)
	player = Marik.new()
	player.name = "Marik"
	add_child(player)
	player.setup(self, "player", 0, Tutorial.START)
	player.setup_camera()
	create_gangs()
	create_traffic()
	services.hire_workers()
	var canvas := CanvasLayer.new()
	add_child(canvas)
	hud = HUD.new()
	hud.game = self
	canvas.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func install_input() -> void:
	bind_key("walk_forward", KEY_W)
	bind_key("walk_back", KEY_S)
	bind_key("walk_left", KEY_A)
	bind_key("walk_right", KEY_D)
	bind_key("sprint", KEY_SHIFT)
	bind_key("jump", KEY_SPACE)
	bind_key("pause", KEY_ESCAPE)
	bind_key("restart", KEY_R)
	bind_key("map", KEY_B)
	bind_key("portrait", KEY_V)
	bind_key("inventory", KEY_TAB)
	bind_key("interact", KEY_E)
	bind_mouse("punch", MOUSE_BUTTON_LEFT)
	bind_mouse("guard", MOUSE_BUTTON_RIGHT)


func bind_key(action: StringName, key: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
		var event := InputEventKey.new()
		event.physical_keycode = key
		InputMap.action_add_event(action, event)


func bind_mouse(action: StringName, button: MouseButton) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
		var event := InputEventMouseButton.new()
		event.button_index = button
		InputMap.action_add_event(action, event)


func create_gangs() -> void:
	for index in range(District.YARDS.size()):
		var crew: Array[CharacterBody3D] = []
		for i in range(4):
			var spot: Vector3 = District.YARDS[index] + District.BENCH_SLOTS[i]
			var member := spawn_actor("gang", i, spot, PI - (0.32 if i == 2 else -0.22 if i == 3 else 0.0))
			member.sit_at_home = i < 2
			crew.append(member)
		gangs.append({"crew": crew, "phase": "idle", "unseen": 0.0})


func create_traffic() -> void:
	for i in range(CIVILIAN_PATHS.size()):
		var route := PackedVector3Array()
		for point in CIVILIAN_PATHS[i]:
			route.append(Vector3(point.x, 0.11, point.y))
		var resident := spawn_actor("civilian", i, route[0], float(i) * 0.77)
		resident.waypoints = route
		resident.route_index = 1
		resident.role_state = "patrol"
		civilians.append(resident)
	for i in range(PATROL_BASES.size()):
		var point: Vector3 = PATROL_BASES[i]
		var officer := spawn_actor("police", i, point)
		officer.waypoints = PackedVector3Array([point, point + Vector3(9, 0, 12), point + Vector3(1, 0, 19)])
		officer.route_index = 1
		officer.role_state = "patrol"
		officers.append(officer)


func spawn_actor(role: String, variant: int, spot: Vector3, yaw := 0.0) -> CharacterBody3D:
	var unit := Actor.new()
	unit.name = "%s_%d" % [role.capitalize(), get_child_count()]
	add_child(unit)
	unit.setup(self, role, variant, spot, yaw)
	return unit


func _input(event: InputEvent) -> void:
	if not is_instance_valid(player):
		return
	if tutorial.interact(event):
		return
	if event.is_action_pressed("pause") and not event.is_echo():
		if map_open:
			map_open = false
		elif menu.is_empty():
			set_menu("pause")
		elif menu in ["pause", "shop", "inventory"]:
			set_menu("")
	elif event.is_action_pressed("inventory") and not event.is_echo() and not map_open and menu in ["", "inventory"]:
		set_menu("inventory" if menu.is_empty() else "")
	elif services.handle_key(event):
		return
	elif event.is_action_pressed("restart") and not event.is_echo() and menu in ["pause", "knockout"]:
		restart()
	elif event.is_action_pressed("map") and not event.is_echo() and menu.is_empty():
		map_open = not map_open
	elif event.is_action_pressed("portrait") and not event.is_echo() and playing():
		player.photo_view = not player.photo_view
	elif event.is_action_pressed("interact") and not event.is_echo() and playing():
		if services.interact():
			return
		if home_near and wanted == 0:
			player.heal(100)
			player.stamina = 100.0
			announce("Марик отдохнул дома", Color("#a3e4c9"), 3.1)
		elif home_near:
			announce("Сначала оторвись от патруля", Color("#acd2fa"), 2.5)
	elif event is InputEventMouseMotion and playing() and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		player.mouse_look(event.relative)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_instance_valid(hud) and playing():
		set_menu("pause")


func playing() -> bool:
	return menu.is_empty() and not map_open and (not is_instance_valid(tutorial) or tutorial.stage != 2)


func set_menu(value: String) -> void:
	menu = value
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if value.is_empty() else Input.MOUSE_MODE_VISIBLE
	if is_instance_valid(hud):
		hud.update_menu()


func restart() -> void:
	get_tree().reload_current_scene()


func _physics_process(delta: float) -> void:
	if not is_instance_valid(player) or not playing():
		return
	elapsed += delta
	tutorial.tick(delta)
	services.tick(delta)
	toast_time = maxf(0.0, toast_time - delta)
	home_near = Actor.flat(player.global_position - District.HOME).length() < 5.8
	update_gangs(delta)
	update_wanted(delta)
	aim_marker = pick_target() != null
	if absf(player.position.x) > 1400.0 or absf(player.position.z) > 1400.0 or player.position.y < -15.0:
		player.global_position = District.SPAWN
		player.velocity = Vector3.ZERO
		player.movement_velocity = Vector3.ZERO


func update_gangs(delta: float) -> void:
	var closest := INF
	nearest_yard = -1
	active_index = -1
	for i in range(gangs.size()):
		var pack := gangs[i]
		var center: Vector3 = District.YARDS[i]
		var range_to_yard := Actor.flat(player.global_position - center).length()
		if (pack.phase == "idle" or pack.phase == "chase") and range_to_yard < closest:
			closest = range_to_yard
			nearest_yard = i
		if pack.phase == "idle" and range_to_yard <= 7.6 and clear_line(center, player.global_position):
			start_gang(i)
		if pack.phase != "chase":
			continue
		active_index = i
		var ever_close := false
		var alive := 0
		for member in pack.crew:
			if member.health <= 0:
				continue
			alive += 1
			var range_to_member := Actor.flat(player.global_position - member.global_position).length()
			if range_to_member < 17.0 and clear_line(member.global_position, player.global_position):
				ever_close = true
		if alive == 0:
			resolve_gang(i, "defeated")
		elif range_to_yard > 85.0:
			resolve_gang(i, "escaped")
		else:
			pack.unseen = 0.0 if ever_close else pack.unseen + delta
			if pack.unseen >= ESCAPE_TIME:
				resolve_gang(i, "escaped")


func start_gang(index: int) -> void:
	var pack := gangs[index]
	if pack.phase != "idle":
		return
	pack.phase = "chase"
	pack.unseen = 0.0
	for member in pack.crew:
		member.set_state("chase")
	pack.crew[0].say("Чушпан подойди сюда!", 3.2)
	announce("«Чушпан подойди сюда!»", Color("#ffb17e"), 3.5)
	sound.play_cue("alert")
	for civilian in civilians:
		if civilian.global_position.distance_to(District.YARDS[index]) < 22.0:
			civilian.flee(District.YARDS[index])


func resolve_gang(index: int, outcome: String) -> void:
	gangs[index].phase = outcome
	if active_index == index:
		active_index = -1
	for member in gangs[index].crew:
		member.set_state("return")
	var headline := "Марик отбился от банды" if outcome == "defeated" else "Марик оторвался от банды"
	announce(headline, Color("#a3e4c9"), 4.3)
	sound.play_cue("clear")


func actor_down(actor: CharacterBody3D) -> void:
	if actor == player:
		set_menu("knockout")


func pick_target() -> CharacterBody3D:
	var forward: Vector3 = -player.global_basis.z
	var origin: Vector3 = player.global_position
	var closest: CharacterBody3D = null
	var best := INF
	for pack in gangs:
		for member in pack.crew:
			var rating := target_score(member, origin, forward)
			if rating < best:
				closest = member
				best = rating
	for actors in [civilians, officers]:
		for actor in actors:
			var rating := target_score(actor, origin, forward)
			if rating < best:
				closest = actor
				best = rating
	return closest


func target_score(actor: CharacterBody3D, origin: Vector3, forward: Vector3) -> float:
	var displacement := Actor.flat(actor.global_position - origin)
	var distance := displacement.length()
	var ranged: bool = services.weapon_name == "Пистолет"
	if actor.health <= 0 or distance > (18.0 if ranged else 1.82) or absf(origin.y - actor.global_position.y) > 1.10:
		return INF
	var angle := forward.dot(displacement.normalized())
	if angle < (0.984 if ranged else 0.44) or not clear_line(origin, actor.global_position):
		return INF
	return distance + (1.0 - angle) * 0.72


func player_punch() -> void:
	if services.weapon_name == "Пистолет":
		sound.play_cue("shot")
		if wanted == 0:
			raise_wanted(1)
	var victim := pick_target()
	if not is_instance_valid(victim):
		return
	victim.hurt(services.damage(24 if victim.role == "gang" else 22), player.global_position)
	sound.play_cue("hit")
	hud.flash(Color("#f3cc94"), 0.25)
	match victim.role:
		"gang":
			for i in range(gangs.size()):
				if gangs[i].crew.has(victim):
					start_gang(i)
					break
			assaults += 1
			if assaults >= 3 and wanted == 0 and witnessed():
				assaults = 0
				raise_wanted(1)
		"civilian":
			victim.flee(player.global_position)
			raise_wanted(1)
		"police":
			raise_wanted(mini(3, wanted + 1))


func witnessed() -> bool:
	for officer in officers:
		if officer.health > 0 and officer.global_position.distance_to(player.global_position) < 34.0 and clear_line(officer.global_position, player.global_position):
			return true
	for civilian in civilians:
		if civilian.health > 0 and civilian.global_position.distance_to(player.global_position) < 25.0 and clear_line(civilian.global_position, player.global_position):
			return true
	return false


func raise_wanted(level: int) -> void:
	var first := wanted == 0
	wanted = maxi(wanted, level)
	hidden_time = 0.0
	last_seen = player.global_position
	var closest := float(INF)
	var recruit: CharacterBody3D
	var responders := 0
	for officer in officers:
		if officer.health <= 0:
			continue
		var distance := officer.global_position.distance_to(player.global_position)
		if distance < 63.0:
			officer.set_state("chase")
			responders += 1
		elif distance < closest:
			closest = distance
			recruit = officer
	if responders == 0 and is_instance_valid(recruit):
		recruit.set_state("chase")
	if first or (wanted > 1 and responders < wanted):
		dispatch_officer()
	if first:
		announce("Патруль на вызове", Color("#abd2ff"), 3.7)
		sound.play_cue("police")
		siren_time = 3.5


func dispatch_officer() -> void:
	if officers.size() >= PATROL_BASES.size() + 2:
		return
	var origin: Vector3 = player.global_position
	var nav_map: RID = district.region.get_navigation_map()
	if NavigationServer3D.map_get_iteration_id(nav_map) == 0:
		return
	var back: Vector3 = player.global_basis.z
	var candidate: Vector3 = NavigationServer3D.map_get_closest_point(nav_map, origin + back.rotated(Vector3.UP, 0.42) * 38.0)
	if Actor.flat(candidate - origin).length() < 20.0:
		return
	var backup := spawn_actor("police", officers.size(), candidate + Vector3.UP * 0.08)
	backup.role_state = "chase"
	officers.append(backup)


func update_wanted(delta: float) -> void:
	if wanted == 0:
		return
	var in_sight := false
	var in_reach := false
	var to_player: Vector3 = player.global_position
	for officer in officers:
		if officer.role_state != "chase":
			continue
		var distance := officer.global_position.distance_to(to_player)
		if distance <= 20.0 and clear_line(officer.global_position, to_player):
			in_sight = true
			if distance < 1.52:
				in_reach = true
	if in_sight:
		last_seen = to_player
		hidden_time = 0.0
	else:
		hidden_time += delta
	if in_reach:
		arrest = minf(ARREST_TIME, arrest + delta)
	else:
		arrest = maxf(0.0, arrest - delta * 1.4)
	if arrest >= ARREST_TIME:
		services.detain()
		return
	if hidden_time >= SEARCH_TIME:
		wanted = 0
		arrest = 0.0
		hidden_time = 0.0
		for officer in officers:
			if officer.role_state == "chase":
				officer.set_state("return")
		announce("Патруль прекратил поиск", Color("#a3e4c9"), 3.6)
		sound.play_cue("clear")
		return
	siren_time -= delta
	if in_sight and siren_time <= 0.0:
		siren_time = 6.5
		sound.play_cue("police")


func clear_line(from: Vector3, to: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(from + Vector3.UP * 0.96, to + Vector3.UP * 0.96, 1)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func announce(message: String, tint: Color, duration: float) -> void:
	toast = message
	toast_tint = tint
	toast_time = duration
