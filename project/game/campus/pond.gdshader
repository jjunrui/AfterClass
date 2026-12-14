shader_type spatial;
uniform sampler2D ripples : filter_linear_mipmap, repeat_enable;

void fragment() {
	vec2 p = UV * vec2(26.,15.);
	float a = texture(ripples,p*.39+TIME*vec2(.035,-.027)).r;
	float b = texture(ripples,p*.66+TIME*vec2(-.026,.038)).r;
	vec2 slope = (vec2(a,b)-.5)*.30;
	NORMAL = normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(slope.x,0.,slope.y));
	float fresnel = pow(1.-max(0.,dot(NORMAL,VIEW)),3.);
	ALBEDO = mix(vec3(.018,.182,.152),vec3(.275,.56,.61),.18*a+.62*fresnel);
	ROUGHNESS = .14;
	SPECULAR = .76;
}
