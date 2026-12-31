shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
// Molten rock under a crust that cracks as it moves. UV is in metres, with v running downstream.
// Red in the corner colours is how much the crust has set: 1 by the banks, 0 where it runs free.

#include "film.gdshaderinc"

uniform sampler2D cloud_map : filter_linear_mipmap, repeat_enable;
uniform sampler2D ripple_map : filter_linear_mipmap, repeat_enable; // blue is a lace of thin lines
uniform float speed = 0.0; // metres a second
uniform float heat = 1.0;

void fragment() {
	float down = speed * TIME;
	vec2 p = UV;
	vec2 bend = texture(cloud_map, vec2(p.x, p.y - down * 0.8) / 23.0 + TIME * 0.0016).rg - 0.5;
	vec2 q = p + bend * 2.6;
	float broad = texture(cloud_map, vec2(q.x, q.y - down) / 17.0 + vec2(TIME * 0.0011, 0.0)).r;
	float fine = texture(cloud_map, vec2(q.x, q.y - down * 1.15) / 5.3 - vec2(0.0, TIME * 0.0024)).g;
	float seams = texture(ripple_map, vec2(q.x, q.y - down) / 11.0 + bend * 0.04).b;
	float threads = texture(ripple_map, vec2(q.x, q.y - down) / 4.1 + 0.37).b;
	// Where it's hottest the crust has melted away. Everywhere else you only see fire in the cracks.
	float melt = smoothstep(0.46, 0.8, broad + (fine - 0.5) * 0.7 + 0.02 - COLOR.r * 0.38);
	float crack = max(smoothstep(0.42, 0.95, seams), smoothstep(0.5, 1.0, threads) * 0.55) * (1.0 - 0.45 * COLOR.r);
	float pulse = 0.88 + 0.12 * sin(TIME * 0.9 + broad * 19.0);
	float hot = clamp(max(melt * (0.5 + 0.55 * fine), crack * (0.42 + 0.4 * broad)), 0.0, 1.0) * pulse * heat;
	vec3 light = vec3(0.012, 0.009, 0.008) * (0.4 + fine) * (1.0 + 2.0 * sky_light);
	light += vec3(0.55, 0.035, 0.004) * smoothstep(0.02, 0.35, hot) * 1.1;
	light += vec3(2.7, 0.42, 0.02) * smoothstep(0.22, 0.8, hot);
	light += vec3(2.6, 1.3, 0.16) * smoothstep(0.66, 1.0, hot);
	ALBEDO = mix(film(light), haze.rgb, hazy(length(VERTEX)) * (1.0 - 0.6 * hot));
}
