shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform vec3 points[23];
uniform vec3 across[23];
uniform vec3 outside[23];
void vertex() {
	int i=clamp(int(round(VERTEX.z)),0,22);
	VERTEX=points[i]+across[i]*VERTEX.x+outside[i]*VERTEX.y;
	NORMAL=normalize(across[i]*NORMAL.x+outside[i]*NORMAL.y);
}
void fragment() {
	vec2 weave=UV*vec2(26.,342.);
	vec2 grain=cos(weave*6.283185)*(1.-smoothstep(vec2(.16),vec2(.52),fwidth(weave)));
	float hem=smoothstep(.38,.42,abs(UV.x-.5));
	ALBEDO=vec3(.071,.061,.041)*(1.+hem*.36+.09*grain.x+.071*grain.y);
	ROUGHNESS=.86+.06*grain.y;
}
