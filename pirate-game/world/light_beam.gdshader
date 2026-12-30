shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, fog_disabled, shadows_disabled, depth_draw_never;
// One long sheet for each beam. It rolls around its own middle so its flat side always
// faces you, which makes it look round.

uniform float strength = 0.0;

void vertex() {
	vec3 along = normalize(MODEL_MATRIX[2].xyz);
	vec3 middle = MODEL_MATRIX[3].xyz + along * VERTEX.z;
	vec3 side = normalize(cross(along, CAMERA_POSITION_WORLD - middle));
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(middle + side * VERTEX.x, 1.0);
}

void fragment() {
	float across = 1.0 - abs(UV.x * 2.0 - 1.0);
	ALBEDO = vec3(1.0, 0.86, 0.6) * strength * 0.4 * smoothstep(0.0, 1.0, across) * pow(1.0 - UV.y, 1.6);
}
