shader_type canvas_item;
// Draws land as an old hand-drawn map, from the same height picture the sea uses.

uniform sampler2D seabed : filter_linear, repeat_disable;
uniform float seabed_size = 2800.0;
uniform vec2 center = vec2(0.0); // the place in the world at the middle of the map
uniform float width = 2300.0; // metres across
uniform vec3 ink : source_color = vec3(0.29, 0.2, 0.125);
uniform vec3 low_land : source_color = vec3(0.76, 0.62, 0.39);
uniform vec3 high_land : source_color = vec3(0.52, 0.36, 0.2);
uniform vec3 shallows : source_color = vec3(0.36, 0.5, 0.53);

void fragment() {
	vec2 spot = center + (UV - 0.5) * width;
	float height = texture(seabed, spot / seabed_size + 0.5).r;
	float per_pixel = max(fwidth(height), 0.0001);
	float metres = fwidth(UV.x) * width;

	vec4 color = vec4(0.0);
	if (height > 0.0) {
		color = vec4(mix(low_land, high_land, clamp(height / 32.0, 0.0, 1.0)), 0.75);
		// A thin line every 5 metres up, if the map is big enough to show them.
		float to_line = abs(fract(height / 5.0 + 0.5) - 0.5) * 5.0 / per_pixel;
		float line = (1.0 - smoothstep(0.4, 1.3, to_line)) * step(3.0, height) * step(metres, 1.6);
		color = mix(color, vec4(ink, 0.8), line * 0.7);
	} else if (height > -1.8) {
		color = vec4(shallows, step(fract((UV.x + UV.y) * width / metres / 6.0), 0.35) * 0.45);
	}
	float coast = 1.0 - smoothstep(0.7, 1.7, abs(height) / per_pixel);
	COLOR = mix(color, vec4(ink, 0.95), coast);
}
