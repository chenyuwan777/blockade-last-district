shader_type sky;

// The eyes, helmet and blackened steel reflect the same three softboxes.
float panel(vec3 ray,vec3 center,vec2 size){
	vec3 up=vec3(0.,1.,0.);
	vec3 normal=normalize(center);
	vec3 right=normalize(cross(up,normal));
	float z=dot(ray,normal);
	vec2 hit=abs(vec2(dot(ray,right),dot(ray,cross(normal,right))))/max(.001,z);
	vec2 falloff=1.-smoothstep(size*.86,size,hit);
	return falloff.x*falloff.y*step(0.,z);
}

void sky(){
	vec3 d=normalize(EYEDIR);
	vec3 soft=mix(vec3(.016,.019,.022),vec3(.078,.094,.11),smoothstep(-.3,.85,d.y));
	soft+=vec3(3.5,3.19,2.71)*panel(d,vec3(1.04,.66,1.18),vec2(.26,.36));
	soft+=vec3(.97,1.28,1.6)*panel(d,vec3(-1.12,-.11,.994),vec2(.169,.37));
	soft+=vec3(2.27,2.75,3.11)*panel(d,vec3(-.84,.56,-1.12),vec2(.09,.42));
	COLOR=soft;
}
