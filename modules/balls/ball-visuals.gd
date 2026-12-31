class_name BallVisuals
extends Node2D
## Pixel sprite (with the shared pixel-perfect outline), spin, squash, tapered
## trail and wrapped edge ghosts for a ball.
## The trail is cut at wrap seams: the history is split into pieces, each drawn
## by its own Line2D, so a ball that wraps never leaves a line across the arena.

const SHEET_PATH := "res://giveandgo-engine/modules/balls/art/ball.png"
const SIZE_SHEET_PATH := "res://giveandgo-engine/modules/balls/art/ball-sizes.png"
const SIZE_FRAMES := 5
const SPRING_STIFFNESS := 300.0
const SPRING_DAMPING := 18.0
const TRAIL_MIN_SPEED := 130.0
const GHOST_MARGIN := 22.0
const MAX_TRAIL_PIECES := 6

var _sprite: Sprite2D
var _ghosts: Array[Sprite2D] = []
var _trails: Array[Line2D] = []
var _tune: BallTune
var _spec: BallSpec
## Recent world positions (oldest first) and, for each, whether it starts a new
## trail piece (true right after the ball wrapped across the arena edge).
var _points: Array[Vector2] = []
var _starts: Array[bool] = []
var _trail_alpha: float = 1.0
var _spin: float = 0.0
var _squash: Vector2 = Vector2.ONE
var _squash_velocity: Vector2 = Vector2.ZERO
var _heat: int = 1
var _has_sprite: bool = false
var _radius: float = 16.0
## Sprite scale for the ball's radius (the sheet art is drawn for radius 16).
var _base_scale: float = 1.0
## True when the 5-frame size sheet (small to big) is in use.
var _has_sizes: bool = false
## True when the ball spec supplies its own single-frame sprite.
var _custom: bool = false
var _custom_scale: float = 1.0
var _size_level: int = 0


func _init() -> void:
	_trails.append(_make_trail())
	_trails.append(_make_trail())

	_sprite = Sprite2D.new()
	var size_sheet := _load_texture(SIZE_SHEET_PATH)
	if size_sheet != null:
		_sprite.texture = size_sheet
		_sprite.hframes = SIZE_FRAMES
		_has_sizes = true
	else:
		_sprite.texture = _load_texture(SHEET_PATH)
	_has_sprite = _sprite.texture != null
	_sprite.material = PixelOutline.important_material(Color(1.0, 0.86, 0.48, 1.0))
	add_child(_sprite)
	for _index in 3:
		var ghost := Sprite2D.new()
		ghost.texture = _sprite.texture
		ghost.hframes = _sprite.hframes
		ghost.visible = false
		add_child(ghost)
		_ghosts.append(ghost)


func _make_trail() -> Line2D:
	var trail := Line2D.new()
	trail.top_level = true
	trail.z_index = -2
	trail.joint_mode = Line2D.LINE_JOINT_ROUND
	trail.begin_cap_mode = Line2D.LINE_CAP_ROUND
	trail.end_cap_mode = Line2D.LINE_CAP_ROUND
	trail.width = 10.0
	trail.visible = false
	var width_curve := Curve.new()
	width_curve.add_point(Vector2(0.0, 0.0))
	width_curve.add_point(Vector2(0.5, 0.55))
	width_curve.add_point(Vector2(1.0, 1.0))
	trail.width_curve = width_curve
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 1.0])
	gradient.colors = PackedColorArray([Color(1.0, 1.0, 1.0, 0.0), Color(1.0, 1.0, 1.0, 1.0)])
	trail.gradient = gradient
	add_child(trail)
	return trail


