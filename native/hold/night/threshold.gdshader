shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;

uniform float clock_seconds;
uniform vec4 strike0;
uniform vec4 strike1;
uniform vec4 strike2;
uniform vec4 strike3;

float wave(vec2 p, vec4 strike) {
	float age = clock_seconds-strike.z;
	float r = length(p-strike.xy);
	float phase = r-.68*age;
	float envelope = (1.-smoothstep(.26,.86,age))*exp(-235.*phase*phase);
	return strike.w*envelope*cos(phase*93.);
}

void vertex() {
	vec2 p = VERTEX.xz;
	float height = wave(p,strike0)+wave(p,strike1)+wave(p,strike2)+wave(p,strike3);
	VERTEX.y += .00064*clamp(height,-1.,1.);
}

void fragment() {
	vec2 p = UV - vec2(.5);
	float edge = max(abs(p.x), abs(p.y));
	float meniscus = .013*sin(43.*p.x+8.*p.y)+.011*cos(52.*p.y-2.*p.x);
	float film = 1.-smoothstep(.42,.497,edge+meniscus);
	ALBEDO = vec3(.032,.046,.047);
	ROUGHNESS = .29-.185*film;
	SPECULAR = .57;
	vec3 slope = normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
	NORMAL = dot(slope,NORMAL)<0. ? -slope : slope;
	ALPHA = .53*film;
}
