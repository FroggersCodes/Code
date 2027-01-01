shader_type spatial;
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled;
// What the sea looks like when your eyes are under it: things fade into green a few metres away, and the
// surface is a bright, wobbling ceiling. It's drawn over the whole screen.

uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D ripples : repeat_enable, filter_linear_mipmap;
uniform float surface = 0.0; // how high the water is where you are
uniform float light = 1.0; // 1 is the middle of the day
uniform float clock = 0.0;
uniform float thick = 0.17;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	float depth = texture(depth_texture, SCREEN_UV).x;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV, depth) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth);
#endif
	vec4 view = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	view.xyz /= view.w;
	float away = length(view.xyz);
	vec3 ray = normalize((INV_VIEW_MATRIX * vec4(view.xyz, 0.0)).xyz);

	float down = surface - CAMERA_POSITION_WORLD.y;
	vec3 murk = mix(vec3(0.03, 0.2, 0.25), vec3(0.1, 0.42, 0.46), clamp(0.5 + ray.y * 0.7, 0.0, 1.0)) * light;
	vec3 seen = murk;
	float solid = 0.0;
	if (ray.y > 0.015 && down / ray.y < away) { // you're looking at the surface from below
		away = down / ray.y;
		vec2 spot = CAMERA_POSITION_WORLD.xz + ray.xz * away;
		vec2 tilt = texture(ripples, spot * 0.11 + clock * vec2(0.02, 0.013)).xy + texture(ripples, spot * 0.23 - clock * vec2(0.017, 0.03)).xy - 1.0;
		// Straight up you can see out. Further to the side it's a mirror.
		float out_there = smoothstep(0.56, 0.78, ray.y + (tilt.x + tilt.y) * 0.35);
		seen = mix(murk * 1.25, vec3(0.62, 0.9, 0.93) * light, out_there) + vec3(0.25, 0.35, 0.33) * light * smoothstep(0.25, 0.7, abs(tilt.x - tilt.y));
		solid = 1.0;
	}
	float fade = 1.0 - exp(-away * thick);
	ALBEDO = mix(seen, murk, fade * solid);
	ALPHA = max(solid, min(fade + 0.12, 1.0));
}
