shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
// A manta ray's wings go up and down, and the tips lag behind. Its back stays still, because that's where you stand.

#include "res://models/daylight.gdshaderinc"

uniform float luck = 0.0;

varying float glow;

void vertex() {
	float out_there = max(abs(VERTEX.x) - 1.2, 0.0);
	float beat = TIME * 1.5 + luck * 6.3 - out_there * 0.9 - VERTEX.z * 0.25;
	VERTEX.y += sin(beat) * out_there * out_there * 0.4;
	NORMAL = normalize(NORMAL + vec3(-sign(VERTEX.x) * sin(beat) * out_there * 0.5, 0.0, 0.0));
	float tail = max(VERTEX.z - 1.1, 0.0);
	VERTEX.x += sin(TIME * 1.3 + tail * 1.4) * tail * 0.12;
	glow = 1.0 - COLOR.a;
}

void fragment() {
	_paint = real(COLOR.rgb);
	_finish = vec4(0.38, 0.35, 0.3, 1.0);
	_shade = shade(_paint, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz, (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz, 0.38, 0.35, 1.0) + _paint * 2.0 * step(0.001, glow) * step(0.7, COLOR.g);
	SHOW;
}
