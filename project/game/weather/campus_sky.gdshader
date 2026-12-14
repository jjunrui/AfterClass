shader_type sky;
render_mode use_half_res_pass;

uniform vec4 zenith_tint : source_color = vec4(0.41, 0.53, 0.62, 1.0);
uniform vec4 horizon_tint : source_color = vec4(0.66, 0.68, 0.66, 1.0);
uniform vec4 low_tint : source_color = vec4(0.35, 0.37, 0.34, 1.0);
uniform vec4 cloud_tint : source_color = vec4(0.75, 0.76, 0.73, 1.0);
uniform vec4 sun_tint : source_color = vec4(1.0, 0.94, 0.83, 1.0);
uniform vec3 sun_vector = vec3(-0.66, 0.52, 0.54);
uniform vec3 moon_vector = vec3(0.66, 0.63, -0.41);
uniform float sun_strength = 0.56;
uniform float twilight = 0.0;
uniform float darkness = 0.0;
uniform float cloud_cover = 0.20;
uniform float storm = 0.0;
uniform vec2 cloud_offset = vec2(0.0);
uniform vec3 strike_direction = vec3(0.0, 0.0, -1.0);
uniform float strike_seed = 0.0;
uniform float lightning = 0.0;

float hash12(vec2 point) {
    vec3 h = fract(vec3(point.xyx) * 0.1031);
    h += dot(h, h.yzx + 33.33);
    return fract((h.x + h.y) * h.z);
}

float noise2(vec2 point) {
    vec2 cell = floor(point);
    vec2 u = fract(point);
    u = u * u * (3.0 - 2.0 * u);
    return mix(mix(hash12(cell), hash12(cell + vec2(1, 0)), u.x),
        mix(hash12(cell + vec2(0, 1)), hash12(cell + vec2(1, 1)), u.x), u.y);
}

float cloud_noise(vec2 point) {
    const mat2 skew = mat2(vec2(1.38, 1.27), vec2(-1.27, 1.38));
    float value = 0.54 * noise2(point);
    point = skew * point + vec2(3.13, 9.5);
    value += 0.26 * noise2(point);
    point = skew * point + vec2(7.1, 6.4);
    value += 0.13 * noise2(point);
    value += 0.07 * noise2(skew * point);
    return value;
}

vec4 cloud_layer(vec3 view_dir, float near_sun) {
    float altitude = max(view_dir.y, 0.0);
    if (altitude <= 0.006) {
        return vec4(0.0);
    }
    vec2 uv = view_dir.xz / (altitude + 0.16) * 2.2 + cloud_offset;
    float density = cloud_noise(uv);
    density += 0.065 * (noise2(uv * 15.0) - 0.5);
    float cutoff = mix(0.73, 0.30, cloud_cover);
    float opacity = smoothstep(cutoff - 0.035, cutoff + 0.09, density);
    float sun_edge = clamp(0.46 + (density - cloud_noise(uv + sun_vector.xz * 0.19)) * 4.3, 0.0, 1.0);
    float shade = mix(0.58 + 0.78 * sun_edge, 0.55 + 0.36 * sun_edge, storm);
    vec3 tint = cloud_tint.rgb * shade;
    tint *= mix(vec3(0.76, 0.85, 1.0), vec3(1.0), sun_edge);
    float rim = (1.0 - smoothstep(0.0, 0.12, abs(density - cutoff))) * sun_edge;
    tint += sun_tint.rgb * rim * sun_strength * (0.18 + pow(near_sun, 6.0));
    tint = mix(tint, tint * vec3(1.20, 0.76, 0.55)
        + vec3(0.17, 0.06, 0.025), twilight * (0.38 + 0.50 * near_sun));
    opacity *= smoothstep(0.006, mix(0.16, 0.052, storm), altitude);
    return vec4(tint, opacity);
}

float lightning_branch(float x, float height, float seed, float width) {
    float segment = floor(height);
    float start = hash12(vec2(segment, seed)) - 0.5;
    float end = hash12(vec2(segment + 1.0, seed)) - 0.5;
    float center = mix(start, end, fract(height)) * 0.039;
    return 1.0 - smoothstep(width, width * 2.9, abs(x - center));
}

