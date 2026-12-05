shader_type canvas_item;

uniform float intensity : hint_range(0.0, 1.0) = 0.36;
uniform float softness : hint_range(0.1, 1.0) = 0.58;
uniform vec4 vignette_color : source_color = vec4(0.05, 0.03, 0.04, 1.0);

void fragment() {
	vec2 centered = UV - vec2(0.5);
	// Slight horizontal oval aspect so 16:9 edges frame cleanly
	centered.x *= 0.88;
	float dist = length(centered) * 1.4142135;
	float vig = smoothstep(1.0 - softness, 1.15, dist) * intensity;
	COLOR = vec4(vignette_color.rgb, clamp(vig, 0.0, 0.85));
}
