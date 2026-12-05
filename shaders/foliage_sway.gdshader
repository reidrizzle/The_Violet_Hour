shader_type canvas_item;

uniform float sway_amount : hint_range(0.0, 10.0) = 2.6;
uniform float sway_speed : hint_range(0.1, 4.0) = 1.35;
uniform float phase_offset = 0.0;
uniform float sway_y_amount : hint_range(0.0, 0.5) = 0.08;

void vertex() {
	float bend = pow(max(0.0, 1.0 - UV.y), 1.6);
	float t = TIME * sway_speed + phase_offset;
	float gust = 0.65 * sin(t) + 0.35 * sin(t * 2.17 + 1.3);
	float dx = gust * sway_amount * bend;
	VERTEX.x += dx;
	VERTEX.y += abs(dx) * sway_y_amount * bend;
}
