class_name HitStop
extends Node
## Briefly slows game time for punchy impacts. Uses an unscaled timer.

var _feedback: FeedbackTune
var _timer: Timer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_timer = Timer.new()
	_timer.one_shot = true
	_timer.ignore_time_scale = true
	_timer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_timer)
	_timer.timeout.connect(_on_timeout)


func configure(feedback: FeedbackTune) -> void:
	_feedback = feedback


func trigger(duration: float) -> void:
	if duration <= 0.0 or _timer == null:
		return
	var scale_value := 0.05
	if _feedback != null:
		scale_value = clampf(_feedback.hitstop_time_scale, 0.01, 1.0)
	if scale_value >= 1.0:
		return
	Engine.time_scale = scale_value
	_timer.start(maxf(_timer.time_left, duration))


func stop() -> void:
	if _timer != null:
		_timer.stop()
	Engine.time_scale = 1.0


func _on_timeout() -> void:
	Engine.time_scale = 1.0


func _exit_tree() -> void:
	Engine.time_scale = 1.0
