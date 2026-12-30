class_name PlayerVisuals
extends Node2D
## Pixel sprite, shadow, squash, shield, boost glow and wrap ghosts. The sheet
## is 12 crew avatars x 18 frames of 44 px. The shader tints neutral grey cloth,
## adds the team pattern, a dark outline and a coloured halo.

const COMPACT_SHEET_PATH := "res://giveandgo-engine/modules/players/art/players-compact.png"
## Costumes: <name>.png here (same grid) or a full res:// path from a game.
const COSTUME_DIR := "res://giveandgo-engine/modules/players/art/costumes/"
const SHADOW_PATH := "res://giveandgo-engine/core/art/shadow.png"
const SPRING_STIFFNESS := 260.0
const SPRING_DAMPING := 20.0
const GHOST_MARGIN := 24.0
const COMPACT_FRAME_SIZE := 44.0
const COMPACT_FEET_Y := 36.0
## Sprite centre sits 1 px above the body centre (feet rest on the floor line).
const SPRITE_Y := -1.0
const SHADOW_NEAR_DROP := 20.0

const OUTLINE_SHADER := """
shader_type canvas_item;

uniform vec4 outline_color : source_color = vec4(0.025, 0.025, 0.05, 1.0);
uniform vec4 halo_color : source_color = vec4(1.0, 1.0, 1.0, 0.9);
uniform float outline_px = 2.0;
uniform float halo_px = 5.0;
uniform int pattern_mode = 0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec4 tint = COLOR;
	if (tex.a > 0.35) {
		vec3 rgb = tex.rgb;
		float hi = max(rgb.r, max(rgb.g, rgb.b));
		float lo = min(rgb.r, min(rgb.g, rgb.b));
		if (hi - lo < 0.05 && hi > 0.24) {
			float pat = 0.0;
			if (pattern_mode > 0) {
				ivec2 px = ivec2(floor(UV / TEXTURE_PIXEL_SIZE));
				int bit = (px.y / 3) % 2;
				if (pattern_mode == 2) {
					bit = (px.x + abs((px.y % 16) - 8)) / 3 % 2;
				}
				pat = float(bit);
			}
			rgb = rgb * tint.rgb * mix(1.0, 0.55, pat);
		}
		COLOR = vec4(rgb, tex.a * tint.a);
	} else {
		float near_a = 0.0;
		float far_a = 0.0;
		for (int i = 0; i < 8; i++) {
			float angle = float(i) * 0.78539816;
			vec2 dir = vec2(cos(angle), sin(angle));
			near_a = max(near_a, texture(TEXTURE, clamp(UV + dir * outline_px * TEXTURE_PIXEL_SIZE, vec2(0.0), vec2(1.0))).a);
			near_a = max(near_a, texture(TEXTURE, clamp(UV + dir * (outline_px + 0.9) * TEXTURE_PIXEL_SIZE, vec2(0.0), vec2(1.0))).a);
			far_a = max(far_a, texture(TEXTURE, clamp(UV + dir * (outline_px + halo_px * 0.45) * TEXTURE_PIXEL_SIZE, vec2(0.0), vec2(1.0))).a);
			near_a = max(near_a, texture(TEXTURE, clamp(UV + dir * (outline_px + halo_px) * TEXTURE_PIXEL_SIZE, vec2(0.0), vec2(1.0))).a);
		}
		if (near_a > 0.35) {
			COLOR = vec4(outline_color.rgb, outline_color.a * tint.a);
		} else if (far_a > 0.35) {
			COLOR = vec4(halo_color.rgb, halo_color.a * tint.a * 0.55);
		} else {
			COLOR = vec4(0.0);
		}
	}
}
"""

