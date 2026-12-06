shader_type canvas_item;

uniform float sway_amount : hint_range(0.0, 10.0) = 2.2;
uniform float sway_speed : hint_range(0.1, 4.0) = 0.85;
uniform float phase_offset = 0.0;
uniform float sway_y_amount : hint_range(0.0, 0.5) = 0.11;

void vertex() {
	float bend = pow(max(0.0, 1.0 - UV.y), 1.6);
	float t = TIME * sway_speed + phase_offset;
	float breeze_envelope = 0.38 + 0.62 * pow(0.5 + 0.5 * sin(TIME * 0.34 + phase_offset * 0.45), 1.35);
	float wave = 0.68 * sin(t) + 0.32 * sin(t * 1.93 + 1.1);
	float dx = wave * breeze_envelope * sway_amount * bend;
	VERTEX.x += dx;
	VERTEX.y += abs(dx) * sway_y_amount * bend;
}
