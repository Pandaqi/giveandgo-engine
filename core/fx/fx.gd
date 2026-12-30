class_name Fx
extends RefCounted
## One-shot particle bursts and rings, built purely from code and data.

enum Kind { DOT, STAR, CONFETTI, RING }

const TEXTURES: Dictionary = {
	Kind.DOT: "res://giveandgo-engine/core/art/particle-dot.png",
	Kind.STAR: "res://giveandgo-engine/core/art/particle-star.png",
	Kind.CONFETTI: "res://giveandgo-engine/core/art/particle-confetti.png",
	Kind.RING: "res://giveandgo-engine/core/art/particle-ring.png",
}
const RING_TEXTURE_RADIUS := 26.0
const PARTICLE_Z := 6


static func burst(
	parent: Node,
	kind: Kind,
	world_position: Vector2,
	color: Color,
	amount: int,
	speed: float,
	lifetime: float,
	gravity: float = 0.0,
	spread_deg: float = 180.0
) -> void:
	if parent == null or kind == Kind.RING:
		return
	var particles := CPUParticles2D.new()
	particles.texture = _texture_for(kind)
	particles.position = world_position
	particles.z_index = PARTICLE_Z
	particles.amount = maxi(1, amount)
	particles.lifetime = maxf(0.05, lifetime)
	particles.one_shot = true
	particles.explosiveness = 0.92
	particles.direction = Vector2.UP
	particles.spread = spread_deg
	particles.initial_velocity_min = speed * 0.45
	particles.initial_velocity_max = speed
	particles.gravity = Vector2(0.0, gravity)
	particles.damping_min = speed * 0.3
	particles.damping_max = speed * 0.7
	particles.angular_velocity_min = -260.0
	particles.angular_velocity_max = 260.0
	particles.scale_amount_min = 0.45
	particles.scale_amount_max = 1.0
	particles.color = color
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	particles.color_ramp = fade
	particles.emitting = true
	parent.add_child(particles)
	var tree := parent.get_tree()
	if tree != null:
		tree.create_timer(particles.lifetime + 0.5, false).timeout.connect(particles.queue_free)


## Expanding, fading ring. `radius` is the final radius in pixels.
static func ring(parent: Node, world_position: Vector2, color: Color, radius: float, duration: float) -> void:
	if parent == null or radius <= 0.0:
		return
	var texture := _texture_for(Kind.RING)
	if texture == null:
		return
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.position = world_position
	sprite.z_index = PARTICLE_Z
	sprite.modulate = color
	sprite.scale = Vector2.ONE * 0.2
	parent.add_child(sprite)
	var tween := sprite.create_tween().set_parallel(true)
	var target_scale := maxf(0.2, radius / RING_TEXTURE_RADIUS)
	tween.tween_property(sprite, "scale", Vector2.ONE * target_scale, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(sprite, "modulate:a", 0.0, duration).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(sprite.queue_free)


static func _texture_for(kind: Kind) -> Texture2D:
	var path: String = TEXTURES.get(kind, "") as String
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D