var _sprite: Sprite2D
var _ghosts: Array[Sprite2D] = []
var _shadow: Sprite2D
var _material: ShaderMaterial
var _sheet_scale: Vector2 = Vector2.ONE
var _base_y: float = SPRITE_Y
var _color: Color = Color.WHITE
var _character: int = 0
var _costume: StringName = &""
var _expression: int = -1
var _velocity: Vector2 = Vector2.ZERO
var _on_floor: bool = true
var _holding: bool = false
var _facing: float = 1.0
var _clinging: bool = false
var _dashing: bool = false
var _run_time: float = 0.0
var _kick_flash: float = 0.0
var _dash_flash: float = 0.0
var _hurt_flash: float = 0.0
var _throw_flash: float = 0.0
var _catch_flash: float = 0.0
var _cheer_left: float = 0.0
var _pattern: int = 0
var _invulnerable: bool = false
var _shield: int = 0
var _boosted: bool = false
var _blink_phase: float = 0.0
var _squash: Vector2 = Vector2.ONE
var _squash_velocity: Vector2 = Vector2.ZERO
var _has_sprite: bool = false
## Ground shadow: drop = player centre to the platform below, or -1 = none.
var _shadow_drop: float = -1.0
var _shadow_near_scale: float = 0.62
var _shadow_far_scale: float = 1.45
var _shadow_near_alpha: float = 0.9
var _shadow_far_alpha: float = 0.12
var _shadow_fade_distance: float = 320.0


func _init() -> void:
	_shadow = Sprite2D.new()
	_shadow.texture = _load_texture(SHADOW_PATH)
	_shadow.position = Vector2(0.0, 17.0)
	_shadow.z_index = -1
	_shadow.visible = false
	add_child(_shadow)

	var shader := Shader.new()
	shader.code = OUTLINE_SHADER
	_material = ShaderMaterial.new()
	_material.shader = shader
	_material.set_shader_parameter("pattern_mode", 0)
	_sprite = Sprite2D.new()
	_sprite.material = _material
	_sprite.position = Vector2(0.0, SPRITE_Y)
	_sprite.hframes = PlayerAnim.FRAME_COUNT
	_sprite.vframes = PlayerAnim.CHARACTER_COUNT
	_sprite.frame = PlayerAnim.Frame.IDLE
	add_child(_sprite)
	for _index in 3:
		var ghost := Sprite2D.new()
		ghost.material = _material
		ghost.position = Vector2(0.0, SPRITE_Y)
		ghost.hframes = PlayerAnim.FRAME_COUNT
		ghost.vframes = PlayerAnim.CHARACTER_COUNT
		ghost.visible = false
		add_child(ghost)
		_ghosts.append(ghost)
	set_body_size(GameSizes.PLAYER_SIZE)


## Scales the crew sheet to `body_size` so the drawn feet stay on the collision
## box bottom whatever size the tune uses.
func set_body_size(body_size: Vector2) -> void:
	var size := body_size if body_size.x > 0.0 and body_size.y > 0.0 else GameSizes.PLAYER_SIZE
	_sheet_scale = Vector2(size.x / GameSizes.PLAYER_SIZE.x, size.y / GameSizes.PLAYER_SIZE.y)
	_base_y = size.y * 0.5 + SPRITE_Y - (COMPACT_FEET_Y - COMPACT_FRAME_SIZE * 0.5) * _sheet_scale.y
	if _sprite.texture == null:
		set_costume(_costume)
	_sprite.position = Vector2(0.0, _base_y)
	_sprite.scale = _sprite_scale(_squash)


## Costume sheet override: a name in COSTUME_DIR, a full res:// path, or
## empty for the standard crew sheet. Falls back to the standard sheet.
func set_costume(costume: StringName) -> void:
	if costume == _costume and _sprite.texture != null:
		return
	_costume = costume
	var path := COMPACT_SHEET_PATH
	if not costume.is_empty():
		var text := str(costume)
		path = text if text.begins_with("res://") else COSTUME_DIR + text + ".png"
	var texture: Texture2D = _load_texture(path) if ResourceLoader.exists(path) else null
	if texture == null and path != COMPACT_SHEET_PATH:
		texture = _load_texture(COMPACT_SHEET_PATH)
	_sprite.texture = texture
	for ghost in _ghosts:
		ghost.texture = texture
	_has_sprite = texture != null
	set_character(_character)


