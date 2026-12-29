shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never;
varying vec4 tint;
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;

void vertex(){
	tint=COLOR;
	mat4 view=VIEW_MATRIX*MODEL_MATRIX;
	view[0].xyz=vec3(length(view[0].xyz),0.,0.);
	view[1].xyz=vec3(0.,length(view[1].xyz),0.);
	MODELVIEW_MATRIX=view;
}
void fragment(){
	vec2 q=(UV-.5)*2.;
	float dotting=fract(sin(dot(floor(UV*41.),vec2(17.13,43.2)))*3143.6);
	float d=textureLod(scene_depth,SCREEN_UV,0.).r;
	vec4 p=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,d,1.);
	float soft=clamp((VERTEX.z-p.z/p.w)*26.,0.,1.);
	ALBEDO=tint.rgb;
	ROUGHNESS=.93;
	ALPHA=tint.a*soft*(1.-smoothstep(.015,1.,dot(q,q)))*(.68+.32*dotting);
}
