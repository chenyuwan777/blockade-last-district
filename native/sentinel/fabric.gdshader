shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
uniform bool helmet=false;
uniform float shoulder_load;
uniform int rain_count=0;
uniform vec4 rain_spots[24];
varying float damp;
varying vec3 tailored;
varying float zone;
varying vec2 meters;
varying vec2 panel;
float hash(vec2 p){
	vec3 q=fract(p.xyx*vec3(.1031,.103,.0973));
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
float noise(vec2 p){
	vec2 u=fract(p);u=u*u*(3.-2.*u);
	vec2 a=floor(p);
	return mix(mix(hash(a),hash(a+vec2(1.,0.)),u.x),mix(hash(a+vec2(0.,1.)),hash(a+1.),u.x),u.y);
}
uniform vec2 pattern_offset=vec2(0.);
void vertex(){
	zone=COLOR.r*10.;
	meters=UV;
	panel=COLOR.gb;
	tailored=CUSTOM0.xyz;
	if (shoulder_load>0. && !helmet) {
		vec3 q=(tailored-vec3(-.124,1.46,.09))/vec3(.128,.094,.104);
		float pull=shoulder_load*(1.-smoothstep(.19,1.0,length(q)));
		VERTEX+=NORMAL*pull*(.00145*sin(195.*tailored.y+34.*tailored.x)-.0024);
	}
	damp=0.;
	if (rain_count>0 && zone<.5 && tailored.y>1.24) {
		for (int j=0;j<rain_count;j++) {
			vec4 spot=rain_spots[j];
			vec3 d=tailored-spot.xyz;
			float radius=(helmet?.034:.059)*(.68+.32*spot.w);
			damp+=spot.w*(1.-smoothstep(.04,1.,dot(d,d)/(radius*radius)));
		}
	}
}
void fragment(){
	vec2 p=meters;
	vec2 span=fwidth(p);
	float aa=1.-smoothstep(.00036,.0019,length(span));
	float yarn=sin(p.x*7100.+sin(p.y*6050.))*sin(p.y*6841.)*aa;
	float nap=noise(p*689.);
	float dust=noise(p*27.+1.5);
	vec3 col=vec3(.047,.044,.034);
	float seam=.0;
	if(zone<.5){
		// Nested rounded fields, interrupted streaks and dispersed flecks.
		// UVs travel with the cut of each fabric panel, including cuff and hood.
		vec2 q=(p+pattern_offset)*vec2(6.4,9.2);
		q+=.52*vec2(noise(q*2.7),noise(q*2.91+73.));
		q+=.126*vec2(noise(q*7.8+21.),noise(q*7.5));
		float macro=noise(q*.64+3.);
		float band=.65*noise(q*1.46)+.35*noise(q*3.4+3.1);
		float fleck=noise(q*vec2(4.1,10.3));
		float crisp=.017+min(.116,length(span)*7.);
		col=mix(vec3(.094,.112,.065),vec3(.244,.213,.132),smoothstep(.26,.74,macro));
		col=mix(col,vec3(.065,.078,.037),smoothstep(.395-crisp,.395+crisp,band));
		col=mix(col,vec3(.127,.081,.045),smoothstep(.615-crisp,.615+crisp,band));
		col=mix(col,vec3(.027,.035,.022),smoothstep(.687-crisp,.687+crisp,.67*noise(q*2.59+29.)+.33*fleck));
		col=mix(col,vec3(.319,.287,.194),smoothstep(.717-crisp,.717+crisp,.72*noise(q*vec2(3.,6.8)+61.)+.28*fleck));
		float thread=1.-smoothstep(.00049,.0016,abs(abs(fract(panel.x*2.+.5)-.5)*.22-.0031));
		seam=thread*(.28+.56*step(.38,fract(p.y*236.)));
		col=mix(col,vec3(.257,.236,.172),.63*seam);
	}else if(zone<1.5){col=vec3(.053,.056,.035);}
	else if(zone<2.5){col=vec3(.104,.098,.065);}
	else if(zone<3.5){col=vec3(.126,.085,.051);}
	else{col=vec3(.026,.027,.024);}
	float ripstop=1.-smoothstep(.011,.068,min(abs(fract(p.x*188.)-.5),abs(fract(p.y*188.)-.5)));
	col*=.83+.27*dust+.125*nap+.105*yarn+.055*ripstop*aa;
	float wet=clamp(damp*(.88+.22*nap+.19*dust-.09*seam),0.,1.);
	float dry=clamp(.88+.11*nap-.13*seam-(helmet?.14:.0),.4,.98);
	float shine=.0;
	if (helmet && wet>.001) {
		// Small, discontinuous beads on the shell. Filter out the finest
		// beads in the long shot and keep the wider sheen.
		vec2 q=vec2(tailored.x+.56*tailored.y,tailored.z-.47*tailored.y)*132.;
		vec2 delta=fract(q)-vec2(.28+.46*hash(floor(q)),.28+.46*hash(floor(q)+7.));
		shine=(1.-smoothstep(.047,.195,length(delta)))*aa;
	}
	ALBEDO=col*(1.-wet*(helmet?.19:.39));
	ROUGHNESS=mix(dry,helmet?.23-.123*shine:.59+.068*nap,wet);
	CLEARCOAT=wet*(helmet?.52+.38*shine:.059);
	CLEARCOAT_ROUGHNESS=helmet?.105:.52;
	RIM=.116*(1.-.33*wet);
	RIM_TINT=.7;
	SPECULAR=.273+wet*(helmet?.29:.057);
}
