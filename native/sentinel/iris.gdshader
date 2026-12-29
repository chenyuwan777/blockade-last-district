shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
varying vec3 point;
uniform vec3 iris_tint=vec3(1.);
uniform float lid=0.;
uniform float pupil=.14;
void vertex(){point=normalize(VERTEX);}
void fragment(){
	vec3 n=normalize(point);
	vec2 p=n.xy*vec2(1.13,.955);
	float r=length(p);
	float phi=atan(p.y,p.x+.00001);
	float fringe=sin(68.*phi+sin(19.*phi+4.*r)*2.+r*8.)+sin(113.*phi+cos(phi*23.)*2.+r*18.)*.68+.3*cos(phi*218.+r*54.);
	float aa=1.-smoothstep(.009,.039,length(fwidth(p)));
	vec3 iris=mix(vec3(.117,.052,.014),vec3(.065,.082,.061),smoothstep(.158,.32,r));
	iris*=iris_tint*(.94+.243*fringe*aa);
	iris*=1.-.749*smoothstep(.279,.391,r);
	iris=mix(vec3(.0024,.0019,.0014),iris,smoothstep(pupil-.008,pupil+.008,r+.007*fringe*aa));
	float vessel=pow(abs(sin(phi*32.+sin(r*28.+phi*6.))),25.)*smoothstep(.51,.91,r);
	vec3 white=vec3(.582,.532,.481)-vec3(0.,.13,.121)*vessel*aa;
	ALBEDO=mix(iris,white,smoothstep(.373,.397,r))*(1.-smoothstep(.0,.48,n.y)*.58);
	ALBEDO*=1.-.28*lid-.105*smoothstep(.47,.85,r);
	ROUGHNESS=.095+.119*smoothstep(.38,.55,r);
	SPECULAR=.54;
	CLEARCOAT=.68;
	CLEARCOAT_ROUGHNESS=.099;
}
