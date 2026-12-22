extends Node

const Figure = preload("res://scripts/figure.gd")
const WEAPON_SHOP := 6
const SITES := [
	{"name":"Склад", "pos":Vector3(-194,0,410), "items":[]},
	{"name":"Шаурма", "pos":Vector3(-180,0,453), "items":[["Шаурма",45,45.0],["Чай",20,15.0]]},
	{"name":"Спорттовары", "pos":Vector3(-153,0,350), "items":[["Бита",160,42],["Кастет",105,32],["Скейт",230,1.35]]},
	{"name":"Участок", "pos":Vector3(-116,0,397), "items":[]},
	{"name":"Продукты", "pos":Vector3(-62,0,95), "items":[["Сэндвич",35,30.0],["Сок",25,20.0]]},
	{"name":"Мотосалон", "pos":Vector3(210,0,365), "items":[["Мотоцикл",650,1.7],["Машина",1000,1.9]]},
	{"name":"Продавец оружия", "pos":Vector3(-229,0,418), "items":[["Нож",180,48],["Пистолет",480,65]]},
]
const DELIVERY := Vector3(-204,0,438)
const EXIT := Vector3(-116,0,392)
const CONTACT := Vector3(-205,0,451)
const CACHE_SPOTS := [Vector3(-178,0,386), Vector3(-150,0,335), Vector3(-86,0,81)]

var game
var money := 70
var food := 100.0
var endless_health := false
var endless_stamina := false
var god := false
var boost := false
var delivery := false
var detained := false
var store := 0
var prompt := ""
var weapon := 0
var weapon_name := ""
var weapon_model: Node3D
var ride := 1.0
var vehicle: Node3D
var vehicle_name := ""
var equipped := false
var inventory: Dictionary = {}
var job_stage := 0
var job_number := 0
var cargo: Node3D


func tick(delta: float) -> void:
	food = maxf(0.0, food - delta * (0.32 if game.player.sprinting else 0.13))
	if endless_stamina:
		game.player.stamina = 100.0
	if endless_health:
		game.player.health = game.player.max_health
	if food <= 0.0 and not endless_stamina:
		game.player.stamina = minf(game.player.stamina, 35.0)
	prompt = ""
	if detained:
		prompt = "E  Выйти из участка" if near(EXIT) else "Выход из участка →"
	elif game.tutorial.stage == 6 and near(job_target()):
		prompt = ["E  Взять заказ", "E  Забрать груз",
			"E  Сдать груз" if game.wanted == 0 else "Сначала оторвись от патруля"][job_stage]
	elif delivery and near(DELIVERY):
		prompt = "E  Сдать посылку · +120 ₽"
	else:
		for i in range(SITES.size()):
			if i != 3 and near(SITES[i].pos):
				prompt = "E  " + SITES[i].name
				break
		if delivery and prompt.is_empty():
			prompt = "Доставка к скамейкам у дома · %d м" % game.player.position.distance_to(DELIVERY)


func near(point: Vector3) -> bool:
	return game.player.position.distance_to(point) < 3.6


func interact() -> bool:
	if detained and near(EXIT):
		detained = false
		teleport(EXIT + Vector3(0,0,-5))
		return true
	if game.tutorial.stage == 6 and not detained and near(job_target()):
		advance_job()
		return true
	if delivery and near(DELIVERY):
		money += 120
		delivery = false
		game.announce("Посылка доставлена · +120 ₽", Color.PALE_GREEN, 3.0)
		return true
	for i in range(SITES.size()):
		if i == 3 or not near(SITES[i].pos):
			continue
		if i == 0:
			delivery = true
			game.announce("Отнеси посылку к скамейкам у дома", Color.PALE_GREEN, 3.0)
		else:
			store = i
			game.set_menu("shop")
		return true
	return false


func teleport(at: Vector3) -> void:
	game.player.position = at + Vector3.UP * 0.12
	game.player.velocity = Vector3.ZERO
	game.player.movement_velocity = Vector3.ZERO
	game.player.pushback = Vector3.ZERO


