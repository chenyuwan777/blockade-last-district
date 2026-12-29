shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://hold/night/moisture.gdshaderinc"
uniform sampler2D pigment:source_color,filter_linear_mipmap_anisotropic;
uniform sampler2D relief:hint_normal,filter_linear_mipmap_anisotropic;
uniform sampler2D wear:filter_linear_mipmap_anisotropic;
uniform int kind;
uniform float street_time=0.;
varying vec3 wp;
varying vec3 wn;
varying vec3 base;
void vertex(){
	mat3 m=mat3(MODEL_MATRIX);
	vec3 s=vec3(dot(m[0],m[0]),dot(m[1],m[1]),dot(m[2],m[2]));
	wn=normalize(m*(NORMAL/max(s,vec3(.00000001))));
	wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	base=COLOR.rgb;
}
float hash(vec2 p){vec3 v=fract(p.xyx*.1031);v+=dot(v,v.yzx+33.33);return fract((v.x+v.y)*v.z);}
float noise(vec2 p){
	vec2 f=fract(p),q=floor(p);f=f*f*(3.-2.*f);
	return mix(mix(hash(q),hash(q+vec2(1,0)),f.x),mix(hash(q+vec2(0,1)),hash(q+vec2(1,1)),f.x),f.y);
}
// Transform the sample into each splayed chair's local foot pattern.
float chair_foot(vec2 p, vec2 center, float angle){
	vec2 v=p-center;
	vec2 r=vec2(cos(angle),sin(angle));
	vec2 q=vec2(dot(v,vec2(r.x,-r.y)),dot(v,r.yx));
	return length(max(abs(abs(q)-vec2(.17))-.0355,vec2(0.)));
}
void fragment(){
	vec3 n=normalize(wn);
	AO=1.;
	bool top=abs(n.y)>.63;
	vec3 u=abs(n.x)>.72?vec3(0,0,1):vec3(1,0,0);
	vec3 v=normalize(cross(n,u));
	u=cross(v,n);
	vec2 p=top?wp.xz:vec2(dot(wp,u),wp.y);
	vec2 t=p*(kind==4?.228:kind==1?.521:.492);
	float cloud=noise(p*.64)*.54+.29*noise(p*2.4)+.17*noise(p*9.8);
	vec3 ripple=vec3(0.);
	float wet=surface_water(wp,n);
	if (kind==1 && wet>0.) {
		// Keep visible fibres around the advancing edge of the dark stain.
		wet=clamp(wet*(.89+.14*cloud+.16*noise(p*vec2(17.,107.))),0.,1.);
	}
	if(kind==4 || kind==12){
		wet=smoothstep(.451,.607,cloud)*smoothstep(.79,.969,n.y);
		if(abs(wp.x)<5.96 && abs(wp.z)<6.08)wet=0.;
		float shade=abs(wp.x)<1.13?7.75:7.30;
		if(abs(wp.x)<6. && wp.z<shade && wp.z>6.08) wet*=.21;
		vec2 cell=floor(wp.xz*2.7);
		float phase=fract(street_time*1.98+hash(cell));
		vec2 d=fract(wp.xz*2.7)-vec2(.5)+.26*(hash(cell+12.)-.5);
		float radius=length(d)-.38*sqrt(phase);
		float slope=sin(radius*72.)*exp(-390.*radius*radius)*(1.-phase);
		ripple=vec3(d.x,0.,d.y)*slope*.39*wet*(1.-smoothstep(.01,.073,length(fwidth(wp.xz))));
	}
	if(kind==2 && top && wp.y<.2){
		vec2 q=abs(wp.xz-vec2(-.16,7.001));
		wet=1.-smoothstep(.25,.376,max(q.y,q.x*.56)+.071*noise(p*8.));
	}
	vec3 c=texture(pigment,t).rgb;
	vec2 b=texture(relief,t).rg*2.-1.;
	float r=texture(wear,t).r;
	float lightness=kind==1?.24:kind==2?.36:kind==4?.115:.35;
	vec3 albedo=mix(base,c,.26)*clamp(.64+.46*dot(c,vec3(.28,.56,.16))/lightness,.54,1.57);
	if(kind==1 && top){
		float edge=min(6.-abs(wp.x),6.-abs(wp.z));
		albedo*=.81+.19*smoothstep(.02,.31,edge);
	}
	if(kind==1 && top && abs(wp.y-3.249)<.003 && wp.x>2.25 && wp.z>.32 && wp.z<3.9){
		vec2 offset=abs(abs(wp.xz-vec2(3.95,2.46))-vec2(.7,.445))-.0355;
		float radius=length(max(offset,vec2(0.)));
		radius=min(radius,chair_foot(wp.xz,vec2(4.18,3.29),.16));
		radius=min(radius,chair_foot(wp.xz,vec2(3.68,1.63),PI-.12));
		vec2 plinth=abs(wp.xz-vec2(4.6,.736))-vec2(1.025,.295);
		radius=min(radius,length(max(plinth,vec2(0.))));
		float contact=1.-smoothstep(.0,.081,radius);
		AO=1.-.64*contact;
		albedo*=1.-.33*contact;
		wet*=smoothstep(.0,.017,radius);
	}
	// Polished high regions follow the finite sloping handrail, including
	// its changing height. Wear is longitudinal, broken by post joints.
	float grip=0.;
	if(kind==1 && wp.z>=-2.64 && wp.z<=2.4){
		float h=.92+(2.4-wp.z)*3.24/5.04;
		float dx=min(abs(wp.x+.119),abs(wp.x-1.63));
		if(dx<.039 && abs(wp.y-h)<.047){
			float band=smoothstep(-.54,.54,dot(n,normalize(vec3(0.,1.,.64286))));
			float along=wp.z*1.189;
			grip=band*(.38+.62*smoothstep(.21,.64,noise(vec2(along*3.2,1.2))));
			float scar=smoothstep(.73,.89,noise(vec2(along*17.,wp.x*570.)));
			albedo=mix(albedo,albedo*vec3(1.39,1.22,1.08)+scar*.12,grip);
			b*=1.-.68*grip;
		}
	}
	ALBEDO=albedo*(1.-wet*.46)*(.89+.16*cloud);
	NORMAL=normalize(mat3(VIEW_MATRIX)*(n+ripple+(.46-.397*wet)*(u*b.x+v*b.y)));
	ROUGHNESS=mix(clamp(.282+.57*r,.33,.89),.115+.057*cloud,wet);
	ROUGHNESS=mix(ROUGHNESS,.194,grip);
	CLEARCOAT=.42*wet+.26*grip;
	CLEARCOAT_ROUGHNESS=.093;
	SPECULAR=.357+.162*wet;
}
