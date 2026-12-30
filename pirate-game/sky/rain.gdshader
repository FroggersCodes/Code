shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
// Every drop lives in a box around the camera. When one falls out of the bottom it comes
// back in at the top, so a few hundred look like endless rain.

uniform float amount = 0.0;
uniform vec3 fallen = vec3(0.0); // how far the rain has moved so far
uniform vec3 falling = vec3(0.0, -1.0, 0.0);
uniform vec3 color : source_color = vec3(0.75, 0.83, 0.88);

const vec3 BOX = vec3(34.0, 20.0, 34.0);

void vertex() {
	vec3 drop = mod(MODEL_MATRIX[3].xyz + fallen - CAMERA_POSITION_WORLD, BOX) - BOX * 0.5;
	vec3 side = normalize(cross(falling, drop));
	float shown = step(fract(float(INSTANCE_ID) * 0.618), amount);
	vec3 world = CAMERA_POSITION_WORLD + drop + (falling * VERTEX.y * 0.75 + side * VERTEX.x * 0.011) * shown;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
}

void fragment() {
	ALBEDO = color;
	ALPHA = 0.32;
}
