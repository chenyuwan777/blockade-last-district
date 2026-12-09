shader_type spatial;
uniform vec4 tint : source_color = vec4(0.22,0.26,0.19,1.0);
uniform float metal = 0.0;
uniform float surface_roughness = 0.88;
uniform float fabric = 1.0;
uniform bool camouflage = false;
varying vec3 surface_position;
float hash(vec3 p){return fract(sin(dot(p,vec3(127.1,311.7,74.7)))*43758.5453);}
float noise(vec3 p){
 vec3 i=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);
 return mix(mix(mix(hash(i),hash(i+vec3(1,0,0)),f.x),mix(hash(i+vec3(0,1,0)),hash(i+vec3(1,1,0)),f.x),f.y),mix(mix(hash(i+vec3(0,0,1)),hash(i+vec3(1,0,1)),f.x),mix(hash(i+vec3(0,1,1)),hash(i+vec3(1,1,1)),f.x),f.y),f.z);
}
void vertex(){surface_position=VERTEX;}
void fragment(){
 vec3 p=surface_position;
 float mottling=noise(p*65.0)*0.13+noise(p*9.0)*0.14;
 float thread=sin((p.x+p.z)*2400.0)*sin(p.y*2400.0);
 float aa=1.0-smoothstep(0.006,0.018,length(fwidth(p)));
 float wear=smoothstep(0.57,0.85,noise(p*110.0))*0.11;
 vec3 pigment=tint.rgb;
 if(camouflage){float n=noise(p*24.+noise(p*48.)*2.);pigment=mix(vec3(.37,.36,.25),vec3(.19,.23,.13),smoothstep(.41,.46,n));pigment=mix(pigment,vec3(.105,.105,.065),smoothstep(.65,.71,n));}
 if(camouflage){pigment=pow(pigment,vec3(1.6));}
 float dirt=smoothstep(.47,.74,noise(p*38.));
 pigment=mix(pigment,vec3(.20,.16,.10),dirt*.24*fabric);
 ALBEDO=pigment*(0.81+mottling+fabric*thread*0.025*aa)+vec3(wear)*(1.0-fabric)*0.20;
 ROUGHNESS=clamp(surface_roughness+(mottling-0.12)*0.20,0.15,1.0);
 METALLIC=metal;
 NORMAL_MAP=normalize(vec3(thread*.07*aa,cos(p.y*160.+sin(p.x*65.))*.11*fabric,1.0))*.5+.5;
 NORMAL_MAP_DEPTH=.5;
}