func current_costume() -> StringName:
	return _costume


## Pins a fixed expression frame (PlayerAnim.Frame.WIN / LOSE / WAVE), or -1
## to go back to the normal animation.
func set_expression(frame: int) -> void:
	if frame < 0:
		_expression = -1
	else:
		_expression = clampi(frame, 0, PlayerAnim.FRAME_COUNT - 1)


func expression() -> int:
	return _expression


## Colour-blind team pattern: 0 none, 1 stripes, 2 chevrons.
func set_pattern(mode: int) -> void:
	_pattern = clampi(mode, 0, 2)
	if _material != null:
		_material.set_shader_parameter("pattern_mode", _pattern)


func pattern() -> int:
	return _pattern


func body_scale() -> Vector2:
	return _sheet_scale


func sheet_path() -> String:
	return COMPACT_SHEET_PATH


func base_y() -> float:
	return _base_y


func set_color(color: Color) -> void:
	_color = color
	_apply_modulate()


## Shadow look from PlayerTune: scale and opacity near the ground vs. far.
func set_shadow_tune(near_scale: float, far_scale: float, near_alpha: float, far_alpha: float, fade_distance: float) -> void:
	_shadow_near_scale = near_scale
	_shadow_far_scale = far_scale
	_shadow_near_alpha = near_alpha
	_shadow_far_alpha = far_alpha
	_shadow_fade_distance = maxf(fade_distance, 1.0)


## Distance from the player centre down to the ground shadow platform (px).
## Negative hides the shadow (no platform below, or downed/respawning).
func set_shadow_drop(drop: float) -> void:
	_shadow_drop = drop


## Finds the first platform below the player (if any) and stores the drop.
func update_shadow_from_grid(grid: ArenaGrid, center: Vector2, feet_offset: float) -> void:
	if grid == null:
		_shadow_drop = -1.0
		return
	var ground_y := grid.floor_below(center.x, center.y + feet_offset - 1.0)
	_shadow_drop = -1.0 if is_nan(ground_y) else maxf(ground_y - center.y, 0.0)


func shadow_drop() -> float:
	return _shadow_drop


func shadow_scale_now() -> float:
	return _shadow.scale.x


func shadow_alpha_now() -> float:
	return _shadow.modulate.a


## Shadow sits on the platform below and grows wider and fainter with height.
func _update_shadow() -> void:
	if _shadow == null:
		return
	_shadow.visible = _shadow_drop >= 0.0 and _has_sprite and visible
	if not _shadow.visible:
		return
	var t := clampf((_shadow_drop - SHADOW_NEAR_DROP) / _shadow_fade_distance, 0.0, 1.0)
	var scale_now := lerpf(_shadow_near_scale, _shadow_far_scale, t)
	_shadow.position = Vector2(0.0, _shadow_drop - 2.0)
	_shadow.scale = Vector2(scale_now, scale_now * lerpf(1.0, 0.7, t))
	_shadow.modulate = Color(1.0, 1.0, 1.0, lerpf(_shadow_near_alpha, _shadow_far_alpha, t))


## Selects the avatar row of the crew sheet (0..PlayerAnim.CHARACTER_COUNT - 1).
func set_character(index: int) -> void:
	_character = clampi(index, 0, PlayerAnim.CHARACTER_COUNT - 1)
	_sprite.frame = _sheet_frame(PlayerAnim.Frame.IDLE)
	for ghost in _ghosts:
		ghost.frame = _sheet_frame(PlayerAnim.Frame.IDLE)


static func _frame_index(anim_frame: int) -> int:
	return 0 if anim_frame < 0 else anim_frame


func set_shield(charges: int) -> void:
	if _shield == charges:
		return
	_shield = charges
	queue_redraw()


