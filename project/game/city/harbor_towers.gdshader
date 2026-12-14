shader_type spatial;
render_mode unshaded, fog_disabled;

uniform float day = 1.0;
uniform float dusk = 0.0;
uniform float rain = 0.0;
uniform vec3 sun;
varying vec3 point;
varying vec3 side;
varying vec4 style;
varying float height;

float hash(vec2 p) {
	vec3 q = fract(p.xyx * vec3(.1031, .1030, .0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void vertex() {
	point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	side = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	style = INSTANCE_CUSTOM;
	height = length(MODEL_MATRIX[1].xyz) * .5;
}

void fragment() {
	// Below the waterline the same facade is mirrored for the bay's reflection pass.
	float y = abs(point.y + 1.15);
	float u = abs(side.x) > .5 ? point.z : point.x;
	vec2 grid = vec2(u / mix(1.45, 3.1, style.r), y / 3.35);
	vec2 aa = max(fwidth(grid), vec2(.008));
	vec2 pane = abs(fract(grid) - .5);
	vec2 mask = 1.0 - smoothstep(vec2(.41,.33) - aa, vec2(.41,.33) + aa, pane);
	float glass = mask.x * mask.y * step(abs(side.y), .5);
	float recess = step(.84,fract(u * .079)) * step(.5, style.r);
	float belt = smoothstep(.92,.99,fract(grid.y * .2)) * step(style.g,.7);
	float warm = style.g;
	float random = hash(floor(grid) + style.b * 93.0);
	float lit = smoothstep(.72, .8, random) * glass;
	float top = smoothstep(height - 1.6, height - .8, y);
	vec3 wall = mix(vec3(.16,.22,.26), vec3(.72,.58,.43), warm);
	vec3 sky = mix(vec3(.06,.14,.19), vec3(.36,.58,.73), y / max(height,1.));
	float sunlit = max(dot(side, sun), 0.);
	vec3 daylight = mix(wall, sky * (.65 + random * .48), glass);
	daylight *= vec3(.41,.51,.65) + sunlit * vec3(.95,.77,.56);
	daylight *= (1. - .45 * recess - .18 * belt) * (.59 + .49 * style.b);
	daylight += dusk * sunlit * vec3(.72,.28,.065) * (.33 + glass);
	vec3 night = wall * vec3(.013,.026,.058);
	night += mix(vec3(.24,.66,1.), vec3(1.,.54,.19), step(.42,warm)) * (lit * 1.85 + top * step(.62,style.b));
	float haze = smoothstep(65., 520., length(VERTEX)) * (.46 + rain * .51);
	vec3 air = mix(vec3(.012,.022,.054), mix(vec3(.51,.69,.83),vec3(.23,.31,.41),rain), day);
	ALBEDO = mix(mix(night, daylight, day), air, haze);
}
