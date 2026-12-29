shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform int type_id=0;
uniform float sole_water=0.;
uniform float bars[12];
varying float wet_bar;
varying vec3 local;
varying vec3 world_n;
varying vec3 dye;
void vertex(){
	mat3 m=mat3(MODEL_MATRIX);
	vec3 s=vec3(length(m[0]),length(m[1]),length(m[2]));
	local=VERTEX*s;
	world_n=normalize(m*(NORMAL/max(s*s,vec3(1.e-10))));
	dye=COLOR.rgb;
	wet_bar=0.;
	if (sole_water>0.) { wet_bar=bars[clamp(INSTANCE_ID,0,11)]; }
}
float hash(vec2 p){
	vec3 u=fract(p.xyx*vec3(.1031,.103,.0973));
	u+=dot(u,u.yzx+33.33);
	return fract((u.x+u.y)*u.z);
}
void fragment(){
	vec2 t=vec2(local.x+.66*local.z,local.y+.54*local.z);
	float aa=1.-smoothstep(.00018,.0014,length(fwidth(t)));
	float weave=sin(t.x*6801.)*cos(t.y*5620.)*aa;
	float dotting=(hash(floor(t*3101.))-.5)*aa;
	ALBEDO=dye*(.955+dotting*.15+.106*weave);
	NORMAL=normalize(mat3(VIEW_MATRIX)*world_n);
	ROUGHNESS=.74+weave*.122;
	if(sole_water>0.){
		float film=wet_bar*(1.-smoothstep(-.003,.006,local.y));
		ALBEDO*=1.-.32*film;
		ROUGHNESS=mix(ROUGHNESS,.145,film);
		CLEARCOAT=.67*film;
		CLEARCOAT_ROUGHNESS=.117;
	}else if(type_id==3){
		METALLIC=.64;
		ROUGHNESS=.357+.134*dotting;
	}else if(type_id==8){
		ROUGHNESS=.096;
		METALLIC=.39;
		CLEARCOAT=.91;
		CLEARCOAT_ROUGHNESS=.078;
	}else if(type_id==6){
		ROUGHNESS=.86;
		RIM=.128;
		RIM_TINT=.64;
	}
}
