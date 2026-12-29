shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://hold/night/moisture.gdshaderinc"
// Mill dimensions are in metres. Each component owns its cut and ring centre.
// 1 oiled oak, 2 waxed walnut, 3 enamel, 4 dining set, 5 turned banister.
uniform int coating=1;
uniform bool moulding=false;
varying vec3 wp;
varying vec3 wn;
varying vec3 timber;
varying vec3 block;
varying vec3 pigment;
varying vec2 board;
float hash(vec2 p){
	vec3 f=fract(p.xyx*vec3(.11369,.13787,.12733));
	f+=dot(f,f.yzx+19.19);
	return fract((f.x+f.y)*f.z);
}
float grain_noise(vec2 v){
	vec2 a=floor(v),b=fract(v);
	b=b*b*(3.-2.*b);
	return mix(mix(hash(a),hash(a+vec2(1.,0.)),b.x),
		mix(hash(a+vec2(0.,1.)),hash(a+vec2(1.)),b.x),b.y);
}
void vertex(){
	mat3 m=mat3(MODEL_MATRIX);
	vec3 sz=vec3(length(m[0]),length(m[1]),length(m[2]));
	vec3 n=NORMAL;
	vec3 local=VERTEX*sz;
	if(moulding){
		// Replace the unit bevel's stretched radius with a 1-4 mm arris.
		float radius=min(.004,min(sz.x,min(sz.y,sz.z))*.067);
		vec3 core=(VERTEX-.034*n)/.466;
		local=core*(.5*sz-radius)+n*radius;
		VERTEX=local/sz;
		wn=normalize(m*(n/sz));
	}else{
		wn=normalize(m*(n/(sz*sz)));
	}
	wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	vec3 origin=MODEL_MATRIX[3].xyz;
	pigment=COLOR.rgb;
	board=vec2(hash(origin.xz*41.3+origin.y),float(coating==3||(coating==4&&origin.z<1.22)));
	// Local x is the long fibre, yz is its transverse section, even on the raked rail.
	timber=local;
	block=sz*.5;
	if(sz.y>=max(sz.x,sz.z)){timber=local.yzx;block=block.yzx;}
	else if(sz.z>sz.x){timber=local.zxy;block=block.zxy;}
}
void fragment(){
	vec3 n=normalize(wn);
	vec3 p=timber;
	float pixel=length(fwidth(p));
	float fine=1.-smoothstep(.00075,.005,pixel);
	float med=1.-smoothstep(.003,.017,pixel);
	vec3 dist=max(vec3(0.),block-abs(p));
	float rim=max(min(dist.x,dist.y),min(max(dist.x,dist.y),dist.z));
	float corner=moulding?1.-smoothstep(.001,.007+pixel*.37,rim):0.;
	vec2 radial=p.yz+vec2(.071+board.x*.19,.116-board.x*.28);
	float drift=grain_noise(vec2(p.x*1.85,board.x*37.));
	float cut=length(radial*vec2(1.,.86))+.006*drift+.0017*sin(17.*p.x+board.x*53.);
	float ring=cut*136.+board.x*22.;
	float longgrain=grain_noise(vec2(p.x*3.4,ring*.52));
	float late=med*(smoothstep(.53,.95,cos(ring*4.2))-.29);
	float vessel=fine*(grain_noise(vec2(p.x*57.,cut*615.))-.5);
	float rub=grain_noise(vec2(p.x*21.,cut*103.));
	float expose=corner*smoothstep(.35,.84,.7*rub+.3*longgrain);
	float finish=board.y;
	float gloss=coating==2?.42:.49;
	vec3 raw=pigment*(.76+.40*longgrain+.09*drift-.126*late+.21*vessel);
	if(coating==2){raw*=vec3(.89,.80,.75);}
	vec3 seal=pigment*(.93+.075*drift+.048*longgrain+.036*vessel);
	vec3 col=mix(raw,seal,finish);
	col=mix(col,mix(vec3(.39,.206,.087),raw, .36),expose*(.49+.44*finish));
	float rough=mix(gloss,.313,finish)+.084*(rub-.42)+.12*expose-.036*late;
	float height=(longgrain*.00033-late*.000073+vessel*.00011)*(1.-.81*finish)-.00019*expose;
	if(coating==5){
		float palm=smoothstep(-.32,.58,dot(n,normalize(vec3(0.,1.,.643))));
		float grip=palm*(.32+.68*grain_noise(vec2(p.x*4.24,7.)));
		col*=vec3(1.)+grip*vec3(.32,.21,.13);
		rough=mix(rough,.186,grip);
		height*=1.-.68*grip;
	}
	float wet=surface_water(wp,n);
	vec3 dx=dFdx(wp),dy=dFdy(wp);
	vec3 cx=cross(dy,n),cy=cross(n,dx);
	float det=dot(dx,cx);
	vec3 gradient=(cx*dFdx(height)+cy*dFdy(height))*sign(det)/max(1e-10,abs(det));
	n=normalize(n-gradient*(1.-.65*wet)/max(1.,length(gradient)*3.8));
	NORMAL=normalize(mat3(VIEW_MATRIX)*n);
	ALBEDO=col*(1.-wet*mix(.38,.18,finish));
	ROUGHNESS=mix(clamp(rough,.14,.79),.128,wet);
	CLEARCOAT=.067+.26*finish*(1.-expose)+.35*wet;
	CLEARCOAT_ROUGHNESS=.17+.33*expose;
	SPECULAR=.356+.09*wet;
	AO=coating==5?1.:.66+.34*smoothstep(.009,.078,wp.y-3.24);
}
