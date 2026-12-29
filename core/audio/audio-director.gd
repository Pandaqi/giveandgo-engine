class_name AudioDirector
extends Node
## Small pooled sound player. Event names come from Sfx and map to OGG clips
## found in the clip folders.

const POOL_SIZE := 12

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_player: int = 0
var _feedback: FeedbackTune


func _ready() -> void:
	for _index in POOL_SIZE:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)
	for event_name in Sfx.ALL:
		var path := _find_clip(String(event_name))
		if path.is_empty():
			continue
		var stream := load(path) as AudioStream
		if stream != null:
			_streams[event_name] = stream


func configure(feedback: FeedbackTune) -> void:
	_feedback = feedback


func play(event_name: StringName, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if _players.is_empty():
		return
	var stream: AudioStream = _streams.get(event_name) as AudioStream
	if stream == null:
		return
	var master := 0.0
	if _feedback != null:
		master = _feedback.master_volume_db
	var player := _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	player.stream = stream
	player.volume_db = master + volume_db
	player.pitch_scale = clampf(pitch, 0.2, 4.0)
	player.play()


func has_event(event_name: StringName) -> bool:
	return _streams.has(event_name)


func _find_clip(clip_name: String) -> String:
	for folder in Sfx.CLIP_DIRS:
		var path := "%s/%s.ogg" % [folder, clip_name]
		if ResourceLoader.exists(path):
			return path
	return ""
