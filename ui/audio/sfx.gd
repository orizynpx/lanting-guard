extends Node
## Autoload "Sfx": plays one-shot sound effects on the SFX bus from a small pool of players.
## Sfx.play(stream) from anywhere (systems, entities, UI). Many trash can get hit in the same frame,
## so one sound plays at most MAX_PER_STREAM times at once and not again within MIN_GAP seconds.
## An AudioStreamRandomizer works too (several takes of one sound, e.g. Palu).

const POOL_SIZE := 16
const MAX_PER_STREAM := 3
const MIN_GAP := 0.05
## Small random pitch change so repeated hits do not sound identical.
const PITCH_JITTER := 0.06

var _players : Array[AudioStreamPlayer] = []
var _last_played : Dictionary = {} # AudioStream -> time (s)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in POOL_SIZE:
		var player := AudioStreamPlayer.new()
		player.bus = &"SFX"
		add_child(player)
		_players.append(player)

func play(stream : AudioStream, volume_db : float = 0.0) -> void:
	if stream == null:
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_last_played.get(stream, -1.0)) < MIN_GAP:
		return
	var same := 0
	var free_player : AudioStreamPlayer = null
	for player in _players:
		if player.playing:
			if player.stream == stream:
				same += 1
		elif free_player == null:
			free_player = player
	if same >= MAX_PER_STREAM or free_player == null:
		return
	_last_played[stream] = now
	free_player.stream = stream
	free_player.volume_db = volume_db
	free_player.pitch_scale = 1.0 + randf_range(-PITCH_JITTER, PITCH_JITTER)
	free_player.play()
