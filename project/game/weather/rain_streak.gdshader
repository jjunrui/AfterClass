shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform sampler2D cover : filter_linear, repeat_enable;
uniform float sunlit = 1.0;
varying float visibility;
varying float along;

void vertex() {
	along = VERTEX.y/.29 + .5;
	vec3 p = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	float roof = textureLod(cover,p.xz/float(textureSize(cover,0).x),0.).r;
	float d = length(CAMERA_POSITION_WORLD-p);
	visibility = smoothstep(.06,.36,p.y-roof) * smoothstep(.6,2.2,d)
		* (1.-smoothstep(8.,12.,d));
	// Match the lateral velocity of the falling drops.
	float phase = fract(sin(dot(MODEL_MATRIX[3].xz - MODEL_MATRIX[3].y*vec2(-.15,-.065),vec2(.71,.33)))*4.);
	VERTEX.y *= mix(.65,1.,phase);
	VERTEX.xz -= VERTEX.y * vec2(.15,.065);
}
void fragment() {
	ALBEDO = mix(vec3(.095,.14,.22),vec3(.57,.69,.81),sunlit);
	float ends = smoothstep(.0,.18,along)*(1.0-smoothstep(.28,1.0,along));
	ALPHA = visibility*.46*ends;
}
