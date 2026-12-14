shader_type spatial;

uniform float daylight = 1.0;
uniform float dusk = 0.0;
varying float sections;
varying float seed;

void vertex() {
	// Object-local coordinates keep the glazing attached to its own facade.
	float width = length(MODEL_MATRIX[abs(NORMAL.x) > .5 ? 2 : 0].xyz);
	sections = max(1.0,round(width / 1.65));
	seed = dot(MODEL_MATRIX[3].xyz,vec3(.73,9.31,1.13));
}

float noise1(float x) {
	float v = fract(x * .1031);
	v *= v + 33.33;
	return fract(v * (v + v));
}

void fragment() {
	float x = UV.x * sections;
	float id = seed + floor(x);
	float choice = noise1(id);
	float cover = noise1(id+15.8);
	vec2 edge = abs(vec2(fract(x), UV.y) - .5);
	vec2 aa = max(fwidth(vec2(x,UV.y)),vec2(.002));
	vec2 mask = 1.0-smoothstep(vec2(.473,.474)-aa,vec2(.473,.474)+aa,edge);
	float glass = mask.x*mask.y;
	float curtain = smoothstep(.33-.21*cover,.36-.21*cover,edge.x);
	float blind = 1.0-smoothstep(.04+.34*cover,.065+.34*cover,UV.y);
	float lit = smoothstep(.27,.34,choice);
	vec3 tint = mix(vec3(.055,.138,.17),vec3(.19,.33,.43),1.0-UV.y);
	vec3 warm = mix(vec3(1,.5,.19),vec3(.92,.78,.52),cover);
	vec3 room = mix(vec3(.032,.055,.063),tint,glass);
	ALBEDO = room * (1.0 - .34*curtain + .31*blind);
	EMISSION = glass * (warm * (.026+lit*.83) * (1.0-daylight) *
		(1.0-.63*curtain-.26*blind) + vec3(.26,.12,.035)*dusk*(1.0-UV.y));
	vec3 reflection = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
	float fresnel = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),4.);
	float horizon = smoothstep(-.13,.23,reflection.y);
	vec3 sky = mix(vec3(.085,.115,.106),vec3(.32,.54,.77),horizon);
	sky = mix(sky,vec3(.95,.52,.25),dusk*(1.-abs(reflection.y)));
	EMISSION += sky*glass*daylight*(.12+.55*fresnel);
	ROUGHNESS = mix(.56,.145+.061*cover,glass);
	SPECULAR = .56;
}
