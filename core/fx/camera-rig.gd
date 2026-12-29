class_name CameraRig
extends Camera2D
## Arena camera with trauma-based screen shake and a zoom punch. Arenas are
## 32x18 tiles of 32 px (1024x576); zoom 1.25 fills a 1280x720 view. Larger
## arenas (grown for more players) zoom out to fit: base_zoom follows the grid.

const FALLBACK_SHAKE_DECAY := 2.4
const FALLBACK_SHAKE_MAX := 14.0
const FALLBACK_PUNCH_ZOOM := 1.018
const FALLBACK_PUNCH_TIME := 0.16
const SHAKE_RATE_BASE := 0.35
const BASE_ZOOM := Vector2(1.25, 1.25)
const SCREEN_SIZE := Vector2(1280.0, 720.0)

## Current fit zoom (1.25 for the base arena, smaller for grown arenas).
var base_zoom: Vector2 = BASE_ZOOM
var _feedback: FeedbackTune
var _trauma: float = 0.0
var _punch_left: float = 0.0
var _rng := RandomNumberGenerator.new()


func setup(center: Vector2, feedback: FeedbackTune) -> void:
	position = center
	_feedback = feedback
	_rng.seed = 987654321
	zoom = base_zoom
	make_current()


## Fits the camera to a grid of `size` px: never zooms in past BASE_ZOOM and
## zooms out just enough that a grown arena fills the 1280x720 view.
func fit_arena(size: Vector2) -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		base_zoom = BASE_ZOOM
	else:
		var fit := minf(SCREEN_SIZE.x / size.x, SCREEN_SIZE.y / size.y)
		base_zoom = Vector2.ONE * minf(fit, BASE_ZOOM.x)
	zoom = base_zoom


func set_feedback(feedback: FeedbackTune) -> void:
	_feedback = feedback


func set_center(center: Vector2) -> void:
	position = center
	offset = Vector2.ZERO
	zoom = base_zoom


func add_trauma(amount: float) -> void:
	_trauma = clampf(_trauma + amount, 0.0, 1.0)


func punch() -> void:
	_punch_left = _punch_time()


func _process(delta: float) -> void:
	_trauma = maxf(0.0, _trauma - _shake_decay() * delta * (SHAKE_RATE_BASE + _trauma))
	var shake := _trauma * _trauma * _shake_max_offset()
	offset = Vector2(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0)) * shake
	if _punch_left > 0.0:
		_punch_left = maxf(0.0, _punch_left - delta)
		var weight := _punch_left / maxf(_punch_time(), 0.001)
		zoom = base_zoom * lerpf(1.0, _punch_zoom(), weight)
	else:
		zoom = base_zoom


func _shake_decay() -> float:
	return _feedback.shake_decay if _feedback != null else FALLBACK_SHAKE_DECAY


func _shake_max_offset() -> float:
	return _feedback.shake_max_offset if _feedback != null else FALLBACK_SHAKE_MAX


func _punch_zoom() -> float:
	return _feedback.zoom_punch if _feedback != null else FALLBACK_PUNCH_ZOOM


func _punch_time() -> float:
	return maxf(_feedback.zoom_punch_time, 0.001) if _feedback != null else FALLBACK_PUNCH_TIME
