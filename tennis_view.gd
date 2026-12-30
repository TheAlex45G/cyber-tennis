extends Node2D

const Match = preload("res://tennis_match.gd")

const INK := Color("#101324")
const PANEL := Color("#191d32")
const LINE := Color("#30364f")
const TEXT := Color("#f4efff")
const MUTED := Color("#a4a8c6")
const FAINT := Color("#757d9e")
const MINT := Color("#76f4cd")
const CORAL := Color("#ff997e")
const YELLOW := Color("#fbf493")
const ICE := Color("#a2e8ff")

const ARENA := Rect2(22, 92, 916, 440)
const COURT_CENTER := Vector2(480, 326)
const MATCH_FRAMING := Transform2D(Vector2(1.12, 0), Vector2(0, 1.04), Vector2(-57.6, -21))
const TITLE_COURT := Transform2D(Vector2(0.75, 0), Vector2(0, 0.92), Vector2(310, 13))
const SLOW_ZOOM := 0.07
const ZOOM_IN_TIME := 0.12
const ZOOM_OUT_TIME := 0.20
const SOLO_BUTTON := Rect2(56, 285, 302, 52)
const NETWORK_BUTTON := Rect2(56, 347, 302, 47)
const SETTINGS_BUTTON := Rect2(56, 404, 302, 47)
const TITLE_SOUND_BUTTON := Rect2(862, 65, 39, 37)
const PAUSE_BUTTON := Rect2(887, 30, 45, 38)
const SOUND_BUTTON := Rect2(834, 30, 45, 38)
const RESUME_BUTTON := Rect2(350, 305, 260, 39)
const RESET_BUTTON := Rect2(350, 352, 260, 36)
const HOME_BUTTON := Rect2(350, 396, 260, 36)

var _display := SystemFont.new()
var _regular := SystemFont.new()
var _mono := SystemFont.new()
var _zoom_progress := 0.0
var _camera_focus := COURT_CENTER
var _court_transform := MATCH_FRAMING
var _menu_selection := 0
var _menu_time := 0.0

@onready var game: Match = get_parent()


func _ready() -> void:
	_display.font_names = ["Avenir Next", "Arial", "DejaVu Sans"]
	_display.font_weight = 800
	_regular.font_names = ["Arial", "Liberation Sans", "DejaVu Sans"]
	_regular.font_weight = 600
	_mono.font_names = ["Menlo", "Consolas", "DejaVu Sans Mono"]
	_mono.font_weight = 700


func _process(delta: float) -> void:
	if game.in_menu:
		_menu_time += delta
		_zoom_progress = 0.0
		_camera_focus = COURT_CENTER
		_court_transform = MATCH_FRAMING
	elif not game.paused:
		_update_camera(delta)
	queue_redraw()


func _update_camera(delta: float) -> void:
	if game.slow_left > 0.0:
		var runner := MATCH_FRAMING * (_project(game.players[game.slow_player].feet) - Vector2(0, 16))
		var incoming := MATCH_FRAMING * _ball_screen(game.ball, game.ball_height)
		var focus := runner.lerp(incoming, 0.56)
		_camera_focus = _camera_focus.lerp(focus, 1.0 - exp(-delta * 18.0))
		_zoom_progress = move_toward(_zoom_progress, 1.0, delta / ZOOM_IN_TIME)
	else:
		_zoom_progress = move_toward(_zoom_progress, 0.0, delta / ZOOM_OUT_TIME)
		if _zoom_progress == 0.0:
			_camera_focus = COURT_CENTER

	var zoom := 1.0 + SLOW_ZOOM * smoothstep(0.0, 1.0, _zoom_progress)
	var offset := _camera_focus * (1.0 - zoom)
	var court_bottom := (MATCH_FRAMING * _project(Vector2(0, Match.APRON_END + 10.0))).y
	offset.y = minf(offset.y, ARENA.end.y - 2.0 - court_bottom * zoom)
	_court_transform = Transform2D(Vector2(zoom, 0), Vector2(0, zoom), offset) * MATCH_FRAMING


func menu_key(key: int, action: StringName) -> void:
	if action == &"confirm" or action == &"drive":
		_activate_menu_item()
	elif action == &"move_up" or (action == &"" and key == KEY_UP):
		_menu_selection = posmod(_menu_selection - 1, 3)
	elif action == &"move_down" or (action == &"" and key in [KEY_DOWN, KEY_TAB]):
		_menu_selection = posmod(_menu_selection + 1, 3)


func _activate_menu_item() -> void:
	match _menu_selection:
		0: game.start_solo()
		1: game.lobby.toggle_panel()
		2: game.settings_panel.open(game.settings)


