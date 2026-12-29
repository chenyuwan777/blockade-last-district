shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform float phase_seed;
uniform float trade=-1.;
varying vec3 pattern;
uniform vec2 collar_pull;
uniform vec2 bearing;
void vertex(){
	pattern=VERTEX;
	float pull=mix(collar_pull.y,collar_pull.x,UV2.y)*UV2.x;
	float ripple=sin(43.9823*UV.x+phase_seed+VERTEX.y*96.);
	VERTEX.y+=pull;
	VERTEX.xz+=NORMAL.xz*abs(pull)*(.17+.23*ripple);
}
void fragment(){
	// Keep stitch lines fixed to the panels, fading the weave in the distance.
	vec2 fiber=UV*vec2(263.,119.);
	vec2 thread=sin(6.283185*fiber)*(1.-smoothstep(vec2(.12),vec2(.5),fwidth(fiber)));
	float grain=sin(54.*UV.y+phase_seed+4.*sin(6.283185*UV.x*4.));
	float textile=smoothstep(.68,.83,COLOR.a);
	float wet=(1.-smoothstep(.05,.72,UV.y))*step(.69,COLOR.a)*(1.-textile)*.21;
	vec3 n=vec3(thread*.083*textile,1.);
	float pad=(1.-smoothstep(.008,.027,abs(COLOR.a-.60)));
	float ridges=sin(313.*UV.x+8.*sin(UV.y*3.9)+13.*UV.y*UV.y);
	float visibility=1.-smoothstep(.004,.022,length(fwidth(UV)));
	float nail=1.-smoothstep(.48,.57,COLOR.a);
	float pulse=mix(bearing.y,bearing.x,UV2.y);
	vec3 color=COLOR.rgb*(1.+visibility*(.051*pad*ridges+.034*nail*sin(25.*UV.x)));
	color=mix(color,color*vec3(1.14,1.17,1.13),pad*pulse*exp(-10.*UV.y*UV.y));
	// Tape is broken at the zip. Dust and a rubbed shoulder follow the
	// cloth in bind space, away from fingers and the undersides of shoes.
	float tape=0.;
	if (pattern.y>1.02 && abs(pattern.x)<.4 && textile>.3) {
		float front=smoothstep(.014,.09,pattern.z);
		float chest=abs(pattern.y-1.24);
		float line=1.-smoothstep(.014,.018,chest);
		float zip=1.-smoothstep(.003,.009,abs(pattern.x-.006));
		if (trade==3. || trade==6.) {
			tape=line*smoothstep(.012,.021,abs(pattern.x));
			color=mix(color,vec3(.48,.48,.39),tape*.77);
		}
		if (trade==1. || trade==0.) {
			float dust=smoothstep(.3,.87,sin(67.*pattern.y+grain)*cos(77.*pattern.x+phase_seed));
			color+=vec3(.037,.028,.02)*dust*front;
		}
		color*=1.-.45*front*zip;
	}
	ALBEDO=color*(1.+grain*.045+textile*dot(thread,vec2(.059,.076))-.39*wet);
	ROUGHNESS=clamp(COLOR.a+grain*.044-wet-.29*tape,.28,1.);
	NORMAL=normalize(NORMAL+n.x*dFdx(VERTEX)*4.+n.y*dFdy(VERTEX)*4.);
}
