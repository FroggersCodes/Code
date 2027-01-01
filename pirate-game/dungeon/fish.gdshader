shader_type spatial;
render_mode ambient_light_disabled, cull_disabled, fog_disabled;
// Swims a whole school round a room on the graphics card. INSTANCE_CUSTOM holds how far each fish is behind the
// first one, how far it is to the side and above, and how big it is.

#include "res://models/daylight.gdshaderinc"

uniform vec2 reach = vec2(5.0, 5.0); // how far from the middle they go
uniform float pace = 0.3; // radians a second
uniform float start = 0.0;
uniform float glow = 0.0; // of the bright parts

varying float shine;

vec3 way_round(float angle) {
	float wander = 1.0 + 0.22 * sin(angle * 2.0 + start * 3.0) + 0.1 * sin(angle * 5.0 + start);
	return vec3(cos(angle) * reach.x * wander, 0.5 * sin(angle * 3.0 + start), sin(angle) * reach.y * wander);
}

void vertex() {
	float angle = start + TIME * pace - INSTANCE_CUSTOM.x / max(reach.x, 1.0) * sign(pace);
	vec3 here = way_round(angle);
	vec3 ahead = normalize(way_round(angle + 0.03 * sign(pace)) - here);
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), ahead));
	vec3 up = cross(ahead, side);
	vec3 point = VERTEX * INSTANCE_CUSTOM.w;
	point.x += 0.22 * sin(TIME * 9.0 + INSTANCE_CUSTOM.x * 31.0 - VERTEX.z * 7.0) * max(-VERTEX.z + 0.1, 0.0) * INSTANCE_CUSTOM.w; // the tail does most of the work
	float drift = sin(TIME * 0.7 + INSTANCE_CUSTOM.x * 19.0) * 0.12;
	VERTEX = here + side * (point.x + INSTANCE_CUSTOM.y + drift) + up * (point.y + INSTANCE_CUSTOM.z) + ahead * point.z;
	NORMAL = normalize(side * NORMAL.x + up * NORMAL.y + ahead * NORMAL.z);
	shine = 1.0 - COLOR.a;
}

void fragment() {
	vec3 normal = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	NORMAL = normal;
	_paint = real(COLOR.rgb);
	_finish = vec4(0.42, 0.25, 0.3, 1.0);
	_shade = shade(_paint, (INV_VIEW_MATRIX * vec4(normal, 0.0)).xyz, (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz, 0.42, 0.25, 1.0) + _paint * 2.6 * glow * step(0.75, max(COLOR.g, COLOR.b));
	SHOW;
}
