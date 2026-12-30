shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;
// Flat-shaded clouds with their own light, so they can go pink at dusk and grey in a storm.

uniform vec3 lit_color : source_color = vec3(1.0);
uniform vec3 shade_color : source_color = vec3(0.72, 0.8, 0.88);
uniform vec3 haze_color : source_color = vec3(0.85, 0.92, 0.93);
uniform vec3 to_light = vec3(0.3, 0.8, 0.5);

varying vec3 world;

void vertex() {
	VERTEX.y *= VERTEX.y < 0.0 ? 0.25 : 1.0; // flat underneath
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 normal = normalize(cross(dFdx(world), dFdy(world)));
	normal *= dot(normal, world - CAMERA_POSITION_WORLD) > 0.0 ? -1.0 : 1.0;
	float light = 0.5 + 0.32 * dot(normal, to_light) + 0.26 * normal.y;
	vec3 color = mix(shade_color, lit_color, smoothstep(0.1, 0.95, light));
	float away = distance(world.xz, CAMERA_POSITION_WORLD.xz);
	ALBEDO = mix(color, haze_color, 0.85 * smoothstep(500.0, 2300.0, away));
}
