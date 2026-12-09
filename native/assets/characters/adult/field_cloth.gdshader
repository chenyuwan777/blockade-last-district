shader_type spatial;
uniform sampler2D cloth_texture : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic;
uniform bool authored_maps = true;
uniform bool boots = false;
varying vec3 rest_position;
float hash(vec3 p){return fract(sin(dot(p,vec3(127.1,311.7,74.7)))*43758.5453);}
float noise(vec3 p){vec3 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(mix(hash(i),hash(i+vec3(1,0,0)),f.x),mix(hash(i+vec3(0,1,0)),hash(i+vec3(1,1,0)),f.x),f.y),mix(mix(hash(i+vec3(0,0,1)),hash(i+vec3(1,0,1)),f.x),mix(hash(i+vec3(0,1,1)),hash(i+vec3(1,1,1)),f.x),f.y),f.z);}
void vertex(){rest_position=VERTEX;}
void fragment(){
 vec3 p=rest_position;
 float shapes=noise(p*24.+noise(p*49.)*1.8);
 vec3 camo=mix(vec3(.27,.285,.18),vec3(.43,.405,.285),smoothstep(.42,.47,shapes));
 camo=mix(camo,vec3(.145,.18,.105),smoothstep(.61,.65,shapes));
 camo=mix(camo,vec3(.12,.105,.07),smoothstep(.68,.72,noise(p*43.+4.)));
 float weave=authored_maps?dot(texture(cloth_texture,UV).rgb,vec3(.2126,.7152,.0722)):.68;
 float micro=sin(p.y*2100.)*sin((p.x+p.z)*2100.);
 float aa=1.-smoothstep(.001,.008,length(fwidth(p)));
 float folds=.93+.07*sin(p.y*190.+sin(p.x*78.)*2.);
 vec3 fabric=pow(camo,vec3(1.65))*(.64+weave*.48)*folds;
 if(boots){fabric=vec3(.115,.12,.10)*(.65+weave*.6);}
 float mud=smoothstep(.48,.72,noise(p*31.))*clamp((.84-p.y)*1.25,.06,.65);
 float dust=smoothstep(.47,.75,noise(p*62.))*.17;
 ALBEDO=mix(fabric,vec3(.24,.19,.12),mud)+vec3(.13,.115,.08)*dust+micro*.012*aa;
 ROUGHNESS=mix(.94,.77,mud);
 if(authored_maps){NORMAL_MAP=texture(normal_texture,UV).rgb;NORMAL_MAP_DEPTH=.85;}
 else {NORMAL_MAP=normalize(vec3(micro*.06*aa,sin(p.y*190.+p.x*13.)*.09,1.))*.5+.5;NORMAL_MAP_DEPTH=.5;}
}
