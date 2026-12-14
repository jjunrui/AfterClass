shader_type spatial;

// World-space mapping keeps adjacent path sections and imported track strips aligned.
uniform vec4 tint : source_color;
uniform sampler2D diffuse_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D moisture_map : filter_linear_mipmap, repeat_enable;
uniform float frequency = 0.72;
uniform float absorbency = 0.0;
uniform float wetness = 0.0;
uniform float rain_rate = 0.0;
uniform bool courtyard = false;
varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = MODEL_NORMAL_MATRIX * NORMAL;
}

float ring(float radius, float center, float width, float aa) {
	return 1.0 - smoothstep(width - aa, width + aa, abs(radius - center));
}

void fragment() {
	vec2 p = world_pos.xz;
	vec2 uv = p * frequency;
	vec3 color = texture(diffuse_map, uv).rgb * tint.rgb;
	vec2 relief = texture(relief_map, uv).rg * 2.0 - 1.0;
	float basin = texture(moisture_map, p * 0.061).r;
	float grain = texture(moisture_map, p * 0.29).r;
	float low = 0.72 * basin + 0.28 * grain;
	float water = smoothstep(0.43, 0.51, low + (wetness - 1.0) * 0.30)
		* smoothstep(0.4, 0.9, wetness) * (1.0 - absorbency);
	float top = smoothstep(0.6, 0.98, world_normal.y);
	float near_detail = top*(1.-smoothstep(5.,21.,length(VERTEX)));
	if (near_detail > .001) {
		vec2 grit = texture(moisture_map,p*3.73).rg;
		float stains = smoothstep(.57,.76,grain*.45+grit.r*.55);
		color *= mix(vec3(1.),mix(vec3(.77,.74,.65),vec3(.66,.8,.56),absorbency),near_detail*stains);
		relief += (grit-.5)*.21*near_detail;
	}
	water *= top;
	if (courtyard) {
		// Two inset stone bands, without overlapping geometry.
		vec2 edge = vec2(15.1, 10.925) - abs(p - vec2(-9.0, -49.5));
		float d = min(edge.x, edge.y);
		float aa = max(fwidth(d), 0.002);
		float band = 1.0 - smoothstep(0.21 - aa, 0.21 + aa, abs(d - 1.35));
		float trim = 1.0 - smoothstep(0.045 - aa, 0.045 + aa, abs(d - 1.72));
		color *= mix(vec3(1.0), vec3(0.32, 0.43, 0.46), band);
		color *= 1.0 + trim * 0.55;

		// A stone compass rose set flush with the central paving.
		vec2 q = p - vec2(-9.0, -49.5);
		float radius = length(q);
		float pixel = max(fwidth(radius), 0.002);
		vec2 axis = abs(q);
		vec2 diagonal = abs(vec2(q.x + q.y, q.x - q.y)) * 0.707107;
		float cardinal = max(axis.x, axis.y) + 4.8 * min(axis.x, axis.y);
		float ordinal = max(diagonal.x, diagonal.y) + 4.8 * min(diagonal.x, diagonal.y);
		float shape = min(cardinal - 2.32, ordinal - 1.58);
		float edge_width = max(fwidth(shape), 0.005);
		float star = 1.0 - smoothstep(-edge_width, edge_width, shape);
		float rim = ring(radius, 2.75, 0.19, pixel);
		float brass = max(ring(radius, 2.4, 0.046, pixel), ring(radius, 3.08, 0.052, pixel));
		brass = max(brass, 1.0 - smoothstep(0.32 - pixel, 0.32 + pixel, radius));
		color *= mix(vec3(1.0), vec3(0.22, 0.39, 0.43), max(rim, star));
		color = mix(color, vec3(0.65, 0.39, 0.13), brass);
	}
	vec2 slope = relief * mix(0.66, 0.08, water);
	if (rain_rate > 0.001 && water > 0.015 && length(VERTEX) < 13.0) {
		// Stagger wave fronts and move each impact between cycles.
		vec2 cell = p * 2.15;
		vec2 id = floor(cell);
		float seed = fract(dot(fract(id * vec2(.1031,.11369)),vec2(37.17,53.71)));
		float cycle = TIME * (1.28 + .54 * seed) + seed * 9.0;
		float age = fract(cycle);
		vec2 offset = fract((floor(cycle) + seed * 48.0) * vec2(.618,.414));
		vec2 delta = fract(cell) - mix(vec2(.34),vec2(.66),offset);
		float dist = length(delta);
		float radius = .28 * age;
		float crest = ring(dist,radius,.018,.018);
		float trough = ring(dist,radius - .046,.016,.016);
		float fade = smoothstep(.0,.12,age) * (1.0 - smoothstep(.35,1.0,age));
		slope += delta / max(.025,dist) * (crest - .58 * trough) * .073 * fade
			* rain_rate * water * (1.0 - smoothstep(5.0,13.0,length(VERTEX)));
	}
	NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * vec3(slope.x, 0.0, -slope.y) * top);
	ALBEDO = color * (0.83 + 0.34 * basin) * (1.0 - 0.34 * wetness - 0.35 * water);
	ROUGHNESS = clamp(0.87 + 0.16 * (grain - 0.5) - wetness * 0.33 - water * 0.50, 0.12, 1.0);
	SPECULAR = mix(0.28, 0.54, wetness);
}
