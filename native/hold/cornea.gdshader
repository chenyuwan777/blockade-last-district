shader_type spatial;
uniform sampler2D eye_color : source_color, filter_linear_mipmap_anisotropic;
uniform vec2 gaze=vec2(0.);
uniform vec3 iris_tint=vec3(1.);
uniform float pupil=.133;
varying vec3 sphere_position;
void vertex(){ sphere_position=VERTEX; }
void fragment(){
	vec3 n=normalize(sphere_position);
	vec2 iris=n.xy-gaze;
	float r=length(iris);
	vec2 atlas_uv=vec2(.705,.297)+vec2(iris.x,-iris.y)*.32;
	vec3 base=texture(eye_color,atlas_uv).rgb;
	float radius=1.-smoothstep(.358,.401,r);
	float fiber=.86+.14*sin(atan(iris.y,iris.x+.00001)*77.+r*16.);
	vec3 pigment=base*iris_tint*(.61+.43*fiber)+vec3(.066,.029,.009)*fiber;
	pigment*=1.-.54*smoothstep(.308,.379,r);
	pigment=mix(vec3(.004,.003,.003),pigment,smoothstep(pupil-.011,pupil+.012,r));
	ALBEDO=mix(base*vec3(.76,.74,.69),pigment,radius)*(1.-.46*smoothstep(.0,.43,n.y));
	SPECULAR=.61;
	ROUGHNESS=.125+.09*smoothstep(.36,.58,r);
	CLEARCOAT=.22;
	CLEARCOAT_ROUGHNESS=.106;
}
