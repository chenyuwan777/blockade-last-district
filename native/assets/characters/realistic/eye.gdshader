shader_type spatial;
uniform sampler2D eye_color : source_color, filter_linear_mipmap_anisotropic;
varying vec3 sphere_position;
void vertex(){sphere_position=VERTEX;}
void fragment(){
 vec3 n=normalize(sphere_position);
 // The upper-right eye in the CC0 atlas: iris fibers, limbal ring and vessels.
 vec2 atlas_uv=vec2(.705,.297)+vec2(n.x,-n.y)*.32;
 ALBEDO=texture(eye_color,atlas_uv).rgb*vec3(.74,.82,.82);
 ROUGHNESS=.18;SPECULAR=.52;
}