func setup(ball_tune: BallTune, ball_spec: BallSpec = null) -> void:
	_tune = ball_tune
	_spec = ball_spec
	if ball_tune == null:
		return
	for trail in _trails:
		trail.width = ball_tune.trail_width
	_radius = ball_spec.radius(ball_tune) if ball_spec != null else ball_tune.radius
	_base_scale = _radius / 16.0
	_custom = ball_spec != null and ball_spec.sprite != null
	if _custom:
		_custom_scale = ball_spec.sprite_scale
		_sprite.texture = ball_spec.sprite
		_sprite.hframes = 1
		for ghost in _ghosts:
			ghost.texture = ball_spec.sprite
			ghost.hframes = 1
		_has_sizes = false
		_has_sprite = true
	var tint := Color.WHITE if _custom else (ball_spec.color if ball_spec != null else Color.WHITE)
	_sprite.modulate = tint
	var halo := ball_spec.outline_color if ball_spec != null else Color(1.0, 0.86, 0.48, 0.9)
	var outline := PixelOutline.important_material(halo)
	_sprite.material = outline
	for ghost in _ghosts:
		ghost.material = outline
	_apply_size()
	_apply_trail_color()


## Picks the sprite frame for a growth tier (small to big variants).
func set_size_level(level: int) -> void:
	_size_level = clampi(level, 0, SIZE_FRAMES - 1)
	_apply_size()


func _apply_size() -> void:
	if _sprite == null:
		return
	var level := _size_level if _has_sizes else 0
	_sprite.frame = level
	for ghost in _ghosts:
		ghost.frame = level
	if _custom:
		_base_scale = _radius * _custom_scale / 16.0
	elif _has_sizes:
		_base_scale = _radius / 16.0
	elif _tune != null:
		_base_scale = _radius * _tune.size_scale(_size_level) / 16.0


func set_heat(chain_multiplier: int) -> void:
	_heat = chain_multiplier
	_apply_trail_color()


func on_bounce(impact_speed: float) -> void:
	var amount := clampf(impact_speed / 900.0, 0.15, 0.7)
	_squash = Vector2(1.0 + 0.3 * amount, 1.0 - 0.25 * amount)


func on_kick(velocity: Vector2) -> void:
	var amount := clampf(velocity.length() / 1200.0, 0.2, 0.8)
	var horizontal := absf(velocity.x) >= absf(velocity.y)
	if horizontal:
		_squash = Vector2(1.0 + 0.3 * amount, 1.0 - 0.2 * amount)
	else:
		_squash = Vector2(1.0 - 0.2 * amount, 1.0 + 0.3 * amount)


func on_catch() -> void:
	_squash = Vector2(0.86, 1.14)


func on_pop() -> void:
	_squash = Vector2(0.3, 0.3)
	_squash_velocity = Vector2.ZERO
	_points.clear()
	_starts.clear()
	_trail_alpha = 1.0
	_spin = 0.0
	_rebuild_trails()


func tick(
	at: Vector2,
	velocity: Vector2,
	held: bool,
	delta: float,
	wrap_size: Vector2 = Vector2.ZERO,
	wrap_x: bool = false,
	wrap_y: bool = false
) -> void:
	_squash_velocity += (Vector2.ONE - _squash) * SPRING_STIFFNESS * delta
	_squash_velocity *= maxf(0.0, 1.0 - SPRING_DAMPING * delta)
	_squash += _squash_velocity * delta
	var scale_now := _squash * Vector2(_base_scale, _base_scale) * (Vector2(0.86, 0.86) if held else Vector2.ONE)
	var radius_safe := maxf(_radius, 1.0)
	_spin += velocity.x * delta / radius_safe
	if _has_sprite:
		_sprite.scale = scale_now
		_sprite.rotation = _spin
	_refresh_ghosts(at, scale_now, wrap_size, wrap_x, wrap_y)
	var speed := velocity.length()
	var max_points := 16
	if _tune != null:
		max_points = _tune.trail_length
	if held or speed < TRAIL_MIN_SPEED or _tune == null:
		if not _points.is_empty():
			_drop_oldest()
		_trail_alpha = maxf(0.0, _trail_alpha - delta * 4.0)
	else:
		_trail_alpha = 1.0
		_append_point(at, wrap_size, wrap_x, wrap_y)
	while _points.size() > max_points:
		_drop_oldest()
	_rebuild_trails()


