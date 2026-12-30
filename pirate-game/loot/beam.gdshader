shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled, fog_disabled;
// The column of light that marks loot from far away.

uniform vec3 beam_color : source_color = vec3(1.0, 0.8, 0.25);
uniform float strength = 0.9;

varying float up;

void vertex() {
	up = VERTEX.y + 0.5;
	// Get wider with distance so the beam never shrinks to a hairline.
	float away = distance(NODE_POSITION_WORLD, CAMERA_POSITION_WORLD);
	VERTEX.xz *= 0.6 + away / 90.0;
}

void fragment() {
	float middle = pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.2);
	ALBEDO = beam_color;
	ALPHA = middle * (1.0 - up) * strength;
}