func detain() -> void:
	detained = true
	inventory.clear()
	if job_stage > 0:
		job_stage = 0
		cargo.hide()
	weapon = 0
	weapon_name = ""
	if is_instance_valid(weapon_model):
		weapon_model.queue_free()
		weapon_model = null
	ride = 1.0
	equipped = false
	if is_instance_valid(vehicle):
		vehicle.queue_free()
		vehicle = null
	delivery = false
	game.wanted = 0
	game.arrest = 0.0
	game.hidden_time = 0.0
	for officer in game.officers:
		officer.set_state("return")
	teleport(SITES[3].pos)
	game.announce("Участок · снаряжение изъято", Color.LIGHT_BLUE, 4.0)


func job_target() -> Vector3:
	return CACHE_SPOTS[job_number % CACHE_SPOTS.size()] if job_stage == 1 else CONTACT


func advance_job() -> void:
	match job_stage:
		0:
			if game.wanted > 0:
				game.announce("Связной ждёт, пока утихнет розыск", Color.SALMON, 3.0)
				return
			job_stage = 1
			cargo.position = job_target()
			cargo.show()
			game.announce("Чужой груз · тайник отмечен на карте", Color.KHAKI, 4.0)
		1:
			job_stage = 2
			cargo.hide()
			game.raise_wanted(2)
		2:
			if game.wanted > 0:
				return
			money += 320
			job_number += 1
			job_stage = 0
			game.announce("Груз доставлен · +320 ₽", Color.PALE_GREEN, 4.0)


func damage(base: int) -> int:
	return maxi(base, weapon)


func speed_factor() -> float:
	return (1.55 if boost else 1.0) * (ride if equipped else 1.0) * (0.8 if food <= 0.0 else 1.0)


func handle_key(event: InputEvent) -> bool:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and game.menu == "pause":
		var point: Vector2 = event.position
		var row := floori((point.y - 68.0) / 29.0)
		if point.x >= 28.0 and point.x < 386.0 and row >= 0 and row < 5:
			admin_action(row)
			return true
	if not event is InputEventKey or not event.pressed or event.echo:
		return false
	var index: int = event.physical_keycode - KEY_1
	if game.menu == "inventory":
		if index >= 0 and index < inventory.size():
			select_item(inventory.keys()[index])
			return true
		if event.physical_keycode == KEY_0:
			put_away_weapon()
			return true
	if game.menu == "pause" and index >= 0 and index < 5:
		admin_action(index)
		return true
	if game.menu == "shop" and index >= 0 and index < SITES[store].items.size():
		buy(SITES[store].items[index])
		return true
	if game.playing() and event.physical_keycode == KEY_F and ride > 1.0:
		equipped = not equipped
		vehicle.visible = equipped
		return true
	return false


func admin_action(index: int) -> void:
	match index:
		0: endless_health = not endless_health
		1: endless_stamina = not endless_stamina
		2: boost = not boost
		3: money += 500
		4: god = not god


func buy(item: Array) -> void:
	if inventory.has(item[0]):
		game.announce("Этот предмет уже есть в инвентаре", Color.KHAKI, 2.5)
		return
	if money < item[1]:
		game.announce("Недостаточно денег", Color.SALMON, 2.0)
		return
	money -= item[1]
	match store:
		1, 4:
			food = minf(100.0, food + item[2])
		2, WEAPON_SHOP, 5:
			inventory[item[0]] = {"value":item[2], "transport":store == 5 or item[0] == "Скейт"}
			select_item(item[0])
	game.set_menu("")
	game.announce("Куплено: " + item[0] + (" · F транспорт" if item[0] == vehicle_name else ""), Color.PALE_GREEN, 3.5)


func select_item(title: String) -> void:
	var item: Dictionary = inventory[title]
	if item.transport:
		if title != vehicle_name:
			set_vehicle(title, item.value)
	else:
		equip_weapon(title, item.value)


func put_away_weapon() -> void:
	weapon = 0
	weapon_name = ""
	if is_instance_valid(weapon_model):
		weapon_model.queue_free()
		weapon_model = null


