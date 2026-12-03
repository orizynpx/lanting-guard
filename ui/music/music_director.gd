extends Node
## Autoload "MusicDirector": the run's two songs on the Music bus.
## - calm: outside combat and during the preparation phase (keeps playing across scenes, even muted,
##   so it picks up where it was when a wave ends)
## - combat: while a wave is running (starts from the beginning each time it fades in)
## Switching crossfades over CROSSFADE_SECONDS, unaffected by pause and fast forward.

const CALM_STREAM : AudioStream = preload("res://assets/audio/music/river_boss_pause.mp3")
const DEFAULT_COMBAT_STREAM : AudioStream = preload("res://assets/audio/music/music_theme.mp3")
const CROSSFADE_SECONDS := 1.5
const SILENT := 0.0

var _calm : AudioStreamPlayer
var _combat : AudioStreamPlayer
var _tween : Tween
var _current : AudioStreamPlayer = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_calm = _make_player(CALM_STREAM)
	_combat = _make_player(DEFAULT_COMBAT_STREAM)
	# Another scene bringing its own music (e.g. the credits) takes over.
	get_tree().node_added.connect(_on_node_added)

func _make_player(stream : AudioStream) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = &"Music"
	player.stream = _looping(stream)
	player.volume_linear = SILENT
	add_child(player)
	return player

func _looping(stream : AudioStream) -> AudioStream:
	if stream is AudioStreamMP3 or stream is AudioStreamOggVorbis:
		stream.set("loop", true)
	return stream

## Outside combat / preparation phase.
func play_calm() -> void:
	_switch_to(_calm)

## A wave is running. `stream` replaces the combat song (e.g. a boss theme); null keeps the current one.
func play_combat(stream : AudioStream = null) -> void:
	if stream and stream != _combat.stream:
		_combat.stop()
		_combat.stream = _looping(stream)
	_switch_to(_combat)

func stop_all() -> void:
	_switch_to(null)

func _switch_to(target : AudioStreamPlayer) -> void:
	if target == _current:
		return
	_current = target
	if target == _combat and not _combat.playing:
		_combat.play()
	if target == _calm and not _calm.playing:
		_calm.play()
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel(true).set_ignore_time_scale(true)
	for player in [_calm, _combat]:
		var goal := 1.0 if player == target else SILENT
		_tween.tween_property(player, "volume_linear", goal, CROSSFADE_SECONDS)
	_tween.chain().tween_callback(_after_fade)

## The combat song restarts on its next wave; the calm song keeps running muted.
func _after_fade() -> void:
	if _current != _combat:
		_combat.stop()
	if _current == null:
		_calm.stop()

func _on_node_added(node : Node) -> void:
	if node is AudioStreamPlayer and node.autoplay and node.bus == &"Music" and node.get_parent() != self:
		stop_all()
