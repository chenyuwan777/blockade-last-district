shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D pigment : source_color,filter_linear_mipmap_anisotropic;
uniform sampler2D elevation : filter_linear_mipmap_anisotropic;
uniform sampler2D gloss : filter_linear_mipmap_anisotropic;
uniform mat4 throat;
uniform float heat=.1;
uniform float strain=0.;
uniform float blink=0.;
varying vec3 bind_point;
varying vec3 surface;
float hash(vec2 p){
	vec3 t=fract(p.xyx*vec3(.1031,.103,.0973));
	t+=dot(t,t.yzx+33.33);
	return fract((t.x+t.y)*t.z);
}
void vertex(){
	bind_point=VERTEX;
	// The scan ends inside the shirt. Keep its lower edge seated on the torso.
	float lock=1.-smoothstep(1.50,1.583,VERTEX.y);
	VERTEX=mix(VERTEX,(throat*vec4(VERTEX,1.)).xyz,lock);
	NORMAL=normalize(mix(NORMAL,mat3(throat)*NORMAL,lock));
	surface=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	vec2 p=UV*4096.;
	vec3 c=texture(pigment,UV).rgb;
	float oil=texture(gloss,UV).g;
	float h=texture(elevation,UV).r;
	float pixel=length(fwidth(p))*.707;
	vec2 cell=floor(p*.328);
	vec2 pore=fract(p*.328)-vec2(hash(cell),hash(cell+23.74))*.55-.225;
	float dent=exp(-dot(pore,pore)*34.)*(1.-smoothstep(.86,2.7,pixel));
	float face=smoothstep(.011,.06,bind_point.z);
	float scalp=smoothstep(1.738,1.788,bind_point.y)+.75*(1.-face)*smoothstep(1.679,1.761,bind_point.y);
	vec2 mm=vec2(abs(bind_point.x),bind_point.y-1.697)*1000.;
	float eye=face*exp(-dot((mm-vec2(32.,1.))/vec2(20.,12.),(mm-vec2(32.,1.))/vec2(20.,12.)));
	float zone=face*exp(-dot((mm+vec2(0.,23.))/vec2(14.,31.),(mm+vec2(0.,23.))/vec2(14.,31.)));
	float beard=face*(1.-smoothstep(-85.,-57.,mm.y-.24*mm.x));
	float mouth=face*exp(-dot((mm+vec2(0.,67.))/vec2(26.,7.),(mm+vec2(0.,67.))/vec2(26.,7.)));
	float rim=face*exp(-pow(abs(mm.y+4.7-.013*pow(abs(mm.x-32.),2.))/1.24,2.))*(1.-smoothstep(9.,16.,abs(mm.x-32.)))*(1.-blink);
	float ear=smoothstep(.067,.086,abs(bind_point.x))*(1.-smoothstep(.035,.06,abs(bind_point.y-1.668)));
	float thin=clamp(ear+zone*.55,0.,1.);
	c*=vec3(.91,.864,.814);
	c*=1.+vec3(.064,-.022,-.041)*thin*(.55+.45*strain);
	c*=vec3(1.+heat*.044,1.-heat*.093,1.-heat*.09);
	c*=1.-.36*min(1.,scalp)-.089*beard-.092*eye-.066*dent;
	float bump=.00116*(h-.5)-.000047*dent;
	vec3 dx=dFdx(surface);
	vec3 dy=dFdy(surface);
	vec3 n=normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
	vec3 cx=cross(dy,n),cy=cross(n,dx);
	float det=dot(dx,cx);
	vec3 slope=(cx*dFdx(bump)+cy*dFdy(bump))*sign(det)/max(1e-12,abs(det));
	NORMAL=normalize(mat3(VIEW_MATRIX)*(n-slope/max(1.,length(slope)*1.76)));
	ALBEDO=max(c,vec3(.0004));
	ROUGHNESS=clamp(.63-.286*oil+.102*beard-.136*zone-.169*mouth-.073*heat+.073*dent+.042*blink*eye,.255,.85);
	ROUGHNESS=mix(ROUGHNESS,.184,.76*rim);
	SPECULAR=.341+.074*zone+.136*rim;
	SSS_STRENGTH=.136+.153*thin;
	RIM=.053;
	RIM_TINT=.54;
}