func equip_weapon(title: String, power: int) -> void:
	weapon_name = title
	weapon = power
	if is_instance_valid(weapon_model):
		weapon_model.queue_free()
	weapon_model = Figure.joint(game.player.figure.elbows[1], Vector3(0,-0.23,-0.075))
	var steel := Figure.material(Color("#818695"))
	var grip := Figure.material(Color("#303641"))
	match title:
		"Нож":
			Figure.box(weapon_model, Vector3(0,0,-0.19), Vector3(0.029,0.05,0.23), steel)
			Figure.box(weapon_model, Vector3.ZERO, Vector3(0.05,0.055,0.15), grip)
		"Пистолет":
			Figure.box(weapon_model, Vector3(0,0,-0.115), Vector3(0.072,0.09,0.25), steel)
			Figure.box(weapon_model, Vector3(0,-0.07,-0.045), Vector3(0.065,0.14,0.084), grip)
		"Бита":
			var wood := Figure.material(Color("#926b4b"))
			Figure.box(weapon_model, Vector3(0,0,-0.09), Vector3(0.074,0.63,0.077), wood).rotation.x = PI * 0.39
		_:
			Figure.box(weapon_model, Vector3(0,0,-0.09), Vector3(0.14,0.065,0.073), steel)


func set_vehicle(title: String, factor: float) -> void:
	ride = factor
	vehicle_name = title
	equipped = false
	if is_instance_valid(vehicle):
		vehicle.queue_free()
	vehicle = Figure.joint(game.player, Vector3.ZERO)
	var deck := Figure.material(Color("#4baba3"))
	var rubber := Figure.material(Color("#242932"))
	var size := Vector3(0.39,0.10,0.95) if title == "Скейт" else Vector3(0.63,0.39,1.73) if title == "Мотоцикл" else Vector3(1.47,0.63,2.38)
	Figure.box(vehicle, Vector3.UP * size.y, size, deck)
	var sides := [0] if title == "Мотоцикл" else [-1,1]
	for direction in [-1,1]:
		for side in sides:
			Figure.ellipsoid(vehicle,Vector3(side * size.x * 0.47, size.y * 0.6,direction * size.z * 0.36),
				Vector3(maxf(0.10,size.y * 0.6), size.y * 1.3, size.y * 1.3), rubber)
	match title:
		"Мотоцикл":
			Figure.box(vehicle, Vector3(0,0.73,0.18), Vector3(0.34,0.12,0.44), rubber)
			Figure.box(vehicle, Vector3(0,0.80,-0.55), Vector3(0.66,0.08,0.11), rubber)
			Figure.box(vehicle, Vector3(0,0.56,-0.91), Vector3(0.22,0.14,0.07), Figure.material(Color.BEIGE))
		"Машина":
			Figure.box(vehicle, Vector3(0,1.02,0.11), Vector3(1.32,0.39,1.12), Figure.material(Color("#364b5c")))
			Figure.box(vehicle, Vector3(0,1.25,0.11), Vector3(1.35,0.09,1.11), deck)
			for side in [-1,1]:
				Figure.box(vehicle, Vector3(side * 0.52,0.63,-1.2), Vector3(0.23,0.14,0.07), Figure.material(Color.BEIGE))
	vehicle.visible = false


func menu_lines() -> Array[String]:
	if game.menu == "inventory":
		var entries: Array[String] = ["Инвентарь   ·   %d ₽" % money]
		if inventory.is_empty():
			entries.append("Пока пусто")
		for i in range(inventory.size()):
			var title: String = inventory.keys()[i]
			var suffix := "   ·   выбрано" if title in [weapon_name,vehicle_name] else ""
			entries.append("%d   %s%s" % [i + 1,title,suffix])
		if not weapon_name.is_empty():
			entries.append("0   Убрать оружие")
		if job_stage == 2:
			entries.append("Чужой груз   ·   заказ")
		entries.append("Tab  /  Esc   Закрыть")
		return entries
	if game.menu == "pause":
		return ["Админ-панель", "1  Бесконечное здоровье  " + state(endless_health),
			"2  Бесконечная выносливость  " + state(endless_stamina),
			"3  Ускорение ×1,55  " + state(boost), "4  Добавить 500 ₽", "5  Режим Бога  " + state(god)]
	var lines: Array[String] = [SITES[store].name + "   ·   %d ₽" % money]
	for i in range(SITES[store].items.size()):
		var item: Array = SITES[store].items[i]
		lines.append("%d   %s   ·   %d ₽" % [i + 1,item[0],item[1]])
	lines.append("Esc  Закрыть")
	return lines


