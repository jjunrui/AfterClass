shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, world_vertex_coords;

uniform float sea_level;
uniform float daylight = 1.0;

void vertex() {
	// Fold only the portion of the hull that is above the waterline.
	VERTEX.y = min(2.0*sea_level - VERTEX.y,sea_level-.018);
}

void fragment() {
	ALBEDO = COLOR.rgb * (.018 + .7 * daylight);
}
