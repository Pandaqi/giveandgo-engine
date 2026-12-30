shader_type canvas_item;
render_mode unshaded;
// Shared pixel-perfect outline for sprite silhouettes.
// Opaque texels keep their texture colour (tinted by the node's modulate /
// self_modulate); transparent texels become a hard ring of whole texels in
// outline_color, then an optional halo ring outside it. Sampling happens on
// the texture's own pixel grid and uses a hard alpha cutoff, so nearest
// scaled sprites get a crisp stepped outline, never a soft blur.
// Use through the PixelOutline helper (res://giveandgo-engine/core/fx/pixel-outline.gd).

uniform vec4 outline_color : source_color = vec4(0.035, 0.03, 0.06, 1.0);
uniform int outline_px : hint_range(1, 4) = 2;
uniform vec4 halo_color : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform int halo_px : hint_range(0, 4) = 0;
uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float flash : hint_range(0.0, 1.0) = 0.0;

const float ALPHA_CUTOFF = 0.35;

float alpha_at(vec2 uv) {
	return texture(TEXTURE, clamp(uv, vec2(0.0), vec2(1.0))).a;
}

void fragment() {
	vec4 mod = COLOR;
	vec4 tex = texture(TEXTURE, UV);
	if (tex.a > ALPHA_CUTOFF) {
		vec3 rgb = mix(tex.rgb * mod.rgb, flash_color.rgb, flash);
		COLOR = vec4(rgb, tex.a * mod.a);
		return;
	}
	vec2 px = TEXTURE_PIXEL_SIZE;
	int total = outline_px + halo_px;
	int ring = 0;
	for (int r = 1; r <= 8; r++) {
		if (r > total) {
			break;
		}
		float fr = float(r);
		float a = 0.0;
		a = max(a, alpha_at(UV + vec2(fr, 0.0) * px));
		a = max(a, alpha_at(UV + vec2(-fr, 0.0) * px));
		a = max(a, alpha_at(UV + vec2(0.0, fr) * px));
		a = max(a, alpha_at(UV + vec2(0.0, -fr) * px));
		a = max(a, alpha_at(UV + vec2(fr, fr) * px));
		a = max(a, alpha_at(UV + vec2(-fr, fr) * px));
		a = max(a, alpha_at(UV + vec2(fr, -fr) * px));
		a = max(a, alpha_at(UV + vec2(-fr, -fr) * px));
		if (a > ALPHA_CUTOFF) {
			ring = r;
			break;
		}
	}
	if (ring > 0 && ring <= outline_px) {
		COLOR = vec4(outline_color.rgb, outline_color.a * mod.a);
	} else if (ring > outline_px) {
		COLOR = vec4(halo_color.rgb, halo_color.a * mod.a);
	} else {
		COLOR = vec4(0.0);
	}
}