## Adds a point to the trail history. A jump larger than half the arena on a
## wrapping axis is a wrap seam: the new point starts its own trail piece.
func _append_point(at: Vector2, wrap_size: Vector2, wrap_x: bool, wrap_y: bool) -> void:
	var starts_new := _points.is_empty()
	if not starts_new:
		var delta := at - _points[_points.size() - 1]
		if wrap_x and wrap_size.x > 0.0 and absf(delta.x) > wrap_size.x * 0.5:
			starts_new = true
		if wrap_y and wrap_size.y > 0.0 and absf(delta.y) > wrap_size.y * 0.5:
			starts_new = true
	_points.append(at)
	_starts.append(starts_new)


func _drop_oldest() -> void:
	if _points.is_empty():
		return
	_points.remove_at(0)
	_starts.remove_at(0)
	if not _starts.is_empty():
		_starts[0] = true


## Splits the history at its seams and assigns each piece to one Line2D.
func _rebuild_trails() -> void:
	var color := _trail_color()
	var tint := Color(color.r, color.g, color.b, color.a * _trail_alpha)
	var piece: PackedVector2Array = PackedVector2Array()
	var used := 0
	for index in _points.size():
		if _starts[index] and not piece.is_empty():
			used = _assign_piece(used, piece, tint)
			piece = PackedVector2Array()
		piece.append(_points[index])
	if not piece.is_empty():
		used = _assign_piece(used, piece, tint)
	for index in range(used, _trails.size()):
		_trails[index].visible = false


func _assign_piece(index: int, piece: PackedVector2Array, tint: Color) -> int:
	if piece.size() < 2:
		return index
	if index >= MAX_TRAIL_PIECES:
		return index
	if index >= _trails.size():
		_trails.append(_make_trail())
		if _tune != null:
			_trails[index].width = _tune.trail_width
	var trail := _trails[index]
	trail.points = piece
	trail.modulate = tint
	trail.visible = _trail_alpha > 0.01
	return index + 1


func _refresh_ghosts(at: Vector2, scale_now: Vector2, wrap_size: Vector2, wrap_x: bool, wrap_y: bool) -> void:
	var offset_x := 0.0
	var offset_y := 0.0
	if wrap_x and wrap_size.x > 0.0:
		if at.x < GHOST_MARGIN:
			offset_x = wrap_size.x
		elif at.x > wrap_size.x - GHOST_MARGIN:
			offset_x = -wrap_size.x
	if wrap_y and wrap_size.y > 0.0:
		if at.y < GHOST_MARGIN:
			offset_y = wrap_size.y
		elif at.y > wrap_size.y - GHOST_MARGIN:
			offset_y = -wrap_size.y
	var offsets: Array[Vector2] = [Vector2(offset_x, 0.0), Vector2(0.0, offset_y), Vector2(offset_x, offset_y)]
	for index in _ghosts.size():
		var ghost := _ghosts[index]
		var offset := offsets[index]
		ghost.visible = _has_sprite and offset != Vector2.ZERO
		if not ghost.visible:
			continue
		ghost.position = offset
		ghost.scale = scale_now
		ghost.rotation = _spin
		ghost.frame = _sprite.frame
		ghost.modulate = _sprite.modulate


func _apply_trail_color() -> void:
	_rebuild_trails()


func _trail_color() -> Color:
	if _tune == null:
		return Color.WHITE
	if _heat >= 2:
		return _tune.trail_hot_color
	if _spec != null:
		return _spec.trail_color
	return _tune.trail_color


## Test hook: current scale of the ball sprite (grows with the ball's radius).
func visual_scale() -> float:
	return _sprite.scale.x


## Test hook: how many separate trail pieces are drawn right now.
func trail_piece_count() -> int:
	var count := 0
	for trail in _trails:
		if trail.visible and trail.points.size() >= 2:
			count += 1
	return count


func trail_points() -> Array[PackedVector2Array]:
	var result: Array[PackedVector2Array] = []
	for trail in _trails:
		if trail.visible:
			result.append(trail.points)
	return result


static func _load_texture(path: String) -> Texture2D:
	if not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D
