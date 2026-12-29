shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha, diffuse_burley, specular_schlick_ggx;
varying vec3 world;
varying float bevel;
uniform bool loose=false;
void vertex(){bevel=1.-abs(NORMAL.z);world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
float hash(vec2 p){vec3 a=fract(p.xyx*.1031);a+=dot(a,a.yzx+33.);return fract((a.x+a.y)*a.z);}
void fragment(){
	vec2 p=world.xy;
	vec2 cell=p*vec2(65.,31.);
	vec2 f=fract(cell)-.24-.52*vec2(hash(floor(cell)),hash(floor(cell)+11.));
	float drop=(1.-smoothstep(.043,.159,length(f*vec2(1,1.6))))*step(.64,hash(floor(cell)+3.9));
	float angle=pow(1.-abs(dot(NORMAL,VIEW)),3.);
	float dust=(1.-smoothstep(4.08,4.33,p.y))*.29;
	float side=smoothstep(.035,.38,bevel)*.53;
	if(loose){drop=0.;dust=.025;}
	float wipe=.05*sin(56.*distance(p,vec2(4.16,4.49))+.36*hash(floor(p*29.)));
	ALBEDO=mix(vec3(.105,.236,.27),vec3(.508,.725,.738),angle+drop*.32+side);
	ALPHA=loose?clamp(.29+.52*angle+side,.25,.93):clamp(.196+.48*angle+dust+drop*.26+side+wipe,.14,.88);
	ROUGHNESS=.064+.17*dust+side*(.13+.17*hash(floor(world.xz*1600.)));
	METALLIC=.18;
	SPECULAR=.65;
	CLEARCOAT=.54;
	CLEARCOAT_ROUGHNESS=.07;
}