func click(at: Vector2) -> void:
	if game.in_menu:
		if SOLO_BUTTON.has_point(at):
			_menu_selection = 0
			_activate_menu_item()
		elif NETWORK_BUTTON.has_point(at):
			_menu_selection = 1
			_activate_menu_item()
		elif SETTINGS_BUTTON.has_point(at):
			_menu_selection = 2
			_activate_menu_item()
		elif TITLE_SOUND_BUTTON.has_point(at):
			game.toggle_sound()
		return
	if game.paused or game.phase == Match.Phase.FINISHED:
		if RESUME_BUTTON.has_point(at):
			game.primary_action()
		elif RESET_BUTTON.has_point(at) and game.paused:
			game.reset_match()
		elif HOME_BUTTON.has_point(at):
			game.return_to_menu()
		return
	if SOUND_BUTTON.has_point(at):
		game.toggle_sound()
	elif PAUSE_BUTTON.has_point(at):
		game.toggle_pause()


func _draw() -> void:
	if not is_instance_valid(game):
		return
	draw_rect(Rect2(0, 0, 960, 600), INK)
	if game.in_menu:
		_draw_title_screen()
		return
	_draw_match_header()
	_draw_arena()
	_draw_match_meters()
	if game.point_banner_left > 0.0 and game.phase != Match.Phase.FINISHED:
		_draw_point_banner()
	if game.paused or game.phase == Match.Phase.FINISHED:
		_draw_overlay()


func _box(box: Rect2, fill: Color, border: Color = LINE) -> void:
	draw_rect(box, fill)
	draw_rect(box, border, false)


func _pixel(x: float, y: float, w: float, h: float, tone: Color) -> void:
	draw_rect(Rect2(roundf(x), roundf(y), w, h), tone)


func _text(value: String, at: Vector2, size: int, tone: Color = TEXT, font: Font = null) -> void:
	draw_string(_regular if font == null else font, at.round(), value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, tone)


func _center(value: String, at: Vector2, size: int, tone: Color = TEXT, font: Font = null) -> void:
	var face := _regular if font == null else font
	var width := face.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	_text(value, at - Vector2(width * 0.5, 0), size, tone, face)


func _rule(a: Vector2, b: Vector2, tone: Color, thickness: float = 1.0) -> void:
	draw_line(a.round(), b.round(), tone, thickness)


func _key(value: String, at: Vector2, width: float, tone: Color = MUTED) -> void:
	var box := Rect2(at, Vector2(width, 21))
	_box(box, Color("#232941"))
	_pixel(at.x + 1, at.y + 19, width - 2, 1, Color("#101525"))
	draw_string(_mono, at + Vector2(4, 15), value, HORIZONTAL_ALIGNMENT_CENTER, width - 8.0, 11, tone)


func _key_width(value: String, max_width: float) -> float:
	return clampf(ceilf(_mono.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x) + 13.0, 27.0, max_width)


func _team(team: int) -> Color:
	return MINT if team == 0 else CORAL


func _draw_title_screen() -> void:
	_draw_title_court()
	_draw_logo(Vector2(56, 75))
	_text("CYBER", Vector2(51, 183), 77, TEXT, _display)
	_text("TENNIS", Vector2(51, 255), 77, MINT, _display)
	_menu_button(SOLO_BUTTON, "ИГРАТЬ С БОТОМ", _menu_selection == 0)
	_menu_button(NETWORK_BUTTON, "СЕТЕВАЯ ИГРА", _menu_selection == 1)
	_menu_button(SETTINGS_BUTTON, "НАСТРОЙКИ", _menu_selection == 2)
	_text("МАТЧ ДО 7 ОЧКОВ · ПРЕИМУЩЕСТВО В 2", Vector2(56, 478), 11, MUTED, _mono)
	_text("ТОЧНЫЙ УДАР +%d  /  ЗАМЕДЛЕНИЕ −%d" % [Match.STAMINA_GAIN, Match.SLOW_COST],
		Vector2(56, 500), 11, MUTED, _mono)

	_rule(Vector2(56, 526), Vector2(908, 526), LINE)
	var movement := PackedStringArray()
	for action: StringName in [&"move_up", &"move_left", &"move_down", &"move_right"]:
		movement.append(game.settings.key_label(action))
	_control_hint("/".join(movement), "Движение и прицел", Vector2(56, 549), 128)
	_control_hint(game.settings.key_label(&"drive"), "Подача и удар", Vector2(322, 549), 80)
	_control_hint(game.settings.key_label(&"slice"), "Слайс", Vector2(506, 549), 80)
	_control_hint(game.settings.key_label(&"dash"), "Рывок", Vector2(639, 549), 78)
	_control_hint(game.settings.key_label(&"pause"), "Меню", Vector2(770, 549), 78)
	_icon_button(TITLE_SOUND_BUTTON, true)


