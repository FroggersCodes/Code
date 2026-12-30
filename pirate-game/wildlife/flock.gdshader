shader_type spatial;
render_mode cull_disabled;
// Flies a whole flock in circles on the graphics card. INSTANCE_CUSTOM holds each bird's
// starting angle, distance, height and speed.

uniform float seconds = 0.0;
uniform float scattered = 0.0; // 1 sends them up and away
uniform float awake = 1.0;

void vertex() {
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = pow(COLOR.rgb, vec3(2.2));
	}
	float angle = INSTANCE_CUSTOM.x * TAU + seconds * INSTANCE_CUSTOM.w;
	float reach = INSTANCE_CUSTOM.y * (1.0 + 0.22 * sin(seconds * 0.31 + INSTANCE_CUSTOM.x * 40.0)) + scattered * 34.0;
	float height = INSTANCE_CUSTOM.z + 1.3 * sin(seconds * 0.47 + INSTANCE_CUSTOM.x * 25.0) + scattered * 24.0;

	// Flap for a bit, then glide for a bit.
	float effort = smoothstep(-0.1, 0.5, sin(seconds * 0.7 + INSTANCE_CUSTOM.x * 60.0) + scattered * 2.0);
	float wing = 0.16 + (0.62 * sin(seconds * 10.0 + INSTANCE_CUSTOM.x * 90.0) + 0.1) * effort;
	vec3 point = VERTEX;
	float along_wing = max(abs(point.x) - 0.08, 0.0);
	point.y += along_wing * along_wing * wing * 0.75;
	point.x *= 1.0 - 0.15 * along_wing * abs(wing);

	float bank = 0.42; // lean into the turn
	point.xy = mat2(vec2(cos(bank), sin(bank)), vec2(-sin(bank), cos(bank))) * point.xy;
	vec2 out_from_middle = vec2(cos(angle), sin(angle));
	vec2 ahead = vec2(-out_from_middle.y, out_from_middle.x); // which way it's flying
	vec3 turned = vec3(-out_from_middle.x * point.x - ahead.x * point.z, point.y, -out_from_middle.y * point.x - ahead.y * point.z);
	VERTEX = turned * awake + vec3(out_from_middle.x * reach, height, out_from_middle.y * reach);
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec3 normal = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	NORMAL = dot(normal, VIEW) < 0.0 ? -normal : normal;
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.9;
	SPECULAR = 0.1;
}
