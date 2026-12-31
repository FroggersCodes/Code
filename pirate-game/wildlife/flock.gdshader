shader_type spatial;
render_mode ambient_light_disabled, cull_disabled, fog_disabled;
// Flies a whole flock in circles on the graphics card. INSTANCE_CUSTOM holds each bird's
// starting angle, distance, height and speed.

#include "../models/daylight.gdshaderinc"

uniform float seconds = 0.0;
uniform float scattered = 0.0; // 1 sends them up and away
uniform float awake = 1.0;

void vertex() {
	float angle = INSTANCE_CUSTOM.x * TAU + seconds * INSTANCE_CUSTOM.w;
	float reach = INSTANCE_CUSTOM.y * (1.0 + 0.22 * sin(seconds * 0.31 + INSTANCE_CUSTOM.x * 40.0)) + scattered * 34.0;
	float height = INSTANCE_CUSTOM.z + 1.3 * sin(seconds * 0.47 + INSTANCE_CUSTOM.x * 25.0) + scattered * 24.0;

	// Flap for a bit, then glide for a bit.
	float effort = smoothstep(-0.1, 0.5, sin(seconds * 0.7 + INSTANCE_CUSTOM.x * 60.0) + scattered * 2.0);
	float wing = 0.16 + (0.62 * sin(seconds * 10.0 + INSTANCE_CUSTOM.x * 90.0) + 0.1) * effort;
	vec3 point = VERTEX;
	vec3 normal = NORMAL;
	float along_wing = max(abs(point.x) - 0.08, 0.0);
	point.y += along_wing * along_wing * wing * 0.75;
	normal.x -= sign(point.x) * along_wing * wing * 1.5 * normal.y;
	point.x *= 1.0 - 0.15 * along_wing * abs(wing);

	const float BANK = 0.42; // lean into the turn
	mat2 lean = mat2(vec2(cos(BANK), sin(BANK)), vec2(-sin(BANK), cos(BANK)));
	point.xy = lean * point.xy;
	normal.xy = lean * normal.xy;
	vec2 away = vec2(cos(angle), sin(angle));
	vec2 ahead = vec2(-away.y, away.x); // which way it's flying
	VERTEX = vec3(-away.x * point.x - ahead.x * point.z, point.y, -away.y * point.x - ahead.y * point.z) * awake + vec3(away.x * reach, height, away.y * reach);
	NORMAL = normalize(vec3(-away.x * normal.x - ahead.x * normal.z, normal.y, -away.y * normal.x - ahead.y * normal.z));
}

void fragment() {
	vec3 normal = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	NORMAL = normal;
	_paint = real(COLOR.rgb);
	_finish = vec4(0.85, 0.0, 0.6, 1.0); // the sun shines through their feathers a bit
	_shade = shade(_paint, (INV_VIEW_MATRIX * vec4(normal, 0.0)).xyz, (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz, 0.85, 0.0, 1.0);
	SHOW;
}