func set_boosted(active: bool) -> void:
	_boosted = active
	_apply_modulate()


func set_invulnerable(active: bool, delta: float = 0.0) -> void:
	_invulnerable = active
	if active:
		_blink_phase += delta
	else:
		_blink_phase = 0.0
	_apply_modulate()


func set_motion_state(velocity: Vector2, on_floor: bool, holding: bool, facing: float, clinging: bool, dashing: bool) -> void:
	_velocity = velocity
	_on_floor = on_floor
	_holding = holding
	_facing = facing
	_clinging = clinging
	_dashing = dashing


func on_spawn() -> void:
	_squash = Vector2(0.3, 0.3)
	_squash_velocity = Vector2.ZERO
	_kick_flash = 0.0
	_dash_flash = 0.0
	_hurt_flash = 0.0
	_throw_flash = 0.0
	_catch_flash = 0.0
	_cheer_left = 0.0
	visible = true


func on_jump() -> void:
	_squash = Vector2(0.82, 1.22)


func on_land(impact_speed: float) -> void:
	var amount := clampf(impact_speed / 800.0, 0.2, 0.75)
	_squash = Vector2(1.0 + 0.35 * amount, 1.0 - 0.3 * amount)


func on_kick(direction_x: float, strength: float = 1.0) -> void:
	_kick_flash = 0.11 * clampf(strength, 0.3, 1.5)
	_squash = Vector2(1.0 + 0.2 * strength, 1.0 - 0.12 * strength)
	if absf(direction_x) > 0.1:
		_facing = signf(direction_x)


func on_catch() -> void:
	_squash = Vector2(0.9, 1.14)
	_kick_flash = 0.0
	_catch_flash = 0.12


func on_throw() -> void:
	_throw_flash = 0.11
	_kick_flash = 0.0
	_squash = Vector2(1.15, 0.9)


func on_cheer() -> void:
	_cheer_left = 1.4


func on_dash() -> void:
	_dash_flash = 0.16
	_squash = Vector2(1.35, 0.75)


func on_hurt() -> void:
	_hurt_flash = 0.3
	_squash = Vector2(1.3, 0.7)


func set_wrap_ghosts(at: Vector2, wrap_size: Vector2, wrap_x: bool, wrap_y: bool, frame: int, scale_now: Vector2) -> void:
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
		ghost.position = Vector2(offset.x, offset.y + _base_y)
		ghost.frame = _sheet_frame(frame)
		ghost.flip_h = _facing < 0.0
		ghost.scale = _sprite_scale(scale_now)
		ghost.modulate = _sprite.modulate


func _process(delta: float) -> void:
	_kick_flash = maxf(0.0, _kick_flash - delta)
	_dash_flash = maxf(0.0, _dash_flash - delta)
	_hurt_flash = maxf(0.0, _hurt_flash - delta)
	_throw_flash = maxf(0.0, _throw_flash - delta)
	_catch_flash = maxf(0.0, _catch_flash - delta)
	_cheer_left = maxf(0.0, _cheer_left - delta)
	var frame := _pick_frame(delta)
	if _has_sprite:
		_sprite.frame = _sheet_frame(frame)
		_sprite.flip_h = _facing < 0.0

	_squash_velocity += (Vector2.ONE - _squash) * SPRING_STIFFNESS * delta
	_squash_velocity *= maxf(0.0, 1.0 - SPRING_DAMPING * delta)
	_squash += _squash_velocity * delta
	_sprite.scale = _sprite_scale(_squash)
	var bob := 0.0
	if _on_floor and absf(_velocity.x) > 30.0 and _kick_flash <= 0.0:
		bob = -absf(sin(_run_time * PI * 0.5)) * 2.0
	_sprite.position.y = _base_y + bob
	_sprite.rotation = -0.25 * _facing if _clinging else 0.0
	if _clinging:
		_sprite.position.y = _base_y + 2.0
	_refresh_ghosts(frame)
	_update_shadow()
	if _shield > 0 or _boosted:
		queue_redraw()