func state(on: bool) -> String:
	return "ВКЛ" if on else "ВЫКЛ"


func hire_workers() -> void:
	var vendor = game.spawn_actor("civilian", 4, SITES[WEAPON_SHOP].pos + Vector3.UP * 0.1, PI)
	var sign := Figure.lettering(vendor, "ПРОДАВЕЦ", Vector3.UP * 2.26, 0.0045, false)
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	for i in [0, 1, 2, 4, 5]:
		var at: Vector3 = SITES[i].pos
		var start := at + Vector3(3.0, 0.1, -0.5)
		var worker = game.spawn_actor("civilian", i + 2, start)
		worker.waypoints = PackedVector3Array([start, start + Vector3(0,0,2.4), start + Vector3(-2,0,2.4)])
		worker.role_state = "patrol"
		game.civilians.append(worker)
		var crate := Figure.material(Color("#8d7457"))
		Figure.box(worker.figure.torso, Vector3(0,0.12,-0.23), Vector3(0.31,0.25,0.24), crate)


func decorate(district) -> void:
	var contact_sign := Figure.joint(district, CONTACT + Vector3(0,1.9,-1.7))
	district.board(contact_sign, "СВЯЗНОЙ", "ЗАКАЗЫ", 2.8)
	district.bench(CONTACT + Vector3(0,0,-1.65),0.0)
	district.lamp(CONTACT + Vector3(2.5,0,-1.0),0.0)
	cargo = Figure.joint(district, CONTACT)
	Figure.box(cargo, Vector3.UP * 0.30, Vector3(0.82,0.60,0.62),district.colors.wood)
	Figure.box(cargo, Vector3.UP * 0.60, Vector3(0.70,0.03,0.18),district.colors.yellow)
	cargo.hide()
	for i in range(SITES.size()):
		if i == WEAPON_SHOP:
			continue
		var site: Dictionary = SITES[i]
		var at: Vector3 = site.pos
		if i == 3:
			district.block(district, at + Vector3(0,1.3,3), Vector3(10,2.6,0.4),district.colors.metal,true)
			for x in [-5.0,5.0]:
				district.block(district,at + Vector3(x,1.2,-1),Vector3(0.4,2.4,8),district.colors.metal,true)
			for x in [-3.45,3.45]:
				district.block(district, EXIT + Vector3(x,1.2,0), Vector3(3.2,2.4,0.38),district.colors.metal,true)
			district.block(district,at + Vector3(0,0.025,-1),Vector3(10,0.05,8),district.colors.walk)
			district.block(district,at + Vector3(-3.3,0.51,0.3),Vector3(1.48,1.02,0.78),district.colors.wood,true)
			district.bench(at + Vector3(3.4,0,1.4),-PI / 2.0)
			district.board(Figure.joint(district,at + Vector3(0,2.85,3.3)), "УЧАСТОК", "ВЫХОД С ДРУГОЙ СТОРОНЫ",4.4)
			var sign := Figure.joint(district, EXIT + Vector3(0,2.65,0))
			district.board(sign, "ВЫХОД", "E",2.4)
		else:
			district.kiosk(at + Vector3(0,0,-3.0),site.name.to_upper(),i % 2)
		district.lamp(at + Vector3(4,0,0),0.0)
		district.planter(at + Vector3(-3.9,0,1.6))
		district.bench(at + Vector3(5,0,3.3),0.0)
	for y in district.YARDS:
		for offset in [Vector3(-16,0,11),Vector3(15,0,-8),Vector3(7,0,20)]:
			var spot: Vector3 = y + offset - Vector3.UP * 0.08
			district.block(district,spot + Vector3.UP * 1.05,Vector3(4.5,2.1,1.6),district.colors.teal,true)
			district.planter(spot + Vector3(0,0,1.5))
			district.tree(spot + Vector3(3.2,0,1.6),1.2)
