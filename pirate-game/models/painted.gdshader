shader_type spatial;
render_mode cull_disabled;
// Paints everything built with LowPoly. Vertex colours are the paint. UV.x counts planks and
// UV.y is how dark the gaps between them are. UV2.x is how far a part swings in the wind and
// UV2.y is how much it glows at night.

global uniform float night; // 0 in daylight, 1 in the dark
global uniform vec2 wind;

void vertex() {
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = pow(COLOR.rgb, vec3(2.2));
	}
	if (UV2.x > 0.0) {
		vec2 spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
		float gust = 0.5 + 0.6 * sin(TIME * 1.7 + spot.x * 0.35 + spot.y * 0.27) + 0.25 * sin(TIME * 3.1 + spot.x * 0.9);
		VERTEX += vec3(wind.x, 0.0, wind.y) * mat3(MODEL_MATRIX) * gust * UV2.x;
	}
}

void fragment() {
	float blur = fwidth(UV.x);
	float far = smoothstep(0.25, 0.8, blur); // planks fade out before they get too thin to draw
	float tint = 0.93 + 0.14 * fract(sin(floor(UV.x) * 91.7) * 437.3);
	float to_edge = 0.5 - abs(fract(UV.x) - 0.5);
	float gap = (1.0 - smoothstep(0.03, 0.05 + blur, to_edge)) * UV.y;
	ALBEDO = COLOR.rgb * mix(1.0, mix(tint * (1.0 - gap), 1.0, far), step(0.001, UV.y));
	EMISSION = COLOR.rgb * UV2.y * mix(0.2, 1.5, night);
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
}
