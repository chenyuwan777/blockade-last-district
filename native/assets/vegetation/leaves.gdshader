shader_type spatial;
uniform float species=0.;
varying vec3 leaf_color;
varying float side;
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
void vertex(){
 leaf_color=pow(COLOR.rgb,vec3(1.65));side=NORMAL.y;
 vec3 p=(MODEL_MATRIX*vec4(0.,0.,0.,1.)).xyz;
 float phase=INSTANCE_CUSTOM.y*6.283;
 float breeze=sin(TIME*1.35+p.x*.7+p.z*.42+phase)+.22*sin(TIME*3.2+phase);
 float free_tip=smoothstep(.12,1.,UV.y);
 VERTEX.y+=breeze*.035*free_tip+sin(UV.y*3.1416)*(INSTANCE_CUSTOM.x-.5)*.16*pow(abs(UV.x-.5)*2.,2.);
 VERTEX.x+=sin(TIME*2.+phase)*.015*free_tip;
}
void fragment(){
 float x=abs(UV.x-.5);
 float rib=1.-smoothstep(.006,.019,x);
 float veins=1.-smoothstep(.010,.026,abs(fract(UV.y*9.-x*3.2)-.5));
 if(species>1.5){veins=1.-smoothstep(.015,.045,abs(fract(atan(UV.x-.5,UV.y+.04)*15.)-.5));}
 float grain=hash(floor(UV*320.));
 float aa=1.-smoothstep(.015,.06,length(fwidth(UV)));
 float edge=smoothstep(.39,.5,x);
 vec3 green=leaf_color*(.82+.14*grain*aa);
 green=mix(green,green*vec3(1.22,.98,.69),edge*.18);
 ALBEDO=green+leaf_color*(rib*.22+veins*.09);
 ROUGHNESS=side>0.0?.59:.85;
 SPECULAR=.22;
 NORMAL_MAP=normalize(vec3(sin(UV.y*56.-x*20.)*.08*aa,veins*.14*aa,1.))*.5+.5;
 NORMAL_MAP_DEPTH=.65;
 BACKLIGHT=leaf_color*.18;
 if(side<0.)ALBEDO=mix(ALBEDO,vec3(.16,.20,.105),.16);
}
