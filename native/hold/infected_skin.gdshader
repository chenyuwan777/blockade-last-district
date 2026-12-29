shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D pigment : source_color, filter_linear_mipmap_anisotropic;
uniform float seed=0.;
uniform vec4 cloth_tint : source_color = vec4(0.);
varying float sleeve;
void vertex(){
	sleeve=smoothstep(.79,1.05,VERTEX.y)*(1.-smoothstep(.47,.59,abs(VERTEX.x)));
}
float hash(vec2 p){
	vec3 u=fract(p.xyx*vec3(.1031,.103,.0973));
	u+=dot(u,u.yzx+33.33);
	return fract((u.x+u.y)*u.z);
}
float noise(vec2 p){
	vec2 f=fract(p), i=floor(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),mix(hash(i+vec2(0.,1.)),hash(i+1.),f.x),f.y);
}
void fragment(){
	vec3 c=texture(pigment,UV).rgb;
	vec2 p=UV*1536.+seed*13.;
	float aa=1.-smoothstep(.42,2.1,length(fwidth(p)));
	float blot=noise(p*.067)*.51+.49*noise(p*.196);
	vec2 grit=vec2(noise(p*1.37),noise(p*1.41+5.));
	float dirt=smoothstep(.48,.81,blot);
	float gray=dot(c,vec3(.27,.58,.15));
	c=mix(c,vec3(gray)*vec3(.88,.96,.82),.39);
	c=mix(c,cloth_tint.rgb*(.47+gray*3.1),.66*sleeve*cloth_tint.a);
	float wear=UV2.x*smoothstep(.28,.71,blot);
	float cuff=UV2.y*.29;
	c=mix(c,vec3(gray)*vec3(1.37,1.29,1.18),.57*wear);
	ALBEDO=c*(1.-cuff)*(1.-.49*dirt+.23*(grit.x-.5)*aa);
	NORMAL_MAP=vec3(.5+.15*(grit-.5)*aa,1.);
	ROUGHNESS=clamp(.81-.32*dirt+.14*wear-cuff,.27,1.);
}
