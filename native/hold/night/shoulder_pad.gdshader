shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform float load_amount;
void fragment(){
	vec2 phase=UV*vec2(115.,97.);
	float visible=1.-smoothstep(.17,.6,length(fwidth(phase)));
	float rib=sin(phase.x*6.28318)*sin(phase.y*6.28318)*visible;
	vec3 facet=normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
	if(dot(facet,NORMAL)<0.)facet=-facet;
	NORMAL=normalize(mix(NORMAL,facet,.74));
	ALBEDO=COLOR.rgb*(1.+.115*rib-.065*load_amount);
	ROUGHNESS=.86-.094*load_amount+.052*rib;
}