func _draw_title_court() -> void:
	var frame := Rect2(420, 53, 494, 445)
	_box(frame, Color("#181a2e"), Color("#343956"))
	for i in range(10):
		var y := 63 + i * 43
		_pixel(421, y, 492, 20, Color("#1b2038"))
	_pixel(421, 53, 96, 2, Color("#518d87"))
	_pixel(819, 496, 94, 2, Color("#6e578d"))

	draw_set_transform_matrix(TITLE_COURT)
	_draw_court()
	_draw_player(1, TITLE_COURT, true)
	_draw_net()
	_draw_player(0, TITLE_COURT, true)
	var travel := fmod(_menu_time * 0.63 + 0.56, 1.0)
	for i in range(8, -1, -1):
		var t := maxf(0.0, travel - i * 0.03)
		var ground := Vector2(-89, 160).lerp(Vector2(119, -161), t)
		var at := _ball_screen(ground, 8.0 + 170.0 * t * (1.0 - t))
		var size_px := 7 if i == 0 else 3
		_pixel(at.x - size_px * 0.5, at.y - size_px * 0.5, size_px, size_px, Color(YELLOW, 1.0 - i * 0.105))
	draw_set_transform_matrix(Transform2D.IDENTITY)


func _draw_logo(at: Vector2) -> void:
	var x := at.x
	var y := at.y
	_pixel(x, y - 13, 32, 35, Color("#223342"))
	_pixel(x + 1, y - 12, 30, 33, Color("#172532"))
	_pixel(x + 4, y - 8, 23, 1, Color("#3b5358"))
	_pixel(x + 19, y - 5, 5, 3, MINT)
	_pixel(x + 16, y - 2, 5, 3, MINT)
	_pixel(x + 13, y + 1, 9, 4, MINT)
	_pixel(x + 12, y + 5, 7, 3, MINT)
	_pixel(x + 9, y + 8, 7, 3, MINT)
	_pixel(x + 7, y + 11, 5, 3, MINT)
	_pixel(x + 23, y + 8, 3, 3, YELLOW)


func _draw_match_header() -> void:
	var local := game.local_player()
	var team := game.team_of(local)
	var left_name := game.player_name(local)
	var right_name := game.player_name(1 - team)
	if game.players.size() == Match.Network.MAX_PLAYERS:
		left_name = Match.Network.team_name(team)
		right_name = Match.Network.team_name(1 - team)
	_draw_score(team, Rect2(299, 18, 168, 65), left_name)
	_draw_score(1 - team, Rect2(493, 18, 168, 65), right_name)
	_pixel(478, 44, 4, 4, FAINT)
	_pixel(478, 54, 4, 4, FAINT)
	_icon_button(SOUND_BUTTON, true)
	_icon_button(PAUSE_BUTTON, false)


func _draw_score(team: int, box: Rect2, name_text: String) -> void:
	var color := _team(team)
	var won_point := game.phase == Match.Phase.POINT and game.point_winner == team
	var fill := Color("#191e33").lerp(color, 0.18) if won_point else PANEL
	_box(box, fill, color if won_point else LINE)
	_pixel(box.position.x + 1, box.position.y + 1, box.size.x - 2, 2, color)
	draw_string(_regular, box.position + Vector2(7, 18), name_text, HORIZONTAL_ALIGNMENT_CENTER, box.size.x - 14, 12, TEXT)
	_center(str(game.score[team]), box.get_center() + Vector2(0, 15), 29, TEXT, _mono)
	if game.team_of(game.server) == team and game.phase == Match.Phase.READY:
		_pixel(box.get_center().x - 4, box.end.y - 8, 8, 3, color)


func _draw_point_banner() -> void:
	var box := Rect2(22, 18, 264, 65)
	var accent := _team(game.point_winner)
	_box(box, INK, accent)
	var team := game.team_of(game.local_player())
	var name_text := "Очко · %s" % game.player_name(game.point_scorer)
	var text_width := box.size.x - 20
	var natural_width := _regular.get_string_size(name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	var font_size := floori(16.0 * minf(1.0, text_width / maxf(1.0, natural_width)))
	draw_string(_regular, box.position + Vector2(10, 23), name_text, HORIZONTAL_ALIGNMENT_CENTER, text_width, font_size, TEXT)
	_center("%d  :  %d" % [game.score[team], game.score[1 - team]], box.get_center() + Vector2(0, 20), 20, accent, _mono)


func _project(point: Vector2) -> Vector2:
	point *= game.side(game.local_player())
	var depth := (point.y + 244.0) / 488.0
	var width_scale := lerpf(0.99, 1.47, depth)
	var y := 148.0 + 374.0 * depth * (0.81 + 0.19 * depth)
	return Vector2(480.0 + point.x * width_scale, y)


func _plane(x1: float, y1: float, x2: float, y2: float, tone: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		_project(Vector2(x1, y1)).round(), _project(Vector2(x2, y1)).round(),
		_project(Vector2(x2, y2)).round(), _project(Vector2(x1, y2)).round(),
	]), tone)


func _court_line(a: Vector2, b: Vector2, tone: Color, thickness: float = 2.0) -> void:
	_rule(_project(a), _project(b), tone, thickness)


