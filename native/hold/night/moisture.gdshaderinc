// World-space metres. Only the private material copies on the individual
// receivers have a nonzero footprint. Sample the field on the real mesh.
uniform sampler2D rain_film : filter_linear, repeat_disable;
uniform vec4 rain_bounds=vec4(0.);
uniform int rain_layout=0;
uniform vec2 rain_band=vec2(0.);
float surface_water(vec3 position_world,vec3 normal_world){
	if(rain_bounds.z<=0. || (rain_band.y<.03 && normal_world.y<.64) || abs(position_world.y-rain_band.x)>rain_band.y) return 0.;
	vec2 point=position_world.xz;
	// See WindowRain.coordinates. A hit low on a leg must stay low.
	float h=position_world.y-3.24;
	if(rain_layout==1){
		point.y=h+(point.y<1.25?max(0.,1.0535-point.y):(point.y<2.46?1.67:2.63));
	}else if(rain_layout==2){
		point.y=h+(point.y<2.46?0.:1.14);
	}else if(rain_layout==3){
		if(point.y<.38 || point.x<1.97 || (point.y>=.42 && point.x<2. && normal_world.x<.6)) return 0.;
		point=vec2(point.y<.42?point.x:(point.x>4.?6.+point.y:2.-point.y),h);
	}
	vec2 uv=(point-rain_bounds.xy)/rain_bounds.zw;
	if(any(lessThan(uv,vec2(0.))) || any(greaterThan(uv,vec2(1.)))) return 0.;
	return smoothstep(.006,.88,textureLod(rain_film,uv,0.).r);
}
