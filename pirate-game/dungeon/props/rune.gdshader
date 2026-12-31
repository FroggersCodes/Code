shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
// Marks that glow in whatever colour you give them.

#include "res://models/film.gdshaderinc"

instance uniform vec4 tint : source_color = vec4(1.0);

void fragment() {
	float pulse = 0.85 + 0.15 * sin(TIME * 2.3 + NODE_POSITION_WORLD.x * 3.0);
	ALBEDO = mix(film(tint.rgb * 2.6 * tint.a * pulse), haze.rgb, hazy(length(VERTEX)));
}
