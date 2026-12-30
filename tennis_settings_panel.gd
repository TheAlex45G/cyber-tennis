extends Control

const Settings = preload("res://tennis_settings.gd")
const INK := Color("#101324")
const PANEL := Color("#191d32")
const LINE := Color("#424b68")
const TEXT := Color("#f4efff")
const MUTED := Color("#a4a8c6")
const MINT := Color("#76f4cd")
const CORAL := Color("#ff997e")

var _settings: Settings
var _nickname: LineEdit
var _shirt: ColorPickerButton
var _status: Label
var _binding_buttons: Dictionary[StringName, Button] = {}
var _keys: Dictionary[StringName, int] = {}
var _listening_for := &""


func _ready() -> void:
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var card := PanelContainer.new()
	card.custom_minimum_size.x = 684
	var style := _style(PANEL, LINE, 24)
	style.border_width_top = 3
	style.border_color = MINT.darkened(0.38)
	card.add_theme_stylebox_override("panel", style)
	center.add_child(card)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	card.add_child(body)
	var title := _label("НАСТРОЙКИ", TEXT, 29)
	body.add_child(title)

	var profile := HBoxContainer.new()
	profile.add_theme_constant_override("separation", 12)
	body.add_child(profile)
	profile.add_child(_label("Никнейм", MUTED))
	_nickname = LineEdit.new()
	_nickname.max_length = Settings.MAX_NICKNAME_LENGTH
	_nickname.placeholder_text = Settings.DEFAULT_NICKNAME
	_nickname.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_nickname.add_theme_stylebox_override("normal", _style(INK, LINE))
	_nickname.add_theme_stylebox_override("focus", _style(Color.TRANSPARENT, MINT))
	profile.add_child(_nickname)
	profile.add_child(_label("Цвет футболки", MUTED))
	_shirt = ColorPickerButton.new()
	_shirt.edit_alpha = false
	_shirt.custom_minimum_size = Vector2(78, 32)
	profile.add_child(_shirt)

	body.add_child(HSeparator.new())
	body.add_child(_label("УПРАВЛЕНИЕ", TEXT, 16))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 6)
	body.add_child(grid)
	for action: StringName in Settings.ACTIONS:
		var row := HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(row)
		var label := _label(Settings.ACTIONS[action][0], MUTED)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		var button := _button("", TEXT)
		button.custom_minimum_size = Vector2(134, 30)
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		button.pressed.connect(_select_binding.bind(action))
		row.add_child(button)
		_binding_buttons[action] = button

	_status = _label("", MUTED, 13)
	body.add_child(_status)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	body.add_child(footer)
	var defaults := _button("СБРОСИТЬ КЛАВИШИ", MUTED)
	defaults.pressed.connect(_reset_bindings)
	footer.add_child(defaults)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(spacer)
	var cancel := _button("ОТМЕНА", MUTED)
	cancel.pressed.connect(hide)
	footer.add_child(cancel)
	var save := _button("СОХРАНИТЬ", MINT)
	save.pressed.connect(_save)
	footer.add_child(save)

	var font := SystemFont.new()
	font.font_names = ["Arial", "Liberation Sans", "DejaVu Sans"]
	theme = Theme.new()
	theme.default_font = font
	theme.default_font_size = 14
	get_viewport().size_changed.connect(_fit_viewport)
	_fit_viewport()


func open(settings: Settings) -> void:
	_settings = settings
	_nickname.text = settings.nickname
	_shirt.color = settings.shirt_color
	_keys = settings.bindings.duplicate()
	_listening_for = &""
	_refresh_bindings()
	_set_status("Выбери действие и нажми новую клавишу.")
	show()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#0b0d1bd4"))


func _fit_viewport() -> void:
	size = get_viewport_rect().size
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey or not event.pressed or _shirt.get_popup().visible:
		return
	var key := Settings.physical_key(event)
	if _listening_for != &"":
		get_viewport().set_input_as_handled()
		if not event.echo and key != KEY_NONE and not OS.get_keycode_string(key as Key).is_empty():
			_assign_key(key)
	elif key == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if not event.echo:
			hide()


func _select_binding(action: StringName) -> void:
	_listening_for = &"" if _listening_for == action else action
	_refresh_bindings()
	if _listening_for == &"":
		_set_status("Назначение отменено.")
	else:
		_set_status("Нажми клавишу. Повторный клик отменит выбор.", MINT)


func _assign_key(key: int) -> void:
	var other: Variant = _keys.find_key(key)
	if other != null and other != _listening_for:
		_keys[other] = _keys[_listening_for]
		_set_status("Клавиши «%s» и «%s» поменялись местами." % [
			Settings.ACTIONS[_listening_for][0], Settings.ACTIONS[other][0],
		])
	else:
		_set_status("Клавиша назначена.")
	_keys[_listening_for] = key
	_listening_for = &""
	_refresh_bindings()


func _reset_bindings() -> void:
	_keys = Settings.default_bindings()
	_listening_for = &""
	_refresh_bindings()
	_set_status("Клавиши по умолчанию восстановлены.")


func _refresh_bindings() -> void:
	for action: StringName in _binding_buttons:
		var button := _binding_buttons[action]
		button.text = "Нажми клавишу…" if action == _listening_for else Settings.key_name(_keys[action])
		button.tooltip_text = button.text


func _save() -> void:
	var error := _settings.save_profile(_nickname.text, _shirt.color, _keys)
	if error == OK:
		hide()
	else:
		_set_status("Не удалось сохранить настройки. %s" % error_string(error), CORAL)


func _set_status(value: String, color := MUTED) -> void:
	_status.text = value
	_status.add_theme_color_override("font_color", color)


func _label(value: String, color: Color, font_size := 14) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", font_size)
	return label


func _button(value: String, color: Color) -> Button:
	var button := Button.new()
	button.text = value
	button.add_theme_stylebox_override("normal", _style(Color("#20283b"), LINE))
	button.add_theme_stylebox_override("hover", _style(Color("#2a344b"), color))
	button.add_theme_stylebox_override("pressed", _style(INK, color))
	button.add_theme_stylebox_override("focus", _style(Color.TRANSPARENT, MINT))
	button.add_theme_color_override("font_color", color)
	return button


func _style(fill: Color, border: Color, padding := 10) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	style.set_content_margin_all(padding)
	return style
