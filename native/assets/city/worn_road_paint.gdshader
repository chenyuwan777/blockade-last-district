shader_type spatial;
uniform vec4 paint_color : source_color=vec4(0.57,0.55,0.48,1.0);
varying vec3 road_position;
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
void vertex(){road_position=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
 vec2 p=road_position.xz;
 float chips=hash(floor(p*63.));
 float patch=hash(floor(p*5.7));
 float wear=smoothstep(.12,.45,chips+patch*.3);
 ALBEDO=paint_color.rgb*(.83+patch*.17);
 ALPHA=wear;ALPHA_SCISSOR_THRESHOLD=.38;
 ROUGHNESS=.97;SPECULAR=.12;
}
