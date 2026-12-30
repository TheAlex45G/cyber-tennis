extends Node

const MAX_COMMANDS_PER_TICK := 4
const INPUT_HEADER_SIZE := 5
const DIRECTION_COUNT := 9

class PlayerInput extends Node:
	var packet := PackedByteArray()

var state: Array:
	get: return game.capture_duel_state()
	set(value): game.restore_duel_state(value)

var game: Node
var start_tick := -1
var collecting_audio := false

var _inputs: Array[PlayerInput] = []
var _pending := PackedByteArray()
var _sounds: Array[StringName] = []
var _last_audio_tick := -1


func _ready() -> void:
	NetworkIdentityServer.register_node(self)
	NetworkTime.before_tick.connect(_capture_input)


func _exit_tree() -> void:
	NetworkTime.before_tick.disconnect(_capture_input)
	NetworkIdentityServer.deregister_node(self)
	for player_input in _inputs:
		NetworkIdentityServer.deregister_node(player_input)


func begin(peer_ids: PackedInt32Array, tick: int) -> void:
	start_tick = tick
	var input_properties: Array[String] = []
	for i in peer_ids.size():
		var player_input := PlayerInput.new()
		player_input.name = "Player%dInput" % i
		player_input.set_multiplayer_authority(peer_ids[i])
		add_child(player_input)
		NetworkIdentityServer.register_node(player_input)
		_inputs.append(player_input)
		input_properties.append("%s:packet" % player_input.name)
	var sync := RollbackSynchronizer.new()
	sync.root = self
	sync.spawn_tick = tick
	sync.enable_prediction = true
	sync.state_properties = [":state"]
	sync.input_properties = input_properties
	add_child(sync)
	sync.visibility_filter.update_mode = PeerVisibilityFilter.UpdateMode.NEVER


func queue_action(action: int, direction: Vector2) -> void:
	if _pending.size() < MAX_COMMANDS_PER_TICK:
		_pending.append(action * DIRECTION_COUNT + _encode_direction(direction))


func queue_sound(cue: StringName) -> void:
	_sounds.append(cue)


func _capture_input(_delta: float, tick: int) -> void:
	if tick < start_tick or start_tick < 0:
		return
	var player: int = game.local_player()
	# Store the tick and movement first, followed by one byte per queued command.
	var packet := PackedByteArray()
	packet.resize(INPUT_HEADER_SIZE)
	packet.encode_u32(0, tick)
	packet[INPUT_HEADER_SIZE - 1] = _encode_direction(game.local_move())
	packet.append_array(_pending)
	_inputs[player].packet = packet
	_pending.clear()


func _encode_direction(direction: Vector2) -> int:
	return int(signf(direction.x)) + 1 + 3 * (int(signf(direction.y)) + 1)


func _decode_direction(code: int) -> Vector2:
	if code >= DIRECTION_COUNT:
		return Vector2.ZERO
	return Vector2(code % 3 - 1, floori(code / 3.0) - 1).normalized()


func _rollback_tick(delta: float, tick: int, _is_fresh: bool) -> void:
	if tick < start_tick or start_tick < 0:
		return
	collecting_audio = true
	_sounds.clear()
	for i in _inputs.size():
		var packet := _inputs[i].packet
		if packet.size() < INPUT_HEADER_SIZE or packet.size() > INPUT_HEADER_SIZE + MAX_COMMANDS_PER_TICK:
			game.players[i].direction = Vector2.ZERO
			continue
		game.players[i].direction = _decode_direction(packet[INPUT_HEADER_SIZE - 1])
		if packet.decode_u32(0) != tick:
			continue
		for j in range(INPUT_HEADER_SIZE, packet.size()):
			var encoded := packet[j]
			var action := floori(float(encoded) / DIRECTION_COUNT)
			game.duel_action(i, action, _decode_direction(encoded % DIRECTION_COUNT))
	game.simulate_duel(delta)
	collecting_audio = false

	# A replay may simulate the same contact several times. Only play confirmed cues once.
	if is_multiplayer_authority() and not RollbackSimulationServer.is_predicting_current() and tick > _last_audio_tick:
		_last_audio_tick = tick
		for cue in _sounds:
			game.network.broadcast_sound(cue)
