extends RefCounted

const FILE_PATH := "user://tennis_settings.cfg"
const MAX_NICKNAME_LENGTH := 20
const DEFAULT_NICKNAME := "Игрок"
const DEFAULT_COLOR := Color("#76f4cd")
const ACTIONS := {
	&"move_up": ["Вверх", KEY_W],
	&"move_down": ["Вниз", KEY_S],
	&"move_left": ["Влево", KEY_A],
	&"move_right": ["Вправо", KEY_D],
	&"drive": ["Подача и удар", KEY_SPACE],
	&"slice": ["Слайс", KEY_SHIFT],
	&"dash": ["Рывок", KEY_E],
	&"confirm": ["Подтверждение", KEY_ENTER],
	&"pause": ["Пауза / меню", KEY_ESCAPE],
	&"restart": ["Начать заново", KEY_R],
	&"sound": ["Вкл. / выкл. звук", KEY_M],
}

var nickname := DEFAULT_NICKNAME
var shirt_color := DEFAULT_COLOR
var bindings := default_bindings()


static func default_bindings() -> Dictionary[StringName, int]:
	var defaults: Dictionary[StringName, int] = {}
	for action: StringName in ACTIONS:
		defaults[action] = ACTIONS[action][1]
	return defaults


static func clean_nickname(value: String) -> String:
	var nickname_text := ""
	for index in value.length():
		var code := value.unicode_at(index)
		if code >= 32 and not (code >= 127 and code <= 159) and code != 0x2028 and code != 0x2029:
			nickname_text += String.chr(code)
			if nickname_text.length() == MAX_NICKNAME_LENGTH:
				break
	nickname_text = nickname_text.strip_edges()
	return DEFAULT_NICKNAME if nickname_text.is_empty() else nickname_text


static func physical_key(event: InputEventKey) -> int:
	return event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode


static func key_name(key: int) -> String:
	match key:
		KEY_ESCAPE: return "Esc"
		KEY_SPACE: return "Space"
		KEY_UP: return "↑"
		KEY_DOWN: return "↓"
		KEY_LEFT: return "←"
		KEY_RIGHT: return "→"
	return OS.get_keycode_string(key as Key)


func load_from_disk() -> void:
	var config := ConfigFile.new()
	if config.load(FILE_PATH) != OK:
		return
	var saved_name: Variant = config.get_value("player", "nickname", DEFAULT_NICKNAME)
	if saved_name is String:
		nickname = clean_nickname(saved_name)
	var saved_color: Variant = config.get_value("player", "shirt_color", DEFAULT_COLOR)
	if saved_color is Color and is_finite(saved_color.r) and is_finite(saved_color.g) and is_finite(saved_color.b):
		shirt_color = Color(saved_color.clamp(), 1.0)
	var loaded := default_bindings()
	var used := {}
	for action: StringName in loaded:
		var key: Variant = config.get_value("keyboard", String(action), loaded[action])
		if not key is int or key <= KEY_NONE or OS.get_keycode_string(key as Key).is_empty() or used.has(key):
			return
		loaded[action] = key
		used[key] = true
	bindings = loaded


func save_profile(value: String, color: Color, keys: Dictionary[StringName, int]) -> Error:
	var clean_name := clean_nickname(value)
	var opaque_color := Color(color, 1.0)
	var config := ConfigFile.new()
	config.set_value("player", "nickname", clean_name)
	config.set_value("player", "shirt_color", opaque_color)
	for action: StringName in keys:
		config.set_value("keyboard", String(action), keys[action])
	var destination := ProjectSettings.globalize_path(FILE_PATH)
	var temporary := "%s.%d.tmp" % [destination, OS.get_process_id()]
	var error := config.save(temporary)
	if error == OK:
		error = DirAccess.rename_absolute(temporary, destination)
	if error != OK:
		if FileAccess.file_exists(temporary):
			DirAccess.remove_absolute(temporary)
		return error
	nickname = clean_name
	shirt_color = opaque_color
	bindings = keys.duplicate()
	return OK


func action_for(key: int) -> StringName:
	var action: Variant = bindings.find_key(key)
	return &"" if action == null else action


func key_label(action: StringName) -> String:
	return key_name(bindings[action])
