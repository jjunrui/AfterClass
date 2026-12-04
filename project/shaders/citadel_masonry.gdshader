shader_type spatial;

uniform vec4 stone_color : source_color = vec4(0.22, 0.24, 0.27, 1.0);
uniform vec2 course_size = vec2(1.75, 0.64);

varying vec3 world_position;
varying vec3 world_normal;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = MODEL_NORMAL_MATRIX * NORMAL;
}

float variation(vec2 cell) {
	vec3 v = fract(vec3(cell.xyx) * 0.1031);
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

float grain_at(vec2 point) {
	vec2 cell = floor(point);
	vec2 blend = smoothstep(vec2(0.0), vec2(1.0), fract(point));
	return mix(
		mix(variation(cell), variation(cell + vec2(1.0, 0.0)), blend.x),
		mix(variation(cell + vec2(0.0, 1.0)), variation(cell + vec2(1.0)), blend.x),
		blend.y
	);
}

void fragment() {
	vec3 normal = abs(normalize(world_normal));
	vec2 face = world_position.xy;
	if (normal.y >= max(normal.x, normal.z)) {
		face = world_position.xz;
	} else if (normal.x > normal.z) {
		face = world_position.zy;
	}
	vec2 course = face / course_size;
	course.x += 0.5 * mod(floor(course.y), 2.0);
	vec2 cell = floor(course);
	vec2 local = fract(course);
	vec2 edge = min(local, 1.0 - local) * course_size;
	float seam = min(edge.x, edge.y);
	float footprint = max(length(dFdx(face)), length(dFdy(face)));
	float brick_detail = 1.0 - smoothstep(course_size.y * 0.13, course_size.y * 0.62, footprint);
	float grain_detail = 1.0 - smoothstep(0.022, 0.083, footprint);
	float grain = (grain_at(face * 12.0) - 0.5) * grain_detail;
	float stone = 0.97 + (variation(cell) - 0.5) * 0.22 * brick_detail + 0.075 * grain;
	float width = max(footprint * 0.62, 0.003);
	float block = smoothstep(0.013 - width, 0.035 + width, seam);
	ALBEDO = stone_color.rgb * mix(0.91, mix(0.61, stone, block), brick_detail);
	ROUGHNESS = mix(0.79, mix(0.95, 0.77, block), brick_detail);
	SPECULAR = 0.24;

	// Relief follows the mortar joints and fades as bricks become subpixel.
	float height = brick_detail * block * (0.007 + grain * 0.002);
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 across_x = cross(dy, NORMAL);
	vec3 across_y = cross(NORMAL, dx);
	float surface_area = dot(dx, across_x);
	vec3 slope = sign(surface_area) * (across_x * dFdx(height) + across_y * dFdy(height));
	NORMAL = normalize(max(abs(surface_area), 0.000001) * NORMAL - slope);
}
