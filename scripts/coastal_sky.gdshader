shader_type sky;

// Lightweight, world-oriented sky: two soft cloud layers, a moving sun,
// moon and sparse stars. No texture downloads, volumetric effects or HDR
// rendering dependencies; designed for the mobile GL compatibility renderer.
uniform vec4 top_color : source_color = vec4(0.25, 0.5, 0.75, 1.0);
uniform vec4 horizon_color : source_color = vec4(0.7, 0.82, 0.9, 1.0);
uniform vec4 ground_color : source_color = vec4(0.35, 0.40, 0.45, 1.0);
uniform vec4 cloud_color : source_color = vec4(0.93, 0.95, 1.0, 1.0);
uniform vec4 glow_color : source_color = vec4(1.0, 0.75, 0.48, 1.0);
uniform vec3 sun_direction = vec3(0.8, 0.5, 0.0);
uniform vec3 moon_direction = vec3(-0.4, 0.5, 0.7);
uniform float sun_strength = 1.0;
uniform float night_strength = 0.0;
uniform float cloud_offset = 0.0;

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float smooth_noise(vec2 p) {
	vec2 ip = floor(p);
	vec2 fp = fract(p);
	fp = fp * fp * (3.0 - 2.0 * fp);
	return mix(mix(hash2(ip), hash2(ip + vec2(1.0,0.0)), fp.x),
		mix(hash2(ip + vec2(0.0,1.0)), hash2(ip + vec2(1.0,1.0)), fp.x), fp.y);
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float elevation = clamp(d.y,0.0,1.0);
	float grad = pow(elevation,0.53);
	vec3 base = mix(horizon_color.rgb,top_color.rgb,grad);
	if (d.y < 0.0) {
		base = mix(horizon_color.rgb,ground_color.rgb,smoothstep(0.0,0.32,-d.y));
	}
	float sun_dot = max(dot(d, normalize(sun_direction)),0.0);
	float above_horizon = smoothstep(-0.06,0.025,sun_direction.y);
	// Broad warm glow at sunset; a tighter white solar disc in daytime.
	float halo = pow(sun_dot, 18.0) * above_horizon * sun_strength;
	float aureole = pow(sun_dot, 160.0) * above_horizon * sun_strength;
	float disc = smoothstep(0.99925,0.99985,sun_dot) * above_horizon * sun_strength;
	base += glow_color.rgb*(halo*0.24 + aureole*0.36 + disc*2.5);
	// Low-cost two-scale cloud deck. World position of sky never depends on
	// the camera, so clouds stay put as the player drives through the city.
	if (d.y > 0.02) {
		vec2 q = d.xz/(d.y+0.23)*2.15 + vec2(cloud_offset,cloud_offset*0.34);
		float n = smooth_noise(q)*0.67 + smooth_noise(q*2.25+vec2(14.3,-9.0))*0.33;
		float cloud = smoothstep(0.57,0.78,n) * smoothstep(0.04,0.24,d.y) * (1.0-night_strength*0.78);
		vec3 lit_cloud = cloud_color.rgb + glow_color.rgb*halo*0.28;
		base = mix(base,lit_cloud,cloud*0.58);
		// Small stable stars, deliberately sparse to keep the night natural.
		if (night_strength > 0.1 && !AT_CUBEMAP_PASS) {
			vec2 uv = vec2(atan(d.z,d.x)/6.2831853+0.5, asin(clamp(d.y,-1.0,1.0))/3.14159265+0.5);
			vec2 cell = uv*vec2(470.0,235.0);
			float seed = hash2(floor(cell));
			vec2 spot = fract(cell) - vec2(0.5);
			float star = (1.0-smoothstep(0.02,0.12,length(spot)))*step(0.992,seed);
			base += vec3(0.75,0.82,1.0)*star*night_strength*smoothstep(0.05,0.34,d.y)*0.72;
		}
	}
	float moon_dot = max(dot(d, normalize(moon_direction)),0.0);
	float moon_visible = smoothstep(0.0,0.07,moon_direction.y)*night_strength;
	base += vec3(0.77,0.85,1.0)*(pow(moon_dot,78.0)*0.08 + smoothstep(0.99935,0.99975,moon_dot)*1.25)*moon_visible;
	COLOR = base;
}
