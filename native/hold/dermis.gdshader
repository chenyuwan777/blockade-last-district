shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D skin_color : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D skin_normal : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D skin_specular : filter_linear_mipmap_anisotropic;
uniform vec4 complexion : source_color = vec4(1.);
uniform bool face=true;
uniform float age=.4;
uniform float beard=.45;
uniform float seed=1.;
uniform float exertion=0.;
uniform float tension=.1;
uniform float illness=0.;
uniform bool skull_socket=false;
uniform mat4 throat;
uniform float blink=0.;

void vertex() {
	if (skull_socket) {
		float neck=1.-smoothstep(1.49,1.571,VERTEX.y);
		VERTEX=mix(VERTEX,(throat*vec4(VERTEX,1.)).xyz,neck);
		NORMAL=normalize(mix(NORMAL,mat3(throat)*NORMAL,neck));
		TANGENT=normalize(mix(TANGENT,mat3(throat)*TANGENT,neck));
		BINORMAL=normalize(mix(BINORMAL,mat3(throat)*BINORMAL,neck));
	}
}

float hash(vec2 p) {
	vec3 q=fract(p.xyx*vec3(.1031,.103,.0973));
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
float noise(vec2 p) {
	vec2 u=fract(p), i=floor(p);
	u=u*u*(3.-2.*u);
	return mix(mix(hash(i),hash(i+vec2(1.,0.)),u.x),mix(hash(i+vec2(0.,1.)),hash(i+1.),u.x),u.y);
}
float area(vec2 q,vec2 c,vec2 extent) {
	vec2 d=(q-c)/extent;
	return exp(-dot(d,d));
}
// A jittered follicle inside a cell, pinned to authored UVs during deformation.
vec2 pore(vec2 p) {
	vec2 cell=floor(p);
	return fract(p)-.19-.62*vec2(hash(cell),hash(cell+31.38));
}
void fragment() {
	vec3 base=texture(skin_color,UV).rgb*complexion.rgb;
	vec3 packed_n=texture(skin_normal,UV).rgb;
	float spec_map=texture(skin_specular,UV).r;
	// UV2 is measured in metres from the undeformed face, with y=0 at the eyes.
	vec2 mm=UV2*1000.;
	float front=face ? COLOR.r : 0.;
	vec2 a=vec2(abs(mm.x),mm.y);
	vec2 texel=UV*2048.;
	float footprint=length(fwidth(texel))*.707;
	float near_detail=1.-smoothstep(.34,1.57,footprint);
	vec2 q=texel+vec2(seed*91.,seed*33.);
	float nose=front*area(a,vec2(0.,-26.),vec2(16.,23.));
	float blush=front*area(a,vec2(47.,-30.),vec2(19.,22.));
	float lids=front*area(a,vec2(30.,4.),vec2(21.,12.));
	float lips=front*area(a,vec2(0.,-62.),vec2(24.,8.));
	float forehead=front*area(a,vec2(0.,46.),vec2(46.,17.));
	float fine=noise(q*.45);
	float body=noise(q*.032+4.3);
	float stain=noise(q*.14);
	float tone=.34*fine+.27*stain+.39*body;
	float freckles=smoothstep(.69,.85,stain*.51+fine*.49)*blush;
	base*=vec3(1.+.065*(tone-.5),.986+.143*(tone-.5),.969+.174*(tone-.5));
	base*=1.-freckles*(.17+age*.37);
	base*=vec3(1.+.052*blush,1.-.11*lips-.065*lids,1.-.077*lips-.096*nose);
	base*=vec3(1.+.057*exertion,1.-.091*exertion,1.-.073*exertion);
	// Jaw shadow and individual tapered whiskers. Exclude the vermilion border.
	float jaw=smoothstep(53.,86.,-a.y+.45*a.x)*smoothstep(-144.,-96.,a.y);
	float moustache=area(a,vec2(12.,-52.),vec2(13.,5.));
	float beard_zone=front*beard*clamp(jaw+moustache-1.23*lips,0.,1.);
	vec2 fiber=pore(q*.435);
	float hair=(1.-smoothstep(.048,.139,length(vec2(fiber.x+fiber.y*.24,fiber.y*.38))))*near_detail;
	base*=1.-beard_zone*vec3(.38,.32,.26)*(.48+body*.51);
	base=mix(base,vec3(.031,.021,.016),.76*hair*beard_zone);
	// Eye bags, nasolabial crease and expression lines, in millimetres.
	float orbit=area(a,vec2(31.,-5.),vec2(18.,6.));
	float cheek_line=a.x-(20.+(-a.y-41.)*.34+1.3*sin(a.y*.131));
	float fold=exp(-cheek_line*cheek_line*.47)*area(a,vec2(26.,-55.),vec2(13.,20.));
	float brow_line=abs(a.y-25.+.018*(a.x-29.)*(a.x-29.)+.086*(a.x-30.));
	float brow=front*(1.-smoothstep(1.4,5.54,brow_line+1.99*fine))*smoothstep(7.,17.,a.x)*(1.-smoothstep(42.,54.,a.x));
	base=mix(base,vec3(.042,.025,.018),brow*(.71-.23*age)*(.5+fine*.63));
	float wrinkle=pow(.5+.5*sin(a.y*1.47+.005*a.x*a.x+stain),9.)*forehead;
	float lines=(front*(orbit*.42+fold*.68)+wrinkle*.36)*(.22+age+.24*tension);
	base*=1.-lines*.38;
	// Variable roughness and pore normals survive changes in light direction.
	vec2 d=pore(q*.892);
	float radius=dot(d,d);
	float depth=exp(-radius*27.)*near_detail;
	vec2 slopes=d*depth*(1.43+.8*nose+.6*age);
	vec2 nm=(packed_n.rg*2.-1.)*.71+slopes+near_detail*.049*(vec2(fine,stain)-.5);
	nm.y+=wrinkle*.093*age;
	nm.x+=sign(mm.x)*fold*age*.061*front;
	float sweat=clamp(.37*nose+.24*forehead+.36*lips+.16*blush+.24*exertion,0.,.82);
	if (illness>.0) {
		float temple=smoothstep(32.,79.,a.x);
		float scalp=smoothstep(92.,109.,mm.y+temple*7.)+(1.-front)*smoothstep(12.,52.,mm.y);
		float veins=1.-smoothstep(.008,.061,abs(noise(q*.065+.31*stain)-.47));
		float tint=noise(q*.024)*.56+.28*stain+.16*fine;
		float marks=clamp(.52*lids+.38*orbit+smoothstep(.49,.77,tint)*.49+.24*temple*veins,0.,.91);
		vec3 gray=vec3(dot(base,vec3(.29,.58,.13)));
		base=mix(base,gray*vec3(.85,.894,.766),.63*illness);
		base=mix(base,base*vec3(.34,.246,.34),illness*marks);
		base=mix(base,vec3(.041,.038,.03),clamp(scalp,0.,1.)*(.45+.39*fine+.14*hair));
		sweat+=.19;
	}
	if (skull_socket) {
		// Close-cropped temples under the helmet, fading to the sideburns.
		float hairline=smoothstep(42.,61.,mm.y+smoothstep(45.,70.,a.x)*27.+4.*stain)
			+(1.-front)*smoothstep(-31.,12.,mm.y);
		base=mix(base,vec3(.026,.02,.016)*(.6+fine),.76*min(hairline,1.));
	}
	ALBEDO=base*(1.-.075*depth);
	NORMAL_MAP=vec3(nm*.5+.5,1.);
	NORMAL_MAP_DEPTH=.92;
	ROUGHNESS=clamp(.70-.25*spec_map-.34*sweat+.116*(fine-.5)+.098*depth+.042*blink*lids,.28,.83);
	SPECULAR=.34+.11*sweat;
	SSS_STRENGTH=.112;
	RIM=.072;
	RIM_TINT=.52;
}
