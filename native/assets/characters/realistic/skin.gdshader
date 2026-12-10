shader_type spatial;
uniform sampler2D skin_color : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D skin_normal : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D skin_specular : filter_linear_mipmap_anisotropic;
uniform vec4 complexion : source_color = vec4(1.0);
varying vec3 rest_position;
float hash(vec3 p){return fract(sin(dot(p,vec3(127.1,311.7,74.7)))*43758.5453);}
void vertex(){rest_position=VERTEX;}
void fragment(){
 vec3 skin=texture(skin_color,UV).rgb*complexion.rgb;
 float oil=texture(skin_specular,UV).r;
 float pore=hash(floor(rest_position*3200.));
 // Dirt collects unevenly on exposed skin; keep the photographic skin
 // texture and its specular variation visible underneath.
 float grime=hash(floor(rest_position*37.))*hash(floor(rest_position*91.));
 float dirt=smoothstep(.42,.87,grime)*.14;
 skin=mix(skin,vec3(.17,.145,.11),dirt);
 float aa=1.-smoothstep(.0006,.003,length(fwidth(rest_position)));
 ALBEDO=skin*(.98+pore*.035*aa);
 NORMAL_MAP=texture(skin_normal,UV).rgb;
 NORMAL_MAP_DEPTH=.30;
 ROUGHNESS=clamp(.79-oil*.24,.45,.83);
 SPECULAR=.28;
 SSS_STRENGTH=.075;
}
