shader_type canvas_item;
render_mode blend_mix;

// iOS 27 Liquid Glass shader for Godot 4.6.2 (gl_compatibility safe).
// Uses screen texture copied via BackBufferCopy for real frosted refraction + directional specular rim.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform vec2 panel_size = vec2(200.0, 50.0);
uniform float corner_radius = 16.0;
uniform float blur_radius = 5.5;
uniform float refract_strength = 0.008;
uniform vec4 tint_color : source_color = vec4(0.047, 0.059, 0.078, 0.68);
uniform vec4 rim_hi_color : source_color = vec4(0.957, 0.965, 0.973, 0.58);
uniform vec4 rim_lo_color : source_color = vec4(0.490, 0.525, 0.561, 0.34);

float sd_rounded_box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + vec2(r);
	return min(max(q.x, q.y), 0.0) + length(max(q, vec2(0.0))) - r;
}

vec3 sample_blurred(vec2 uv, vec2 px) {
	vec3 col = texture(screen_tex, uv).rgb * 0.16;
	vec2 o1 = px * blur_radius;
	vec2 o2 = px * (blur_radius * 0.58);
	// 12-tap ring + center = 13-tap Gaussian-disk frosted blur
	col += texture(screen_tex, uv + vec2(o1.x, 0.0)).rgb * 0.08;
	col += texture(screen_tex, uv + vec2(-o1.x, 0.0)).rgb * 0.08;
	col += texture(screen_tex, uv + vec2(0.0, o1.y)).rgb * 0.08;
	col += texture(screen_tex, uv + vec2(0.0, -o1.y)).rgb * 0.08;
	col += texture(screen_tex, uv + vec2(o2.x, o2.y)).rgb * 0.07;
	col += texture(screen_tex, uv + vec2(-o2.x, o2.y)).rgb * 0.07;
	col += texture(screen_tex, uv + vec2(o2.x, -o2.y)).rgb * 0.07;
	col += texture(screen_tex, uv + vec2(-o2.x, -o2.y)).rgb * 0.07;
	col += texture(screen_tex, uv + vec2(o1.x * 0.72, o1.y * 0.72)).rgb * 0.06;
	col += texture(screen_tex, uv + vec2(-o1.x * 0.72, o1.y * 0.72)).rgb * 0.06;
	col += texture(screen_tex, uv + vec2(o1.x * 0.72, -o1.y * 0.72)).rgb * 0.06;
	col += texture(screen_tex, uv + vec2(-o1.x * 0.72, -o1.y * 0.72)).rgb * 0.06;
	return col;
}

void fragment() {
	vec2 p_size = max(panel_size, vec2(8.0));
	vec2 p = (UV - vec2(0.5)) * p_size;
	float r = clamp(corner_radius, 0.0, min(p_size.x, p_size.y) * 0.49);
	float d = sd_rounded_box(p, p_size * 0.5, r);

	float alpha_mask = 1.0 - smoothstep(-0.75, 0.75, d);
	if (alpha_mask <= 0.001) {
		discard;
	}

	// Approximate outward normal via finite differences
	vec2 e = vec2(1.0, 0.0);
	float dx = sd_rounded_box(p + e.xy, p_size * 0.5, r) - sd_rounded_box(p - e.xy, p_size * 0.5, r);
	float dy = sd_rounded_box(p + e.yx, p_size * 0.5, r) - sd_rounded_box(p - e.yx, p_size * 0.5, r);
	vec2 n = normalize(vec2(dx, dy) + vec2(0.0001));

	// Optical rim refraction bends background slightly near inner border
	float rim_band = smoothstep(-18.0, -1.0, d);
	vec2 refr_uv = clamp(SCREEN_UV - n * rim_band * refract_strength, vec2(0.001), vec2(0.999));
	vec3 bg = sample_blurred(refr_uv, SCREEN_PIXEL_SIZE);

	// Blend glass tint & subtle diagonal liquid sheen
	float sheen = clamp((1.0 - (UV.x * 0.55 + UV.y * 0.45)), 0.0, 1.0) * 0.055;
	vec3 glass = mix(bg, tint_color.rgb, tint_color.a) + vec3(sheen);

	// Crisp 1.3px directional liquid specular rim (brightest top-left)
	float rim = 1.0 - smoothstep(0.0, 1.45, abs(d + 0.75));
	float dir_light = clamp(dot(-n, normalize(vec2(0.65, 0.76))) * 0.5 + 0.5, 0.0, 1.0);
	vec4 rim_col = mix(rim_lo_color, rim_hi_color, dir_light);
	glass = mix(glass, rim_col.rgb, rim * rim_col.a);

	COLOR = vec4(glass, alpha_mask);
}
