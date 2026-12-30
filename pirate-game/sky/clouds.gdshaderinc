// Clouds, for the sky and for the sea to reflect. weather.gd fills in the values.

uniform sampler2D cloud_map : filter_linear_mipmap, repeat_enable;
uniform vec2 cloud_drift = vec2(0.0);
uniform float cloud_cover = 0.4; // 0 is a clear sky, 1 is overcast
uniform vec3 cloud_light = vec3(2.0); // the side facing the sun
uniform vec3 cloud_shade = vec3(0.7); // the side facing away
uniform vec3 light_way = vec3(0.3, 0.8, 0.5); // towards the sun or the moon

const float CLOUD_SCALE = 0.115;

// How thick the cloud is at a spot, for a height from 0 at the bottom to 1 at the top.
float cloud_at(vec2 spot, float height) {
	vec4 map = textureLod(cloud_map, spot, 0.0);
	float frayed = textureLod(cloud_map, spot * 3.7 + 0.3, 0.0).g;
	float edge = mix(0.86, 0.2, cloud_cover);
	return map.r - edge - height * height * 0.24 - (1.0 - frayed) * 0.13 * (0.4 + height);
}

// Looks up through the clouds. Returns their colour, and how much they hide in alpha.
vec4 clouds_towards(vec3 look, int steps) {
	if (look.y < 0.015) {
		return vec4(0.0);
	}
	vec2 way = look.xz / (look.y + 0.09) * CLOUD_SCALE;
	vec2 to_light = light_way.xz / max(length(light_way.xz) + 0.3, 0.01) * 0.018;
	vec3 color = vec3(0.0);
	float seen = 1.0; // how much gets through to here
	for (int i = 0; i < steps; i++) {
		float height = (float(i) + 0.5) / float(steps);
		vec2 spot = way * (1.0 + height * 0.17) + cloud_drift;
		float thick = cloud_at(spot, height);
		if (thick > 0.0) {
			float solid = 1.0 - exp(-thick * 60.0 / float(steps));
			float towards_light = cloud_at(spot + to_light, height + 0.1 * light_way.y);
			float lit = exp(-max(towards_light, 0.0) * 5.5) * (0.35 + 0.65 * height);
			color += seen * solid * mix(cloud_shade, cloud_light, clamp(lit * 1.25, 0.0, 1.0));
			seen *= 1.0 - solid;
		}
		if (seen < 0.03) {
			break;
		}
	}
	float near = smoothstep(0.015, 0.2, look.y);
	float hidden = 1.0 - seen;
	return vec4(color / max(hidden, 0.001), hidden * near);
}
