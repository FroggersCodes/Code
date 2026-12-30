shader_type spatial;
render_mode cull_disabled;
// Paints wood and sailcloth. The mesh's vertex colours are the paint, UV.x is metres
// across the planks, and this adds a gap line and a slight tint to each plank.

uniform float plank_width = 0.3;
uniform float gap_strength = 0.35;

void vertex() {
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = pow(COLOR.rgb, vec3(2.2));
	}
}

void fragment() {
	float plank = UV.x / plank_width;
	float tint = 0.93 + 0.14 * fract(sin(floor(plank) * 91.7) * 437.3);
	float blur = fwidth(plank);
	float to_edge = 0.5 - abs(fract(plank) - 0.5);
	float gap = (1.0 - smoothstep(0.03, 0.05 + blur, to_edge)) * (1.0 - smoothstep(0.25, 0.8, blur));
	ALBEDO = COLOR.rgb * mix(tint, 1.0, smoothstep(0.25, 0.8, blur)) * (1.0 - gap * gap_strength);
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
}