vec3 background(vec3 view_dir, vec2 sky_coords, vec4 clouds, bool radiance_pass) {
    float altitude = max(view_dir.y, 0.0);
    float alignment = dot(view_dir, sun_vector);
    float near_sun = max(alignment, 0.0);
    vec3 color = mix(horizon_tint.rgb, zenith_tint.rgb, pow(altitude, 0.45));
    color = mix(color, low_tint.rgb, smoothstep(0.0, 0.33, -view_dir.y));
    float horizon_glow = exp(-max(altitude, 0.0) * 6.4) * twilight;
    vec3 warm_horizon = mix(vec3(0.41, 0.081, 0.029), vec3(0.25, 0.095, 0.074),
        smoothstep(-0.1, 0.1, sun_vector.x));
    color += horizon_glow * (warm_horizon + sun_tint.rgb * 0.54 * pow(near_sun, 3.2));
    float aureole = (0.16 * pow(near_sun, 32.0) + 0.24 * pow(near_sun, 380.0)) * sun_strength;
    float disc = smoothstep(0.999932, 0.999972, near_sun)
        * smoothstep(-0.021, -0.006, view_dir.y);
    color += sun_tint.rgb * (aureole + disc * 7.0 * sun_strength);

    float cloud = clouds.a;
    color = color * (1.0 - cloud) + clouds.rgb;

    if (!radiance_pass && darkness > 0.001 && altitude > 0.008) {
        vec2 star_uv = sky_coords * vec2(491.0, 249.0);
        vec2 cell = floor(star_uv);
        float seed = hash12(cell);
        vec2 center = vec2(hash12(cell + 29.1), hash12(cell + 7.7)) * 0.50 + 0.25;
        float magnitude = smoothstep(0.986, 1.0, seed);
        float apparent_size = mix(0.115, 0.256, magnitude * magnitude);
        float star = step(0.986, seed) * (1.0 - smoothstep(apparent_size * 0.23, apparent_size, length(fract(star_uv) - center)));
        color += mix(vec3(0.46, 0.60, 0.94), vec3(0.92, 0.82, 0.62), hash12(cell + 2.5))
            * star * mix(0.22, 1.05, magnitude)
            * darkness * smoothstep(0.015, 0.24, altitude) * (1.0 - cloud);

        float moon_alignment = dot(view_dir, moon_vector);
        color += vec3(0.08, 0.13, 0.25) * pow(max(moon_alignment, 0.0), 230.0)
            * darkness * smoothstep(0.0, 0.12, moon_vector.y) * (1.0 - cloud);
        if (moon_alignment > 0.99991) {
            vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), moon_vector));
            vec3 up = cross(moon_vector, right);
            vec2 disc_uv = vec2(dot(view_dir, right), dot(view_dir, up)) / 0.010;
            float radius = length(disc_uv);
            vec3 normal = right * disc_uv.x + up * disc_uv.y
                - moon_vector * sqrt(max(0.0, 1.0 - dot(disc_uv, disc_uv)));
            float lit = smoothstep(-0.055, 0.20, dot(normal, sun_vector));
            float texture_detail = mix(0.62, 1.04, noise2(disc_uv * 5.5 + 5.0));
            vec3 lunar_surface = vec3(0.68, 0.79, 1.0) * (0.09 + lit * texture_detail * 2.8);
            color = mix(color, lunar_surface, (1.0 - smoothstep(0.83, 1.04, radius))
                * (1.0 - cloud) * darkness * smoothstep(0.0, 0.04, moon_vector.y));
        }
    }

    if (!radiance_pass && lightning > 0.0) {
        float bearing = max(dot(view_dir, strike_direction), 0.0);
        float glow = pow(bearing, 8.0) * smoothstep(-0.02, 0.29, view_dir.y);
        color += vec3(0.47, 0.58, 0.80) * lightning * glow;
        if (bearing > 0.91 && view_dir.y > 0.026 && view_dir.y < 0.34) {
            vec3 side = cross(vec3(0.0, 1.0, 0.0), strike_direction);
            float height = max(0.0, (0.34 - view_dir.y) * 32.0);
            float x = dot(view_dir, side) - 0.004 * height;
            float bolt = lightning_branch(x, height, strike_seed, 0.0012);
            float fork = lightning_branch(x + (height - 2.8) * 0.019, height, strike_seed, 0.0007)
                * smoothstep(2.8, 3.1, height) * (1.0 - smoothstep(6.6, 8.5, height));
            float fade = smoothstep(0.026, 0.10, view_dir.y) * (1.0 - smoothstep(0.24, 0.34, view_dir.y));
            color += vec3(0.66, 0.83, 1.0) * (bolt + fork * 0.56) * lightning * fade * 4.2;
        }
    }
    return max(color, vec3(0.00018));
}

void sky() {
    vec3 view_dir = normalize(EYEDIR);
    if (AT_HALF_RES_PASS) {
        vec4 cloud = cloud_layer(view_dir, max(dot(view_dir, sun_vector), 0.0));
        COLOR = cloud.rgb * cloud.a;
        ALPHA = cloud.a;
    } else {
        COLOR = background(view_dir, SKY_COORDS, HALF_RES_COLOR, AT_CUBEMAP_PASS);
    }
}