func _draw_arena() -> void:
	_box(ARENA, Color("#14172a"))
	_draw_stadium()
	draw_set_transform_matrix(_court_transform)
	_draw_court()
	_draw_landing()
	var local := game.local_player()
	var near_ball := game.ball.y * game.side(local) >= 0.0
	_draw_side_players(1 - game.team_of(local))
	if not near_ball:
		_draw_ball()

	_draw_net()
	_draw_side_players(game.team_of(local))
	if near_ball:
		_draw_ball()
	draw_set_transform_matrix(Transform2D.IDENTITY)

	if _zoom_progress > 0.0:
		_draw_slow_vignette()


func _draw_side_players(team: int) -> void:
	var indices: Array[int] = []
	for i in range(team, game.players.size(), 2):
		indices.append(i)
	var facing := game.side(game.local_player())
	indices.sort_custom(func(a: int, b: int) -> bool:
		return game.players[a].feet.y * facing < game.players[b].feet.y * facing
	)
	for i in indices:
		_draw_player(i, _court_transform)


func _draw_slow_vignette() -> void:
	var inner := ARENA.grow(-2.0)
	for i in range(8):
		var falloff := 1.0 - float(i) / 8.0
		var shade := Color(INK, 0.34 * _zoom_progress * falloff * falloff)
		_pixel(inner.position.x + i * 21, inner.position.y, 21, inner.size.y, shade)
		_pixel(inner.end.x - (i + 1) * 21, inner.position.y, 21, inner.size.y, shade)
		_pixel(inner.position.x, inner.position.y + i * 7, inner.size.x, 7, shade)
		_pixel(inner.position.x, inner.end.y - (i + 1) * 7, inner.size.x, 7, shade)


func _draw_stadium() -> void:
	for i in range(10):
		var y := 115 + i * 39
		_pixel(23, y, 914, 20, Color("#171a2f") if i % 2 == 0 else Color("#15192b"))
	_rule(Vector2(23, 167), Vector2(937, 167), LINE)
	_rule(Vector2(23, 485), Vector2(937, 485), Color("#242b46"))
	for i in range(24):
		var x := 38 + i * 38
		_pixel(x, 118, 25, 15, Color("#222940"))
		_pixel(x + 1, 119, 23, 3, Color("#303650"))
		_pixel(x + 3, 123, 19, 7, Color("#1a2036"))
	for s: int in [-1, 1]:
		var rail := 480 + s * 241
		var far_corner := 480 + s * 314
		var near_corner := 480 + s * 345
		draw_colored_polygon(PackedVector2Array([
			Vector2(rail, 157), Vector2(far_corner, 157),
			Vector2(near_corner, 512), Vector2(480 + s * 278, 512),
		]), Color("#202642"))
		_rule(Vector2(far_corner, 157), Vector2(near_corner, 512), Color("#383e5c"), 2)
		_rule(Vector2(rail, 158), Vector2(480 + s * 278, 512), Color("#343b5b"), 2)
		for i in range(10):
			var fraction := float(i) / 10.0
			var y := roundf(170.0 + i * 34)
			var a := 480 + s * lerpf(247.0, 276.0, fraction)
			var b := 480 + s * lerpf(312.0, 342.0, fraction)
			_rule(Vector2(a, y), Vector2(b, y), Color("#343a57"), 3)
			_rule(Vector2(a, y + 4), Vector2(b, y + 4), Color("#11182b"), 3)
			for j in range(4):
				var x := lerpf(a, b, (j + 0.5) / 4.0)
				var lamp := Color("#5c858c") if (i + j * 3) % 5 == 0 else Color("#414668")
				_pixel(x - 3, y - 5, 6, 3, lamp)
		for i in range(7):
			var x := 480 + s * (100 + i * 30)
			_pixel(x - 5, 517, 10, 2, Color("#4a4268"))
	_pixel(23, 106, 914, 2, Color("#363b56"))
	for p in [Vector2(23, 106), Vector2(929, 106), Vector2(23, 525), Vector2(929, 525)]:
		_pixel(p.x, p.y, 8, 2, Color("#726d9b"))


