shader_type canvas_item;

uniform sampler2D wind_mask : filter_linear, repeat_disable;
uniform float wind_strength : hint_range(0.0, 0.01) = 0.0018;
uniform float wind_speed : hint_range(0.2, 4.0) = 1.40;
uniform float gust_strength : hint_range(0.0, 2.0) = 0.85;

void fragment() {
	vec4 mask = texture(wind_mask, UV);
	float amp = mask.r;
	float phase = mask.g * 6.2831853;
	float spd_mult = mix(0.65, 1.45, mask.b);
	float t = TIME * wind_speed * spd_mult;

	// Coherent cluster-level breeze wave so leaves stay sharp while swaying
	float gust = 0.65 + gust_strength * 0.35 * sin(TIME * 0.55 - UV.x * 2.4);
	float sway_x = sin(t + phase + UV.y * 2.2) * 0.78 + sin(t * 2.0 + phase * 1.3) * 0.22;
	float sway_y = cos(t * 1.3 + phase + UV.x * 2.6) * 0.32;

	vec2 raw_offset = vec2(sway_x, sway_y * 0.45) * wind_strength * amp * gust;
	// Snap UV displacement to exact texture pixels so moving leaves never bilinearly smear
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec2 snapped_offset = floor(raw_offset / px + 0.5) * px;
	COLOR = texture(TEXTURE, clamp(UV - snapped_offset, vec2(0.0), vec2(1.0)));
}
