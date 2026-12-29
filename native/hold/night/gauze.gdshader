shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform float wound_turn = 0.0;
void fragment(){
	if (UV.x > wound_turn) discard;
	float edge = min(UV.y,1.0-UV.y);
	vec2 thread = UV*vec2(405.,64.);
	vec2 aa = 1.-smoothstep(vec2(.13),vec2(.55),fwidth(thread));
	vec2 weave = sin(thread*6.283185)*aa;
	float rib = 1.-smoothstep(.0,.045,edge);
	float speck = fract(sin(dot(floor(thread),vec2(12.98,78.23)))*43758.55);
	float light = .94+.061*weave.x+.065*weave.y+.064*(speck-.5)*aa.y-.17*rib;
	ALBEDO=vec3(.748,.696,.539)*light;
	ROUGHNESS=.92-.095*weave.y;
	RIM=.19;
	RIM_TINT=.72;
}