func _draw_court() -> void:
	var wing := Match.APRON_HALF_WIDTH
	var end := Match.APRON_END
	var edge := Match.COURT_HALF_WIDTH
	var base := Match.BASELINE
	_plane(-wing - 5, -end, wing + 5, end + 7, Color("#111426"))
	_plane(-wing, -end, wing, end, Color("#33315e"))
	_plane(-wing + 3, -end + 4, wing - 3, end - 4, Color("#3e396b"))
	_court_line(Vector2(-wing, -end), Vector2(wing, -end), Color("#676290"))
	_court_line(Vector2(-wing, end), Vector2(wing, end), Color("#69638e"))
	_court_line(Vector2(-wing, -end), Vector2(-wing, end), Color("#695d94"))
	_court_line(Vector2(wing, -end), Vector2(wing, end), Color("#695d94"))

	for i in range(12):
		var depth := -base + i * (base * 2.0 / 12.0)
		var end_depth := depth + base * 2.0 / 12.0
		var tone := Color("#51488d").lerp(Color("#6753a2"), float(i) / 11.0)
		if i % 2 == 0:
			tone = tone.lightened(0.026)
		_plane(-edge, depth, edge, end_depth, tone)
		if i % 2 == 1:
			for mark in [-1, 1]:
				var x: float = mark * (edge + 16.0)
				_plane(x - 4, depth + 10, x + 4, depth + 13, Color("#6b6294"))

	var paint := Color("#c6bce6")
	var service := Color("#a99cce")
	for mark in [-1, 1]:
		var x: float = mark * edge
		var y: float = mark * base
		_court_line(Vector2(x, -base), Vector2(x, base), paint)
		_court_line(Vector2(-edge, y), Vector2(edge, y), paint)
		_court_line(Vector2(-edge, y * 0.57), Vector2(edge, y * 0.57), service)
		_court_line(Vector2(0, y), Vector2(0, y - mark * 7), paint)
		for step in range(4):
			var sideline_x: float = mark * (wing - 11.0 - step * 3)
			_plane(sideline_x - 1, -end + 5, sideline_x + 1, -end + 10, Color("#7870a4"))
			_plane(sideline_x - 1, end - 10, sideline_x + 1, end - 5, Color("#7870a4"))
		var team_color := _team(0 if mark > 0 else 1).darkened(0.33)
		for corner in [-1, 1]:
			var led_x: float = corner * (wing - 8.0)
			var led_y: float = mark * (end - 8.0)
			_court_line(Vector2(led_x, led_y), Vector2(led_x - corner * 23.0, led_y), team_color)
			_court_line(Vector2(led_x, led_y), Vector2(led_x, led_y - mark * 12.0), team_color)
	_court_line(Vector2(0, -base * 0.57), Vector2(0, base * 0.57), service)


func _draw_net() -> void:
	var facing := game.side(game.local_player())
	var left := _project(Vector2(-166 * facing, 0)).round()
	var right := _project(Vector2(166 * facing, 0)).round()
	var top := left.y - 17
	_pixel(left.x + 2, left.y + 2, right.x - left.x - 3, 4, Color("#2222418a"))
	_pixel(left.x, top, right.x - left.x, 17, Color("#161b35bb"))
	for x in range(int(left.x) + 4, int(right.x), 5):
		_pixel(x, top + 2, 1, 14, Color("#8987b0a0"))
	for y in range(int(top) + 3, int(left.y), 4):
		_pixel(left.x + 2, y, right.x - left.x - 3, 1, Color("#8a88b18f"))
	_pixel(left.x, top, right.x - left.x, 2, Color("#e1daf7"))
	_pixel(left.x, left.y - 1, right.x - left.x, 1, Color("#aaa2cb"))
	for p in [left, right]:
		_pixel(p.x - 4, p.y - 20, 8, 24, Color("#21223e"))
		_pixel(p.x - 2, p.y - 20, 4, 22, Color("#b3a8d5"))
		_pixel(p.x - 3, p.y - 22, 6, 3, Color("#f2def1"))


func _draw_landing() -> void:
	if game.phase == Match.Phase.RALLY and game.bounce_count == 0:
		var at := _project(game.shot_target).round()
		var tint := YELLOW
		tint.a = 0.62 + sin(game.world_time * 14.0) * 0.18
		_landing_brackets(at, 13, 7, tint)
		_pixel(at.x - 2, at.y, 5, 1, tint)
		_pixel(at.x, at.y - 2, 1, 5, tint)
	if game.impact_time > 0.0:
		var pos := _project(game.impact_pos).round()
		var progress := 1.0 - game.impact_time / 0.26
		_landing_brackets(pos, 10 + progress * 13, 5 + progress * 7, Color(YELLOW, 1.0 - progress))


func _landing_brackets(at: Vector2, half_width: float, half_height: float, tint: Color) -> void:
	for x_side in [-1, 1]:
		for y_side in [-1, 1]:
			var corner := at + Vector2(x_side * half_width, y_side * half_height)
			_rule(corner, corner - Vector2(x_side * 5, 0), tint)
			_rule(corner, corner - Vector2(0, y_side * 3), tint)


func _ball_screen(ground: Vector2, elevation: float) -> Vector2:
	return (_project(ground) - Vector2(0, elevation * 0.85)).round()


