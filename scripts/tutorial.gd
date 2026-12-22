extends Node3D

const District = preload("res://scripts/district.gd")
const Figure = preload("res://scripts/figure.gd")
const START := Vector3(-234, 0.1, 408)
const JAR := Vector3(-234, 0, 404.9)
const MOM := Vector3(-230.3, 0, 405.9)
const WINDOW := Vector3(-227, 0, 408.6)
const HIDE := Vector3(-220.9, 0, 407)
const ANSWERS := [
	["Я же закрыл крышку!", "Но ты сама просила принести банку!"],
	["Ладно, сейчас уберу.", "Да что я опять сделал-то?!"],
]

var game
var stage := 0
var round_index := 0
var reply := ""
var quiet := 0.0
var jar: Node3D
var sash: Node3D
var latch: StaticBody3D
var marker: Label3D


func build() -> void:
	var plaster := Figure.material(Color("#a5aa97"))
	var wood := Figure.material(Color("#78604f"))
	var dark := Figure.material(Color("#384345"))
	var brass := District.glow(Color("#f4ca83"), 0.28)
	for z in [404.0, 411.5]:
		District.block(self, Vector3(-231.5, 1.35, z), Vector3(9, 2.7, 0.18), plaster, true)
	District.block(self, Vector3(-236, 1.35, 407.75), Vector3(0.18, 2.7, 7.5), plaster, true)
	for part in [Vector2(405.8, 3.6), Vector2(410.6, 1.8)]:
		District.block(self, Vector3(-227, 1.35, part.x), Vector3(0.18, 2.7, part.y), plaster, true)
	District.block(self, WINDOW + Vector3.UP * 2.56, Vector3(0.22, 0.28, 1.2), wood, true)
	District.block(self, WINDOW + Vector3.UP * 0.14, Vector3(0.36, 0.28, 1.2), wood)
	District.block(self, Vector3(-231.5, 2.8, 407.75), Vector3(9, 0.2, 7.5), wood, true)
	District.block(self, Vector3(-231.5, 0.01, 407.75), Vector3(8.9, 0.02, 7.45), wood)
	for i in range(8):
		District.block(self, Vector3(-235.4 + i * 1.1, 0.025, 407.75), Vector3(0.025, 0.009, 7.4), dark)
	District.block(self, JAR + Vector3.UP * 0.43, Vector3(1.7, 0.86, 0.84), dark, true)
	District.block(self, Vector3(-235, 0.24, 409.6), Vector3(1.4, 0.48, 2.4), dark, true)
	District.block(self, Vector3(-234.95, 0.55, 409.5), Vector3(1.27, 0.19, 2.03), plaster)
	District.block(self, Vector3(-229, 1.02, 410.9), Vector3(2.2, 2.04, 0.66), wood, true)
	var bulb := OmniLight3D.new()
	bulb.position = Vector3(-231.5, 2.38, 407.7)
	bulb.light_color = Color("#ffdcab")
	bulb.light_energy = 1.8
	bulb.omni_range = 10.0
	add_child(bulb)
	var mother := Figure.new()
	add_child(mother)
	mother.position = MOM
	mother.rotation.y = PI
	mother.build("civilian", 5)
	jar = Figure.joint(self, JAR + Vector3.UP * 0.87)
	var glass := Figure.material(Color("#88b8a0"), 0.2)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color.a = 0.55
	District.cylinder(jar, Vector3.UP * 0.15, 0.145, 0.145, 0.30, glass)
	District.cylinder(jar, Vector3.UP * 0.31, 0.153, 0.153, 0.05, wood)
	for i in range(4):
		var worm := Figure.ellipsoid(jar, Vector3(-0.08 + i * 0.05, 0.08 + i * 0.027, 0), Vector3(0.03,0.12,0.04), brass)
		worm.rotation.z = 0.65 - i * 0.44
	sash = Figure.joint(self, WINDOW + Vector3(0,0,0.61))
	var pane := Figure.material(Color(0.47, 0.76, 0.86, 0.29), 0.22)
	pane.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	Figure.box(sash, Vector3(0,1.35,-0.61), Vector3(0.06,2.14,1.20), pane)
	for y in [0.29,1.35,2.42]:
		Figure.box(sash, Vector3(0,y,-0.61), Vector3(0.12,0.065,1.22), wood)
	latch = StaticBody3D.new()
	add_child(latch)
	latch.position = WINDOW + Vector3.UP * 1.25
	var blocker := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.2,2.5,1.22)
	blocker.shape = shape
	latch.add_child(blocker)
	District.block(self, HIDE + Vector3(-1.55,1.1,0), Vector3(0.4,2.2,3.8), dark, true)
	District.block(self, HIDE + Vector3(-0.55,0.43,-1.35), Vector3(1.6,0.86,0.54), wood, true)
	marker = Figure.lettering(self, "БАНКА", JAR + Vector3.UP * 1.55, 0.0045, false)
	marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED


func objective() -> String:
	return ["Возьми банку с глистами", "Отнеси банку маме", "Поговори с мамой",
		"Открой окно на E", "Выбеги через окно", "Спрячься за перегородкой", ""][stage]


func interact(input: InputEvent) -> bool:
	if stage == 2:
		if input is InputEventKey and input.pressed and not input.echo:
			if input.physical_keycode in [KEY_1, KEY_2] and round_index < 2:
				reply = ANSWERS[round_index][0 if input.physical_keycode == KEY_1 else 1]
				round_index += 1
			elif round_index == 2 and input.is_action_pressed("interact"):
				stage = 3
				point("ОКНО", WINDOW)
		return true
	if not game.playing() or not input.is_action_pressed("interact") or input.is_echo():
		return false
	if stage == 0 and near(JAR):
		jar.hide()
		stage = 1
		point("МАМА", MOM)
		return true
	if stage == 1 and near(MOM):
		stage = 2
		marker.hide()
		return true
	if stage == 3 and near(WINDOW):
		stage = 4
		latch.collision_layer = 0
		create_tween().tween_property(sash, "rotation:y", -PI * 0.52, 0.32)
		point("ДВОР", WINDOW + Vector3.RIGHT * 1.5)
		return true
	return false


func near(spot: Vector3) -> bool:
	var offset: Vector3 = game.player.position - spot
	return Vector2(offset.x, offset.z).length() < 1.9


func point(caption: String, spot: Vector3) -> void:
	marker.text = caption
	marker.position = spot + Vector3.UP * 2.1
	marker.show()


func tick(delta: float) -> void:
	if stage == 4 and game.player.position.x > WINDOW.x + 0.65:
		stage = 5
		point("УКРЫТИЕ", HIDE)
	if stage == 5:
		var still: bool = game.player.get_real_velocity().length() < 0.65
		var behind_cover: bool = not game.clear_line(WINDOW + Vector3.RIGHT * 0.5, game.player.position)
		quiet = quiet + delta if near(HIDE) and behind_cover and still else 0.0
		if quiet >= 2.0:
			stage = 6
			marker.hide()
			game.announce("Обучение пройдено · исследуй квартал", Color.PALE_GREEN, 5.0)


func prompt() -> String:
	match stage:
		0: return "E  Взять банку" if near(JAR) else "WASD  Движение   ·   Мышь  Обзор"
		1: return "E  Отдать банку маме" if near(MOM) else ""
		3: return "E  Открыть окно" if near(WINDOW) else ""
		4: return "W  Выйти через открытое окно"
		5: return "Стой тихо  ·  %d с" % ceili(2.0 - quiet) if near(HIDE) else "Shift  Бег   ·   Укрытие во дворе"
	return ""


func dialogue() -> String:
	if round_index == 0:
		return "Марик, это банка с глистами? Ты зачем поставил её рядом с продуктами?"
	if round_index == 1:
		return "Не перебивай меня. Я просила убрать её, а ты притащил её на кухню!"
	return "Хватит спорить! Поговорим, когда оба успокоимся."
