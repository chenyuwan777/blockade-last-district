shader_type spatial;
uniform sampler2D cloth_texture : source_color, filter_linear_mipmap;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap;
uniform vec4 fabric_color : source_color = vec4(0.3,0.4,0.3,1.0);
void fragment(){
 vec3 source=texture(cloth_texture,UV).rgb;
 float weave=dot(source,vec3(0.2126,0.7152,0.0722));
 ALBEDO=fabric_color.rgb*(0.58+weave*0.65);
 NORMAL_MAP=texture(normal_texture,UV).rgb;
 NORMAL_MAP_DEPTH=0.65;
 ROUGHNESS=0.92;
}