func _draw_ball() -> void:
	if game.phase == Match.Phase.POINT and (absf(game.ball.x) > 190.0 or absf(game.ball.y) > 235.0):
		return
	var ground := _project(game.ball).round()
	var slow := game.slow_left > 0.0
	var tone := ICE if slow else YELLOW
	_pixel(ground.x - 4, ground.y - 1, 8, 3, Color("#17173185"))
	if game.phase == Match.Phase.RALLY:
		for i in game.trail.size():
			var sample: Vector3 = game.trail[i]
			var trail_at := _ball_screen(Vector2(sample.x, sample.y), sample.z)
			var alpha := lerpf(0.14, 0.62, float(i + 1) / float(game.trail.size()))
			var pixel_size := 2 if i < 4 else 3
			_pixel(trail_at.x - 1, trail_at.y - 1, pixel_size, pixel_size, Color(tone, alpha))

	var at := _ball_screen(game.ball, game.ball_height)
	if slow:
		var extent := 8.0 + floorf(9.0 * game.slow_left / Match.SLOW_DURATION)
		_landing_brackets(at, extent, extent, Color(ICE, 0.82))
	_pixel(at.x - 2, at.y - 5, 5, 11, Color("#312344"))
	_pixel(at.x - 5, at.y - 2, 11, 5, Color("#312344"))
	_pixel(at.x - 3, at.y - 3, 7, 7, tone)
	_pixel(at.x - 2, at.y - 3, 3, 3, Color("#fffce1"))
	_pixel(at.x + 1, at.y + 1, 2, 2, tone.darkened(0.2))


