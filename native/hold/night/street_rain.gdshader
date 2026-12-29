shader_type spatial;
render_mode blend_mix,depth_draw_never,cull_disabled;
uniform float seconds;
uniform vec2 wind;
uniform float shop_light=1.;
varying vec3 dye;
varying float density;
void vertex() {
	// Absolute world coordinates. Nothing is attached to the observer.
	vec4 r=INSTANCE_CUSTOM;
	float speed=mix(5.95,9.8,r.w);
	float y=fract(r.z-seconds*speed/10.)*10.;
	vec3 dir=vec3(wind.x,-speed,wind.y);
	vec2 foot=vec2(r.x*31.-15.5,r.y*27.-11.);
	vec2 xz=foot-wind*(y/speed);
	vec3 p=vec3(xz.x,y,xz.y);
	float ax=abs(p.x);
	bool front=p.z>6.19 && p.z<16.;
	bool side=p.x< -6.17 && abs(p.z)<11.;
	// Reject the path in the shadow of the lintel or rolled canvas.
	vec2 high=foot-wind*(2.934/speed);
	bool gate=y<2.96 && abs(high.x)<1.13 && high.y<7.75 && high.y>5.93;
	float roof=2.67-.158*clamp(p.z-5.98,0.,1.31);
	vec2 cloth=foot-wind*(roof/speed);
	bool covered=y<roof+.03 && abs(cloth.x)<6.01 && abs(cloth.x)>1.11 && cloth.y<7.3 && cloth.y>5.94;
	bool behind=front && p.z<7.32 && y<2.54 && ax<6.;
	float lamp=1.-smoothstep(.32,3.6,distance(p,vec3(-7.255,4.,-6.873)));
	float door=shop_light*(1.-smoothstep(.2,3.,distance(p,vec3(.12,2.09,7.98))));
	float lit=max(door,lamp);
	density=((front||side)&&!covered&&!behind&&!gate?1.:0.)*(.108+.285*lit)*smoothstep(.04,.19,y);
	dye=mix(vec3(.31,.47,.64),vec3(1.,.63,.32),lit);
	vec3 local=VERTEX;
	VERTEX=p+vec3(local.x,0.,local.z)*.0032+dir*local.y*.019;
}
void fragment(){
	ALBEDO=dye;
	ROUGHNESS=.154;
	EMISSION=dye*.21;
	ALPHA=density;
}
