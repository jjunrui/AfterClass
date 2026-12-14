shader_type spatial;
render_mode cull_disabled;
uniform sampler2D field : filter_linear_mipmap, repeat_enable;
varying vec3 site;
varying float grade;

void vertex() {
	site = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	grade = abs((MODEL_NORMAL_MATRIX*NORMAL).y);
}

void fragment() {
	vec2 uv = site.xz + vec2(.57,-.76)*site.y;
	float patches = texture(field,uv*.025).r;
	float plants = texture(field,uv*.14).r;
	float cracks = texture(field,vec2(site.x+site.z,site.y*3.)*.062).r;
	float cliff = 1.-smoothstep(.34,.75,grade + .28*(patches-.5));
	float beach = 1.-smoothstep(2.5,7.,site.y+patches*3.);
	vec3 shale = mix(vec3(.046,.05,.049),vec3(.32,.275,.22),cracks);
	vec3 trees = COLOR.rgb*(.52 + .77*patches + .56*plants);
	ALBEDO = mix(trees,shale,max(cliff,beach));
	ROUGHNESS = .93;
	SPECULAR = .12;
}