func _draw_player(player_index: int, framing: Transform2D, preview := false) -> void:
	var player := game.players[player_index]
	var at := _project(player.feet).round()
	var color := _team(game.team_of(player_index))
	var shirt_color := game.player_shirt(player_index, color)
	var dark := color.darkened(0.55)
	var lit := color.lightened(0.33)
	var outline := Color("#171a30")
	var focused := not preview and game.is_receiving(player_index) and game.slow_left > 0.0
	var unit := 2.0 if player_index == game.local_player() else 1.65
	var step := 0
	if not preview and player.dash_left > 0.0:
		var streak := ICE if focused else color
		var traveled := (Match.DASH_DURATION - player.dash_left) * Match.DASH_SPEED
		for i in range(4, 0, -1):
			var distance := i * 12.0
			if distance > traveled:
				continue
			var mark := _project(player.feet - player.dash_direction * distance).round()
			if focused:
				_draw_dash_echo(mark, unit, Color(streak, 0.49 - i * 0.09))
			else:
				_pixel(mark.x - 6, mark.y - 8, 12, 3, Color(streak, 0.62 - i * 0.10))
				_pixel(mark.x - 3, mark.y - 15, 6, 2, Color(streak, 0.46 - i * 0.08))
		step = -2
	elif player.direction.length() > 0.18:
		step = 2 if int(player.animation_time * 12.0) % 2 == 0 else -2
	if not preview and game.can_contact(player_index):
		var ring := YELLOW if game.perfect_contact(player_index) else color
		_landing_brackets(at, 15, 6, ring)
	else:
		_pixel(at.x - 12, at.y - 3, 24, 6, Color("#24204480"))
		_pixel(at.x - 6, at.y - 4, 12, 1, Color("#24204480"))
		if focused:
			_landing_brackets(at, 15, 6, Color(ICE, 0.62))
		elif not preview and game.phase == Match.Phase.READY and game.server == player_index:
			var pulse := 0.46 + sin(game.world_time * 7.0) * 0.22
			_landing_brackets(at, 14, 5, Color(color, pulse))

	var sprite := Transform2D(0.0, Vector2(unit, unit), 0.0, at)
	draw_set_transform_matrix(framing * sprite)
	draw_rect(Rect2(-4, -7, 8, 6), outline)
	draw_rect(Rect2(-4, -4, 3, 4 + step * 0.5), Color("#e6e2f6"))
	draw_rect(Rect2(1, -4, 3, 4 - step * 0.5), Color("#e6e2f6"))
	draw_rect(Rect2(-5, -1 + step * 0.5, 4, 2), outline)
	draw_rect(Rect2(1, -1 - step * 0.5, 4, 2), outline)

	draw_rect(Rect2(-5, -12, 10, 7), outline)
	draw_rect(Rect2(-4, -12, 8, 6), shirt_color)
	draw_rect(Rect2(-3, -8, 7, 2), shirt_color.darkened(0.55))
	draw_rect(Rect2(-5, -11, 2, 4), Color("#e5a498"))
	draw_rect(Rect2(4, -11, 2, 4), Color("#e5a498"))

	draw_rect(Rect2(-4, -18, 8, 7), outline)
	draw_rect(Rect2(-3, -17, 6, 5), Color("#ebb6a1"))
	if game.team_of(player_index) == 0:
		draw_rect(Rect2(-3, -18, 6, 3), dark)
		draw_rect(Rect2(-4, -16, 8, 2), color)
		draw_rect(Rect2(-2, -17, 4, 1), lit)
		draw_rect(Rect2(-1, -14, 1, 1), outline)
		draw_rect(Rect2(2, -14, 1, 1), outline)
	else:
		draw_rect(Rect2(-3, -18, 6, 3), Color("#703b51"))
		draw_rect(Rect2(-4, -16, 8, 2), color)
		draw_rect(Rect2(-2, -14, 4, 1), Color("#72485b"))

	var ball_offset := (game.ball.x - player.feet.x) * game.side(game.local_player())
	var racket_side := -1 if game.phase == Match.Phase.RALLY and ball_offset < -4.0 else 1
	var racket_height := -16 if player.swing > 0.0 else -12
	var racket_x: int = racket_side * (8 if player.swing > 0.0 else 7)
	draw_rect(Rect2(mini(4 * racket_side, racket_x), racket_height + 4, 4, 2), outline)
	draw_rect(Rect2(racket_x - 2, racket_height - 1, 5, 7), outline)
	draw_rect(Rect2(racket_x - 1, racket_height, 3, 4), YELLOW if player.swing_perfect and player.swing > 0.0 else lit)
	draw_rect(Rect2(racket_x, racket_height + 1, 1, 2), dark)
	draw_set_transform_matrix(framing)

	if not preview and game.shot_hitter == player_index and player.swing_perfect and game.hit_time > 0.0:
		var progress := 1.0 - game.hit_time / 0.47
		var impact := at + Vector2(racket_x, racket_height) * unit
		var tint := Color(YELLOW, 1.0 - progress)
		for offset: Vector2 in [Vector2(-6, -4), Vector2(3, -7), Vector2(6, -1), Vector2(1, 6)]:
			var spark := impact + offset * (1.0 + progress * 2.0)
			_pixel(spark.x, spark.y, 2, 2, tint)

	if not preview and game.players.size() == Match.Network.MAX_PLAYERS:
		var nickname := game.player_name(player_index)
		var width := minf(140.0, _regular.get_string_size(nickname, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 12.0)
		var label_box := Rect2(at.x - width * 0.5, at.y - unit * 18.0 - 19.0, width, 16)
		_box(label_box, Color("#101324de"), color.darkened(0.40))
		draw_string(_regular, label_box.position + Vector2(4, 12), nickname, HORIZONTAL_ALIGNMENT_CENTER, width - 8, 11, TEXT)


func _draw_dash_echo(at: Vector2, unit: float, tint: Color) -> void:
	_pixel(at.x - 3 * unit, at.y - 17 * unit, 6 * unit, 5 * unit, tint)
	_pixel(at.x - 4 * unit, at.y - 12 * unit, 8 * unit, 7 * unit, tint)
	_pixel(at.x - 4 * unit, at.y - 5 * unit, 3 * unit, 4 * unit, tint)
	_pixel(at.x + unit, at.y - 5 * unit, 3 * unit, 5 * unit, tint)


func _control_hint(key: String, hint: String, at: Vector2, max_width: float) -> void:
	var width := _key_width(key, max_width)
	_key(key, at, width, TEXT)
	_text(hint, at + Vector2(width + 8, 15), 12, MUTED)


func _menu_button(box: Rect2, label: String, selected: bool) -> void:
	var active := selected or box.has_point(get_global_mouse_position())
	var tone := INK if active else TEXT
	_box(box, MINT if active else PANEL, MINT if active else LINE)
	var center_y := box.get_center().y
	_pixel(box.position.x + 16, center_y - 4, 7, 7, tone if active else MINT)
	_text(label, Vector2(box.position.x + 34, center_y + 6), 16, tone, _mono)
	_rule(Vector2(box.end.x - 34, center_y), Vector2(box.end.x - 17, center_y), tone, 2)
	_rule(Vector2(box.end.x - 23, center_y - 6), Vector2(box.end.x - 17, center_y), tone, 2)
	_rule(Vector2(box.end.x - 17, center_y), Vector2(box.end.x - 23, center_y + 6), tone, 2)


func _icon_button(box: Rect2, speaker: bool) -> void:
	var hover := box.has_point(get_global_mouse_position())
	_box(box, PANEL.lightened(0.10) if hover else PANEL, MINT.darkened(0.4) if hover else LINE)
	var at := box.get_center()
	var tone := TEXT if hover else MUTED
	if speaker:
		_pixel(at.x - 9, at.y - 3, 4, 6, tone)
		_pixel(at.x - 5, at.y - 6, 4, 12, tone)
		if game.sound_enabled:
			_pixel(at.x + 2, at.y - 3, 2, 6, tone)
			_pixel(at.x + 6, at.y - 5, 2, 10, tone)
		else:
			_rule(at + Vector2(1, -4), at + Vector2(7, 4), tone)
			_rule(at + Vector2(7, -4), at + Vector2(1, 4), tone)
	else:
		_pixel(at.x - 6, at.y - 6, 4, 12, tone)
		_pixel(at.x + 2, at.y - 6, 4, 12, tone)


func _draw_match_meters() -> void:
	_rule(Vector2(22, 541), Vector2(938, 541), LINE)
	var local := game.local_player()
	if game.players.size() == Match.Network.MAX_PLAYERS:
		var team := game.team_of(local)
		var order := [local, (local + 2) % game.players.size(), 1 - team, 3 - team]
		for i in order.size():
			var player: int = order[i]
			var at := Vector2(31 + i * 228, 560)
			_text(game.player_name(player), at, 12, _team(game.team_of(player)))
			_draw_stamina(player, Rect2(at + Vector2(0, 7), Vector2(214, 18)))
	elif game.network.state == Match.Network.State.PLAYING:
		_draw_stamina(local, Rect2(149, 555, 309, 30))
		_draw_stamina(1 - local, Rect2(502, 555, 309, 30))
	else:
		_draw_stamina(local, Rect2(260, 555, 440, 30))


func _draw_stamina(player: int, meter: Rect2) -> void:
	var stamina := game.players[player].stamina
	var active := game.slow_left > 0.0 and game.is_receiving(player)
	var tone := ICE if active else _team(game.team_of(player))
	var segments := ceili(float(Match.STAMINA_MAX) / Match.STAMINA_GAIN)
	const GAP := 8
	var width := (meter.size.x - (segments - 1) * GAP) / segments
	if active:
		var timer_width := meter.size.x * game.slow_left / Match.SLOW_DURATION
		_pixel(meter.position.x, meter.position.y - 6, timer_width, 2, ICE)
	for i in range(segments):
		var box := Rect2(meter.position + Vector2(i * (width + GAP), 0), Vector2(width, meter.size.y))
		var charge := clampf(float(stamina - i * Match.STAMINA_GAIN) / Match.STAMINA_GAIN, 0.0, 1.0)
		var charged := charge > 0.0
		_box(box, Color("#1d2238"), tone if charged else Color("#3b4263"))
		if charged:
			var fill_width := (width - 4) * charge
			_pixel(box.position.x + 2, box.position.y + 2, fill_width, box.size.y - 4, tone.darkened(0.17))
			_pixel(box.position.x + 2, box.position.y + 2, fill_width, 3, tone.lightened(0.32))
		else:
			_pixel(box.position.x + 2, box.end.y - 4, box.size.x - 4, 2, Color("#303852"))


func _button(box: Rect2, label: String, tone: Color, shortcut: String = "") -> void:
	var hovered := box.has_point(get_global_mouse_position())
	var fill := Color("#20283b").lerp(tone.darkened(0.72), 0.39)
	if hovered:
		fill = fill.lightened(0.14)
	_box(box, fill, tone.darkened(0.57))
	if shortcut.is_empty():
		_center(label, box.get_center() + Vector2(0, 4), 11, tone, _mono)
	else:
		var width := _key_width(shortcut, 90.0)
		var label_width := _mono.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		var button_pos := box.get_center() - Vector2((width + 9 + label_width) * 0.5, 10.5)
		_key(shortcut, button_pos, width, tone)
		_text(label, button_pos + Vector2(width + 9, 15), 10, tone, _mono)


func _draw_overlay() -> void:
	draw_rect(Rect2(0, 0, 960, 600), Color("#0b0d1bd4"))
	var box := Rect2(310, 159, 340, 297)
	var tint := MINT if game.paused else _team(game.point_winner)
	_box(box, PANEL, tint.darkened(0.42))
	_pixel(box.position.x, box.position.y, box.size.x, 3, tint)
	if game.paused:
		_center("ПАУЗА", Vector2(480, 236), 36, TEXT, _display)
		_center("%d  :  %d" % game.score, Vector2(480, 280), 26, tint, _mono)
		_button(RESUME_BUTTON, "ПРОДОЛЖИТЬ", tint, game.settings.key_label(&"pause"))
		_button(RESET_BUTTON, "НАЧАТЬ ЗАНОВО", MUTED, game.settings.key_label(&"restart"))
	else:
		var team := game.team_of(game.local_player())
		_center("ПОБЕДА" if game.point_winner == team else "ПОРАЖЕНИЕ", Vector2(480, 218), 35, TEXT, _display)
		var name_text := "Последнее очко · %s" % game.player_name(game.point_scorer)
		draw_string(_regular, Vector2(325, 246), name_text, HORIZONTAL_ALIGNMENT_CENTER, 310, 13, MUTED)
		_center("%d  :  %d" % [game.score[team], game.score[1 - team]], Vector2(480, 280), 27, tint, _mono)
		_button(RESUME_BUTTON, "НОВЫЙ МАТЧ", tint, game.settings.key_label(&"drive"))
		_center("ЛУЧШАЯ СЕРИЯ  ·  %d" % game.best_rally, Vector2(480, 376), 10, MUTED, _mono)
	_button(HOME_BUTTON, "ГЛАВНОЕ МЕНЮ", MUTED)
