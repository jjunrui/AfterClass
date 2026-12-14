shader_type spatial;
render_mode unshaded, depth_draw_always;

uniform sampler2D scene : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D waves : filter_linear_mipmap, repeat_enable;
uniform vec3 sun;
uniform vec4 ferry_pose;
uniform vec3 moon;
uniform float day = 1.0;
uniform float dusk = 0.0;
uniform float rain = 0.0;
varying vec3 pos;

void vertex() {
	pos = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
}

void fragment() {
	vec2 p = pos.xz;
	vec2 drift = vec2(TIME * .023, TIME * .014);
	float a = texture(waves, p * vec2(.028,.098) + drift).r;
	float b = texture(waves, p * vec2(.054,.16) - drift.yx).r;
	float chop = texture(waves, p * vec2(.17,.32) + drift * 1.55).r;
	vec2 slope = (vec2(a,b) - .5 + (chop - .5) * .47) * (.44 + .44 * rain);
	vec3 n = normalize(vec3(slope.x,1.,slope.y));
	vec3 v = normalize(CAMERA_POSITION_WORLD - pos);
	vec3 r = reflect(-v,n);
	float grazing = pow(1. - clamp(dot(n,v),0.,1.), 4.);
	vec3 sky = mix(vec3(.008,.017,.043), vec3(.35,.62,.88), day);
	sky = mix(sky,vec3(1.,.38,.135), dusk * (.28 + .66 * pow(max(dot(r,sun),0.), 5.)));
	vec3 water = mix(vec3(.002,.012,.025),vec3(.009,.23,.24),day);
	water *= .69 + .38 * a + .32 * b;
	vec2 uv = clamp(SCREEN_UV + slope * vec2(.105,.24),vec2(.001),vec2(.999));
	float z = texture(depth, uv).r;
	vec4 local = INV_PROJECTION_MATRIX * vec4(uv * 2. - 1., z, 1.);
	vec3 world = (INV_VIEW_MATRIX * vec4(local.xyz / local.w,1.)).xyz;
	float skyline = step(world.y, -1.16) * step(.00001,z) * smoothstep(190.,245.,world.z);
	vec3 reflection = mix(sky, texture(scene, uv).rgb, skyline);
	vec3 tint = mix(water, reflection, .15 + .63 * grazing);
	if (p.x > 30.0 && p.x < 90.0 && p.y > 159.0 && p.y < 183.0) {
		// Read only reflected geometry inside the sailing basin.
		vec2 sample_uv = clamp(SCREEN_UV+slope*vec2(.046,.13),vec2(.001),vec2(.999));
		float depth_boat = texture(depth,sample_uv).r;
		vec4 view_pos = INV_PROJECTION_MATRIX * vec4(sample_uv*2.0-1.0,depth_boat,1.);
		vec3 hit = (INV_VIEW_MATRIX*vec4(view_pos.xyz/view_pos.w,1.)).xyz;
		if (hit.y < -1.16 && hit.y > -8.2 && abs(hit.z - 171.) < 2.2 && abs(hit.x - 60.) < 21.3) {
			tint = mix(tint,texture(scene,sample_uv).rgb,.23+.35*grazing);
		}
		float index = clamp(round((p.x-42.)/12.),0.,3.);
		float yaw = .28*sin(index*2.17+.37);
		vec2 axis = vec2(cos(yaw),-sin(yaw));
		vec2 d = p-vec2(42.+index*12.,171.);
		float dist = length(vec2(dot(d,axis)*.32,dot(d,vec2(-axis.y,axis.x))));
		tint *= 1.0-.53*(1.0-smoothstep(.47,1.52,dist));
		float wash = abs(dist-.91 + (a-b)*.46);
		tint += vec3(.32,.62,.54)*(1.-smoothstep(.01,.14,wash))*chop*day;
	}
	float glint = max(dot(r,sun),0.);
	tint += vec3(1.,.71,.38) * (pow(glint,510.) * 4.2 + pow(glint,48.) * .34)
		* smoothstep(-.015,.12,sun.y) * (1. - rain);
	tint += vec3(.22,.41,.76) * pow(max(dot(r,moon),0.),360.) * (1. - day) * (1. - rain);
	float foam = 1. - smoothstep(.12,.9,abs(p.y - 160.) + .55 * (a+b-.9));
	vec2 offset = p - ferry_pose.xy;
	vec2 ahead = ferry_pose.zw;
	float behind = -dot(ahead, offset);
	float lateral = abs(dot(vec2(-ahead.y, ahead.x), offset));
	float wake = 1. - smoothstep(.2, 1.35, abs(lateral - (2. + behind * .22) + (a - b) * 1.5));
	wake *= smoothstep(-6., 3., behind) * (1. - smoothstep(6., 33., behind));
	tint += vec3(.62,.84,.88) * (foam + wake) * (.05 + day) * chop;
	ALBEDO = mix(tint, sky * .62, rain * .47);
}
