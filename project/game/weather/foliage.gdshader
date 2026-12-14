shader_type spatial;

uniform sampler2D leaf_clusters : filter_linear_mipmap, repeat_enable;
varying vec3 pos;
varying float crown_height;

void vertex() {
	pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	crown_height = VERTEX.y * 0.5 + 0.5;
	float lobes = sin(5.7*pos.x + pos.z*3.2) * sin(6.1*pos.y - pos.z*4.5);
	VERTEX *= 1.04 + lobes*.095;
	// Move the tips most, keeping the lower crown anchored to the branches.
	float breeze = sin(TIME * 1.45 + pos.x * 0.72 + pos.z * 0.51);
	VERTEX.x += (0.023 * breeze + 0.009 * sin(TIME * 2.7 + pos.y * 3.0)) * crown_height;
}

void fragment() {
	vec2 uv = pos.xz + pos.y * vec2(0.57, -0.73);
	float clusters = texture(leaf_clusters, uv * 0.23).r;
	float tips = texture(leaf_clusters, uv * 0.94).r;
	float light = mix(0.58, 1.23, crown_height) * (0.51 + 0.66 * clusters + 0.32 * tips);
	ALBEDO = COLOR.rgb * light * mix(vec3(0.80, 0.94, 1.0), vec3(1.12, 1.03, 0.79), crown_height);
	vec2 patch_uv = uv * 3.7;
	float flecks = texture(leaf_clusters, patch_uv).r;
	float edges = smoothstep(.38,.59,flecks*.65 + tips*.35);
	ALBEDO *= mix(vec3(.68,.78,.62),vec3(1.43,1.39,1.08),edges);
	vec3 perturb = vec3(tips-.5, flecks-.5, clusters-.5);
	NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX)*perturb*.84);
	ROUGHNESS = 0.89;
	float detail = 1.-smoothstep(12.,38.,length(VERTEX));
	if (detail > .001) {
		vec2 warped = uv*vec2(6.,9.)+vec2(tips,flecks)*.35;
		float leaf = texture(leaf_clusters,warped).r;
		float veins = smoothstep(.34,.66,leaf);
		ALBEDO *= mix(vec3(1.),mix(vec3(.64,.69,.56),vec3(1.38,1.24,.94),veins),detail);
		NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX)*vec3(leaf-.5,veins-.5,.5-leaf)*detail*.43);
	}
	SPECULAR = 0.16;
	BACKLIGHT = ALBEDO * 0.24;
}
