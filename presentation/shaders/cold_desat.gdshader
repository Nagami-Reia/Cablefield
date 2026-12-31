shader_type canvas_item;

// Active Noise Reduction (主动降噪) — desaturates unfocused devices/thumbnails toward cool steel.

uniform float desat : hint_range(0.0, 1.0) = 0.65;
uniform float brightness : hint_range(0.2, 1.2) = 0.72;
uniform vec3 cool_tint : source_color = vec3(0.84, 0.90, 0.98);

void fragment() {
	vec4 src = texture(TEXTURE, UV) * COLOR;
	float luma = dot(src.rgb, vec3(0.299, 0.587, 0.114));
	vec3 gray = vec3(luma) * cool_tint;
	vec3 mixed = mix(src.rgb, gray, desat) * brightness;
	COLOR = vec4(mixed, src.a);
}
