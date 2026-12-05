shader_type canvas_item;

uniform sampler2D wind_mask : filter_linear, repeat_disable;
uniform float wind_strength : hint_range(0.0, 0.01) = 0.0016;
uniform float wind_speed : hint_range(0.2, 4.0) = 1.35;
uniform float gust_strength : hint_range(0.0, 2.0) = 0.80;

void fragment() {
	vec4 mask = texture(wind_mask, UV);
	float amp = mask.r;
	float phase = mask.g * 6.2831853;
	float spd_mult = mix(0.65, 1.45, mask.b);
	float t = TIME * wind_speed * spd_mult;

	// Passing afternoon breeze gust wave sweeping left-to-right across the station
	float gust = 0.65 + gust_strength * 0.35 * sin(TIME * 0.55 - UV.x * 3.2);
	float sway_x = sin(t + phase + UV.y * 5.5) * 0.72 + sin(t * 2.1 + phase * 1.7) * 0.28;
	float sway_y = cos(t * 1.4 + phase + UV.x * 7.0) * 0.35;

	vec2 offset = vec2(sway_x, sway_y * 0.5) * wind_strength * amp * gust;
	COLOR = texture(TEXTURE, clamp(UV - offset, vec2(0.0), vec2(1.0)));
}
