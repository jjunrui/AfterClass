shader_type spatial;
render_mode unshaded, shadows_disabled;

varying vec3 world_point;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float proximity = 1.0 - smoothstep(2.0, 12.0, distance(world_point, CAMERA_POSITION_WORLD));
	float stripe = 1.0 - smoothstep(0.025, 0.095, abs(mod(world_point.y - 0.8, 1.8) - 0.9));
	ALBEDO = vec3(0.42, 0.8, 0.95);
	ALPHA = proximity * (0.045 + 0.32 * stripe);
}