## Flat frame index in the multi-row sheet: character row plus anim frame.
func _sheet_frame(anim_frame: int) -> int:
	return _character * PlayerAnim.FRAME_COUNT + _frame_index(anim_frame)


## Squash/stretch combined with the body-size scale.
func _sprite_scale(squash: Vector2) -> Vector2:
	return Vector2(squash.x * _sheet_scale.x, squash.y * _sheet_scale.y)


func _refresh_ghosts(frame: int) -> void:
	for ghost in _ghosts:
		if ghost.visible:
			ghost.frame = _sheet_frame(frame)
			ghost.flip_h = _facing < 0.0
			ghost.scale = _sprite_scale(_squash)
			ghost.modulate = _sprite.modulate
			ghost.rotation = _sprite.rotation


func _apply_modulate() -> void:
	var tint := _color
	if _boosted:
		tint = Color(minf(tint.r * 1.25 + 0.1, 1.0), minf(tint.g * 1.25 + 0.1, 1.0), minf(tint.b * 1.25 + 0.1, 1.0), tint.a)
	var alpha := 1.0
	if _invulnerable:
		alpha = 0.55 + 0.45 * absf(sin(_blink_phase * 22.0))
	_sprite.modulate = Color(tint.r, tint.g, tint.b, alpha)
	if _material != null:
		var halo := Color(minf(tint.r * 1.15 + 0.2, 1.0), minf(tint.g * 1.15 + 0.2, 1.0), minf(tint.b * 1.15 + 0.2, 1.0), 0.95)
		_material.set_shader_parameter("halo_color", halo)
	for ghost in _ghosts:
		ghost.modulate = _sprite.modulate


func _draw() -> void:
	if _shield > 0:
		var pulse := 0.85 + 0.15 * sin(float(Time.get_ticks_msec()) * 0.008)
		draw_arc(Vector2.ZERO, 25.0 * pulse, 0.0, TAU, 32, Color(0.45, 0.9, 1.0, 0.85), 2.5, true)
		draw_arc(Vector2.ZERO, 21.0, 0.0, TAU, 24, Color(0.45, 0.9, 1.0, 0.3), 1.5, true)
	if _boosted:
		for index in 3:
			var angle := float(index) * TAU / 3.0 + float(Time.get_ticks_msec()) * 0.004
			var point := Vector2(cos(angle), sin(angle)) * 22.0 + Vector2(0.0, 8.0)
			draw_circle(point, 2.0, Color(1.0, 0.85, 0.3, 0.8))


func _pick_frame(delta: float) -> int:
	if _expression >= 0:
		return _expression
	if _hurt_flash > 0.0:
		return PlayerAnim.Frame.HURT
	if _dash_flash > 0.0:
		return PlayerAnim.Frame.DASH
	if _throw_flash > 0.0:
		return PlayerAnim.Frame.THROW
	if _kick_flash > 0.0:
		return PlayerAnim.Frame.KICK
	if _catch_flash > 0.0:
		return PlayerAnim.Frame.CATCH
	if _cheer_left > 0.0:
		return PlayerAnim.Frame.CHEER
	if _holding:
		return PlayerAnim.Frame.HOLD
	if _clinging:
		return PlayerAnim.Frame.CLING
	if not _on_floor:
		return PlayerAnim.Frame.JUMP if _velocity.y < 0.0 else PlayerAnim.Frame.FALL
	if absf(_velocity.x) > 25.0:
		_run_time += delta * clampf(absf(_velocity.x) * 0.05, 6.0, 16.0)
		return PlayerAnim.RUN_FRAMES[int(_run_time) % PlayerAnim.RUN_FRAMES.size()]
	_run_time = 0.0
	return PlayerAnim.Frame.IDLE


static func _load_texture(path: String) -> Texture2D:
	if not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D
