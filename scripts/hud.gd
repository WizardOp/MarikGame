extends Control

const District = preload("res://scripts/district.gd")
const MAP_TEXTURE = preload("res://assets/district_map.png")
const MAP_MIN := Vector2(-380, -65)
const MAP_SIZE := Vector2(720, 585)
const IVORY := Color("#f7ecdb")
const MUTED := Color("#b5bfca")
const MINT := Color("#a5e7cc")
const AMBER := Color("#f1c48b")
const RED := Color("#ff987f")
const BLUE := Color("#a7c7fa")
const INK := Color("#121c27")

var game
var regular: Font
var bold: Font
var flash_strength := 0.0
var flash_tint := Color.WHITE
var resume_button: Button
var restart_button: Button


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	regular = ThemeDB.fallback_font
	var headings := SystemFont.new()
	headings.font_names = PackedStringArray(["Bahnschrift", "Arial"])
	headings.font_weight = 650
	bold = headings
	resume_button = action_button("Продолжить", func(): game.set_menu(""))
	restart_button = action_button("Начать заново  [R]", func(): game.restart())
	resized.connect(reposition_buttons)
	update_menu()


func action_button(caption: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(284, 47)
	button.add_theme_font_override("font", regular)
	button.add_theme_font_size_override("font_size", 17)
	button.add_theme_color_override("font_color", IVORY)
	button.add_theme_color_override("font_hover_color", Color("#101c22"))
	button.add_theme_color_override("font_pressed_color", Color("#101c22"))
	button.add_theme_stylebox_override("normal", style(Color("#2b3c47"), Color("#4c6770"), 5))
	button.add_theme_stylebox_override("hover", style(MINT, MINT, 5))
	button.add_theme_stylebox_override("pressed", style(AMBER, AMBER, 5))
	button.pressed.connect(callback)
	add_child(button)
	return button


func reposition_buttons() -> void:
	resume_button.size = resume_button.custom_minimum_size
	restart_button.size = restart_button.custom_minimum_size
	resume_button.position = size * 0.5 + Vector2(-142, 24)
	restart_button.position = size * 0.5 + Vector2(-142, 80 if resume_button.visible else 31)


func update_menu() -> void:
	resume_button.visible = game.menu == "pause"
	restart_button.visible = game.menu in ["pause", "knockout"]
	reposition_buttons()
	if resume_button.visible:
		resume_button.grab_focus()
	elif restart_button.visible:
		restart_button.grab_focus()


func _process(delta: float) -> void:
	flash_strength = move_toward(flash_strength, 0.0, delta * 2.4)
	queue_redraw()


func flash(tint: Color, strength: float) -> void:
	flash_tint = tint
	flash_strength = strength


func _draw() -> void:
	if not is_instance_valid(game) or not is_instance_valid(game.player):
		return
	if flash_strength > 0.0:
		var color := flash_tint
		color.a = flash_strength * 0.18
		draw_rect(Rect2(Vector2.ZERO, size), color)
		color.a = flash_strength * 0.37
		draw_rect(Rect2(Vector2(2, 2), size - Vector2(4, 4)), color, false, 5.0)
	if game.map_open:
		expanded_map()
		return
	draw_objective()
	draw_player_panel()
	draw_minimap()
	draw_alerts()
	draw_services()
	if game.tutorial.stage < 6:
		draw_tutorial()
	if game.menu in ["pause", "knockout"]:
		draw_menu()
	if game.menu in ["pause", "shop", "inventory"]:
		draw_service_menu()


func draw_objective() -> void:
	var origin := Vector2(28, 27)
	card(Rect2(origin, Vector2(356, 122)))
	if game.tutorial.stage < 6:
		text(origin + Vector2(16, 29), "ПЕРВАЯ МИССИЯ  /  ОБУЧЕНИЕ", 14, AMBER, true)
		text(origin + Vector2(16, 65), game.tutorial.objective(), 19, IVORY, true)
		return
	var index: int = game.nearest_yard
	var active: int = game.active_index
	var tone := RED if active >= 0 else AMBER
	draw_rect(Rect2(origin + Vector2(0, 17), Vector2(3, 29)), tone)
	text(origin + Vector2(16, 24), "СЕВЕРНЫЙ КВАРТАЛ", 13, tone, true)
	if active >= 0:
		var alive := 0
		for member in game.gangs[active].crew:
			if member.health > 0:
				alive += 1
		text(origin + Vector2(16, 53), "Бандиты преследуют Марика", 20, IVORY, true)
		text(origin + Vector2(16, 79), "Убеги или дай отпор   •   Бандитов %d/4" % alive, 13, MUTED)
		if game.gangs[active].unseen > 0.0:
			bar(Rect2(origin + Vector2(16, 98), Vector2(322, 6)), game.gangs[active].unseen / game.ESCAPE_TIME, AMBER)
		else:
			text(origin + Vector2(16, 104), District.YARD_NAMES[active], 13, RED)
	else:
		var service = game.services
		var goal: Vector3 = service.job_target()
		var stage: int = service.job_stage
		var title: String = ["Свободное исследование", "Чужой груз", "Чужой груз"][stage]
		var hint: String = ["Связной", "Забери груз из тайника",
			"Уйди от патруля" if game.wanted > 0 else "Отнеси груз связному"][stage]
		text(origin + Vector2(16, 55), title, 23, IVORY, true)
		text(origin + Vector2(16, 85), "%s  ·  %d м" % [hint,game.player.position.distance_to(goal)], 14, MINT)


func draw_player_panel() -> void:
	var origin := Vector2(28, size.y - 143)
	card(Rect2(origin, Vector2(279, 113)))
	text(origin + Vector2(15, 27), "МАРИК", 21, IVORY, true)
	text_right(origin + Vector2(262, 25), "%d / %d HP" % [game.player.health, game.player.max_health], 14, IVORY, true)
	bar(Rect2(origin + Vector2(15, 39), Vector2(249, 12)), float(game.player.health) / game.player.max_health, RED if game.player.health < 36 else MINT)
	text(origin + Vector2(15, 74), "ВЫНОСЛИВОСТЬ", 12, MUTED, true)
	text_right(origin + Vector2(262, 74), "%d%%" % int(game.player.stamina), 12, MUTED)
	bar(Rect2(origin + Vector2(15, 84), Vector2(249, 7)), game.player.stamina / 100.0, AMBER)


func draw_minimap() -> void:
	var panel := Rect2(Vector2(size.x - 267, 27), Vector2(239, 225))
	card(panel)
	var origin := panel.position
	text(origin + Vector2(13, 23), "КАРТА РАЙОНА", 13, IVORY, true)
	text_right(origin + Vector2(225, 23), "С ↑", 13, AMBER, true)
	map_surface(Rect2(origin + Vector2(11, 34), Vector2(217, 177)), false)


func draw_alerts() -> void:
	var reticle := size * 0.5
	var mark := AMBER if game.aim_marker else Color("#ebe3debb")
	draw_arc(reticle, 3.2 if game.aim_marker else 2.2, 0, TAU, 16, mark, 1.4, true)
	if game.toast_time > 0.0:
		var popup := Rect2(Vector2(size.x * 0.5 - 206, size.y * 0.70), Vector2(412, 47))
		card(popup)
		center_text(popup.position + Vector2(206, 29), game.toast, 19, game.toast_tint, true)
	if game.wanted > 0:
		var ribbon := Rect2(Vector2(size.x * 0.5 - 168, 27), Vector2(336, 85))
		card(ribbon, Color("#6a85b8"))
		var x := ribbon.get_center().x
		center_text(Vector2(x, 50), "РОЗЫСК  " + "◆".repeat(game.wanted) + "◇".repeat(3 - game.wanted), 16, BLUE, true)
		var caption := "Патруль идёт за Мариком"
		var alert_color := BLUE
		var fraction := 0.0
		if game.arrest > 0.0:
			caption = "Задержание"
			fraction = game.arrest / game.ARREST_TIME
			alert_color = RED
		elif game.hidden_time > 0.0:
			caption = "Патруль потерял след  ·  %d с" % ceili(game.SEARCH_TIME - game.hidden_time)
			fraction = game.hidden_time / game.SEARCH_TIME
		center_text(Vector2(x, 76), caption, 14, IVORY)
		bar(Rect2(ribbon.position + Vector2(17, 61), Vector2(302, 6)), fraction, alert_color)
	if game.home_near and game.wanted == 0 and game.tutorial.stage == 6:
		var prompt := Rect2(Vector2(size.x * 0.5 - 123, size.y - 115), Vector2(246, 40))
		card(prompt)
		center_text(prompt.position + Vector2(123, 26), "E   Отдохнуть дома", 15, MINT, true)


func draw_services() -> void:
	var service = game.services
	var p := Vector2(28, size.y - 196)
	card(Rect2(p, Vector2(279, 45)))
	text(p + Vector2(15, 27), "%d ₽   Сытость %d%%   [Tab] Вещи" % [service.money, service.food], 14, IVORY, true)
	if not service.prompt.is_empty() and game.menu.is_empty():
		center_text(Vector2(size.x * 0.5, size.y - 42), service.prompt, 17, IVORY, true)


func draw_tutorial() -> void:
	var mission = game.tutorial
	if mission.stage != 2:
		var hint: String = mission.prompt()
		if not hint.is_empty() and game.menu.is_empty():
			var box := Rect2(Vector2(size.x * 0.5 - 215, size.y - 85), Vector2(430, 42))
			card(box)
			center_text(box.get_center() + Vector2(0, 5), hint, 15, IVORY, true)
		return
	var frame := Rect2(Vector2(size.x * 0.5 - 350, size.y - 240), Vector2(700, 202))
	card(frame)
	var at := frame.position + Vector2(22, 30)
	text(at, "МАМА", 16, AMBER, true)
	if not mission.reply.is_empty():
		text(at + Vector2(0, 29), "Марик  ·  " + mission.reply, 15, MUTED)
	text(at + Vector2(0, 62), mission.dialogue(), 16, IVORY)
	if mission.round_index < 2:
		for i in range(2):
			text(at + Vector2(0, 104 + 28 * i), "%d  %s" % [i + 1, mission.ANSWERS[mission.round_index][i]], 17, MINT)
	else:
		text(at + Vector2(0, 115), "E  Встать и уйти к окну", 17, MINT)


func draw_service_menu() -> void:
	var service = game.services
	var start := Vector2(28, 27) if game.menu == "pause" else size * 0.5 - Vector2(179, 105)
	var lines: Array[String] = service.menu_lines()
	if game.menu == "inventory":
		start.y = (size.y - 49 - lines.size() * 29) * 0.5
	card(Rect2(start, Vector2(358, 49 + lines.size() * 29)))
	for i in range(lines.size()):
		text(start + Vector2(15, 31 + i * 29), lines[i], 16, IVORY, i == 0)


func expanded_map() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#101820e9"))
	var map_height := minf(size.y - 164.0, (size.x - 104.0) * MAP_SIZE.y / MAP_SIZE.x)
	var map_width := map_height * MAP_SIZE.x / MAP_SIZE.y
	var origin := Vector2((size.x - map_width) * 0.5, (size.y - map_height) * 0.5)
	var frame := Rect2(origin - Vector2(17, 54), Vector2(map_width + 34, map_height + 104))
	card(frame)
	text(origin + Vector2(0, -19), "СЕВЕРНЫЙ КВАРТАЛ", 22, IVORY, true)
	text_right(origin + Vector2(map_width, -20), "С ↑", 14, AMBER, true)
	map_surface(Rect2(origin, Vector2(map_width, map_height)), true)
	text(origin + Vector2(0, map_height + 32), "◆  Дом   ●  Заведения   ▴  Марик", 14, MINT)
	text_right(origin + Vector2(map_width, map_height + 32), "B  Закрыть", 14, MUTED)


func map_surface(rect: Rect2, expanded: bool) -> void:
	draw_texture_rect(MAP_TEXTURE, rect, false)
	draw_rect(rect, Color("#70858f"), false, 1.0)
	for site in game.services.SITES:
		var marker := map_point(site.pos, rect)
		draw_circle(marker, 4.0, BLUE, true, -1, true)
		if expanded:
			map_label(marker + Vector2(8, -8), site.name, IVORY)
	if game.tutorial.stage == 6:
		var job := map_point(game.services.job_target(), rect)
		draw_circle(job, 5.0, AMBER, true, -1.0, true)
		if expanded:
			map_label(job + Vector2(8, -8), "Тайник" if game.services.job_stage == 1 else "Связной", AMBER)
	var home := map_point(District.HOME, rect)
	draw_colored_polygon(PackedVector2Array([home + Vector2(0, -6), home + Vector2(6, 0),
		home + Vector2(0, 6), home + Vector2(-6, 0)]), AMBER)
	if expanded:
		map_label(home + Vector2(-6, 25), "Дом Марика", AMBER)
	if game.wanted > 0:
		for guard in game.officers:
			if guard.role_state == "chase":
				draw_circle(map_point(guard.global_position, rect), 3.0, BLUE, true, -1, true)
	var point := map_point(game.player.global_position, rect)
	var arrow := PackedVector2Array()
	var heading: float = -game.player.rotation.y
	for corner in [Vector2(0, -9), Vector2(5.5, 6), Vector2(0, 3.8), Vector2(-5.5, 6)]:
		arrow.append(point + corner.rotated(heading))
	draw_circle(point, 8.0, INK, true, -1, true)
	draw_colored_polygon(arrow, Color("#fbf9ed"))


func map_point(position: Vector3, rect: Rect2) -> Vector2:
	var relative := (Vector2(position.x, position.z) - MAP_MIN) / MAP_SIZE
	return rect.position + relative.clamp(Vector2(0.028, 0.028), Vector2(0.972, 0.972)) * rect.size


func map_label(at: Vector2, caption: String, tint: Color) -> void:
	var width := regular.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	draw_rect(Rect2(at - Vector2(4, 13), Vector2(width + 8, 18)), Color("#111c26dc"))
	text(at, caption, 13, tint)


func draw_menu() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#101720bf"))
	var center := size * 0.5
	var frame := Rect2(center - Vector2(226, 154), Vector2(452, 311))
	card(frame, Color("#708491"))
	var heading := "Пауза"
	var sub := "Дом Марика · Северный квартал"
	if game.menu == "knockout":
		heading = "Марик на земле"
		sub = "Марик вернётся домой с полным здоровьем"
	elif game.menu == "arrest":
		heading = "Марик задержан"
		sub = "Патруль догнал Марика"
	center_text(center + Vector2(0, -96), "МАРИК   /   СЕВЕРНЫЙ КВАРТАЛ", 13, AMBER, true)
	center_text(center + Vector2(0, -50), heading, 36, IVORY, true)
	center_text(center + Vector2(0, -15), sub, 15, MUTED)


func bar(rect: Rect2, value: float, tint: Color) -> void:
	draw_style_box(style(Color("#364451"), Color.TRANSPARENT, 3), rect)
	if value > 0.0:
		var fill := rect
		fill.size.x *= clampf(value, 0.0, 1.0)
		draw_style_box(style(tint, Color.TRANSPARENT, 3), fill)


func card(rect: Rect2, edge := Color("#536471")) -> void:
	draw_style_box(style(Color("#131e2aec"), edge, 6), rect)


func style(fill: Color, edge: Color, radius: int) -> StyleBoxFlat:
	var shape := StyleBoxFlat.new()
	shape.bg_color = fill
	shape.border_color = edge
	shape.set_border_width_all(1 if edge.a > 0 else 0)
	shape.set_corner_radius_all(radius)
	return shape


func text(at: Vector2, caption: String, points: int, tint: Color, heavy := false) -> void:
	draw_string(bold if heavy else regular, at, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, points, tint)


func text_right(at: Vector2, caption: String, points: int, tint: Color, heavy := false) -> void:
	var font := bold if heavy else regular
	var width := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
	text(at - Vector2(width, 0), caption, points, tint, heavy)


func center_text(at: Vector2, caption: String, points: int, tint: Color, heavy := false) -> void:
	var font := bold if heavy else regular
	var width := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
	text(at - Vector2(width * 0.5, 0), caption, points, tint, heavy)
