shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://hold/night/moisture.gdshaderinc"
uniform int finish = 0;
uniform bool moving_part = false;
uniform mat4 world_to_part;
varying vec3 world;
varying vec3 surface_normal;
varying vec3 stain;
varying vec3 loom;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	// Instance scales can be very unequal on pipes, folds and rounded trim.
	mat3 m = mat3(MODEL_MATRIX);
	vec3 scale2 = vec3(dot(m[0],m[0]),dot(m[1],m[1]),dot(m[2],m[2]));
	surface_normal = normalize(m * (NORMAL / max(scale2, vec3(1e-9))));
	stain = COLOR.rgb;
	loom=VERTEX*sqrt(scale2);
}

float hash(vec2 p) {
	vec3 q = fract(p.xyx * vec3(.1031,.1030,.0973));
	q += dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
float noise(vec2 p) {
	vec2 u=fract(p);
	u=u*u*(3.-2.*u);
	vec2 a=floor(p);
	return mix(mix(hash(a),hash(a+vec2(1.,0.)),u.x),mix(hash(a+vec2(0.,1.)),hash(a+1.),u.x),u.y);
}
float dist_edge(vec2 p) {
	vec2 q=abs(fract(p)-.5);
	return .5-max(q.x,q.y);
}
float motif(vec2 p, float spread) {
	vec2 xy=fract(p)-.5;
	float a=atan(xy.y,xy.x+.0001);
	float r=length(xy);
	float petal=.212+.087*cos(a*6.);
	return (1.-smoothstep(petal-spread,petal+spread,r))*smoothstep(.02,.1,r);
}
void fragment() {
	vec3 n=normalize(surface_normal);
	// Keep the surface derivatives in world space, but sample grain and
	// patina in the coordinates of the moving assembly.
	vec3 pos=world;
	vec3 axis=abs(n);
	if (moving_part) {
		pos=(world_to_part*vec4(world,1.)).xyz;
		axis=abs(mat3(world_to_part)*n);
	}
	bool flat_side=axis.y>max(axis.x,axis.z);
	vec2 p=flat_side ? pos.xz : (axis.x>axis.z ? pos.zy : pos.xy);
	float pixel=max(.0001,length(fwidth(p))*.63);
	float micro=1.-smoothstep(.006,.031,pixel);
	float grain=(noise(p*81.)-.5)*micro;
	float broad=noise(p*.85);
	float blot=noise(p*3.3)*.52+broad*.48;
	float mid=noise(p*16.);
	float rough=.62;
	float metal=0.;
	float relief=.0007*grain;
	vec3 col=stain;
	float wear=.88+.22*blot+.09*grain;
	vec3 glow=vec3(0.);
	float occlusion=1.;
	if (finish==1) {
		// Long heartwood lines and darker pores follow the cut.
		vec2 g=flat_side ? p : p.yx;
		if (moving_part) {
			// Saw cuts cross the fibres at the ends. On the broad face
			// bend the longer growth lines around the darker knot cores.
			g=p;
			if (axis.x>max(axis.z,axis.y)) {
				g.y=length(p-vec2(.072,-.052));
			} else if (!flat_side) {
				vec2 centre=pos.y<0. ? vec2(-.218,-.092) : vec2(.328,.048);
				vec2 v=(p-centre)*vec2(6.4,18.);
				float d=length(v);
				g.y+=.028*v.y*exp(-2.2*d*d)+step(0.,pos.y)*.617;
				float knot=1.-smoothstep(.095,.18+pixel*14.,d);
				col*=1.-.44*knot;
				relief-=.0008*knot;
			}
		}
		float waves=noise(g*vec2(1.8,7.))+.32*noise(g*3.3);
		float ring=g.y*81.+waves*3.3;
		float vein=noise(vec2(g.x*3.,ring));
		float streak=(1.-smoothstep(.004,.023,pixel))*sin(ring*5.);
		col*=vec3(.72,.63,.55)+vec3(.52,.63,.69)*vein;
		wear*=.9+.22*blot+.069*streak;
		rough=.38+.21*vein;
		relief+=.0016*(vein+.17*streak);
	} else if (finish==2 || finish==12 || finish==13) {
		bool street=finish==12;
		bool outer=finish==13;
		vec2 t=p*(street ? vec2(2.45,4.9) : outer ? vec2(8.,9.) : vec2(4.5));
		if (street) { t.x+=mod(floor(t.y),2.)*.5; }
		float tile=hash(floor(t));
		float edge=dist_edge(t);
		float aa=min(.38,pixel*(street ? 3.5 : outer ? 8. : 4.5));
		float grout=(1.-smoothstep(.014-aa*.5,.047+aa*.5,edge))*(1.-smoothstep(.18,.48,aa));
		wear*=(.8+tile*.29)*(1.-.55*grout);
		rough=(street ? .62 : .34)+.14*blot+.26*grout;
		relief+=.0023*(1.-grout)+.0009*mid;
		if (street) {
			wear*=.63+.56*blot;
			rough-=.29*smoothstep(.47,.68,blot);
		} else if (outer) {
			float leak=noise(p*vec2(12.,.86))*.43+blot*.39+mid*.18;
			float damp=smoothstep(.47,.82,leak)+.55*(1.-smoothstep(.1,.64,world.y));
			wear*=1.-min(.69,.62*damp);
			col*=mix(vec3(1.),vec3(.71,.73,.58),min(damp,1.));
			rough+=damp*.28;
		}
	} else if (finish==3) {
		float patina=smoothstep(.54,.74,.58*blot+.31*mid+.11*noise(p*37.));
		col=mix(col,vec3(.19,.078,.028),patina*.58);
		metal=.61-.34*patina;
		rough=.31+.25*blot+.22*patina;
		relief+=.0014*patina;
	} else if (finish==4) {
		// Damp aggregate, pools in low spots and water gathered by the curb.
		float curb=abs(max(abs(p.x),abs(p.y))-8.19);
		float gutter=1.-smoothstep(.03,.56,curb);
		float pool=smoothstep(.49,.56,blot*.79+mid*.11+noise(p*.29)*.10+.145*gutter);
		float hairline=1.-smoothstep(.0,.016+pixel,abs(noise(p*1.29+.06*mid)-.51));
		wear*=(.68+.61*blot+.38*grain+.18*(mid-.5))*(1.-.48*pool)*(1.-.53*hairline);
		rough=mix(.83,.12+.06*mid,pool);
		relief=(.0031*grain+.004*mid-.0026*hairline)*(1.-.95*pool);
	} else if (finish==5) {
		glow=col*2.1;
	} else if (finish==6 || finish==9 || finish==10 || finish==11) {
		rough=.92;
		// Follow the drape's UV and the actual yaw of upholstered seats.
		vec2 cloth=finish==10?UV*vec2(1.72,1.21):(flat_side?loom.xz:vec2(loom.x+loom.z,loom.y));
		float thread=1.-smoothstep(.0007,.0031,length(fwidth(cloth)));
		vec2 yarn=cloth*vec2(2187.,2040.);
		float weave=sin(yarn.x)*sin(yarn.y)*thread;
		float nap=(noise(cloth*vec2(18.,194.))-.5)*micro;
		rough=clamp(.863+.104*nap-.044*weave,.76,.98);
		wear*=1.+.122*nap;
		wear*=.89+.20*mid+.15*grain+.07*weave;
		relief+=.000095*weave+.00028*nap;
		if (finish==9) {
			vec2 uv=UV*vec2(9.,8.);
			float d=clamp(length(fwidth(uv))*.53,.013,.29);
			uv.x+=.5*mod(floor(uv.y),2.);
			float flower=motif(uv,d);
			col=mix(col,vec3(.37,.083,.052),.73*flower);
			col=mix(col,vec3(.26,.31,.16),.52*motif(uv+vec2(.4,.36),d));
			float binding=1.-smoothstep(.011,.019,dist_edge(UV));
			col*=1.-.51*binding;
			if (UV.y<.126) { col=mix(vec3(.81,.67,.49),col,.13+.37*binding); }
			relief+=.0017*flower;
		} else if (finish==10) {
			vec2 seam=min(UV,1.-UV)*vec2(1.72,1.21);
			float from_edge=min(seam.x,seam.y);
			float row=abs(from_edge-.014);
			float stitch=(1.-smoothstep(.00037,.0011,row))*smoothstep(-.62,.04,cos((seam.x<seam.y?cloth.y:cloth.x)*1060.))*thread;
			relief+=.00055*(1.-smoothstep(.012,.018,from_edge))+.00044*stitch;
			wear*=1.-.29*stitch;
			vec2 squares=abs(fract(UV*vec2(14.,10.))-.5);
			vec2 stripe=smoothstep(vec2(.205),vec2(.26),squares);
			col=mix(col,vec3(.26,.046,.024),.45*(stripe.x+stripe.y));
			col*=.71+.29*smoothstep(.009,.014,dist_edge(UV));
			// A partial tea ring and the contact patches beneath the feet of the dishes.
			vec2 q=world.xz-vec2(3.95,2.46);
			float tea=abs(length(q-vec2(-.224,.227))-.043);
			col*=1.-.24*(1.-smoothstep(.0007,.004,tea))*(.11+.89*smoothstep(.31,.73,mid));
			float foot=min(length(q)-.069,length(vec2(abs(q.x)-.35,q.y))-.055);
			foot=min(foot,length(q+vec2(.09,.21))-.035);
			occlusion*=mix(.53,1.,smoothstep(-.006,.032,foot));
		} else if (finish==11) {
			vec2 rug=p-vec2(-3.64,2.01);
			float border=min(1.24-abs(rug.x),.82-abs(rug.y));
			float delta=clamp(pixel*2.6,.011,.26);
			float rosette=motif(rug*3.3+.5,delta);
			float trim=1.-smoothstep(.003,.012+pixel,abs(abs(border-.135)-.078));
			float diamonds=abs(fract((rug.x+rug.y)*5.)-.5);
			col=mix(col,vec3(.56,.31,.14),.38*rosette+.54*trim);
			if (abs(border-.135)<.062) { col=mix(vec3(.06,.09,.075),vec3(.52,.29,.13),smoothstep(.24,.34,diamonds)); }
		}
	} else if (finish==7) {
		float height=mod(world.y+.025,3.24);
		float grime=(1.-smoothstep(.01,.54,height))*.23;
		float scuff=blot*.51+mid*.28+.21*noise(p*46.);
		float chip=smoothstep(.635,.73,scuff+.065*grime);
		col=mix(col,vec3(.27,.213,.153),chip*.78);
		wear*=(.68+.42*blot+.19*mid)*(1.-grime);
		relief+=.0022*mid-.004*chip;
		rough=.94;
	} else if (finish==8) {
		rough=.22+.08*blot;
		relief=0.;
	} else if (finish==14) {
		float faded=smoothstep(.29,.59,.54*blot+.31*mid+.15*noise(p*55.));
		col=mix(vec3(.061,.063,.06),col,.74*faded);
		rough=.42+.37*faded;
	}
	float water=0.;
	if (!moving_part) {
		water=surface_water(world,n);
	} else if (finish==1 && rain_bounds.z>0.) {
		// Unfold only the top and the outside face. A wet end grain
		// should not stain the dry room-side face or the hardware.
		vec3 local_normal=mat3(world_to_part)*n;
		bool top=local_normal.y>.55 && pos.y>rain_band.x-.003;
		bool front=local_normal.z>.55 && pos.z>rain_band.y-.003;
		if (top || front) {
			vec2 point=pos.xy;
			if (top) {point.y=rain_band.x+rain_band.y-pos.z;}
			vec2 uv=(point-rain_bounds.xy)/rain_bounds.zw;
			water=smoothstep(.006,.88,textureLod(rain_film,uv,0.).r);
		}
	}
	if (water>0.) {
		// Woven linen and the seat absorb water, stone keeps a sharper film.
		bool woven=finish==6 || finish==10;
		float saturation=clamp(water*(.93+.12*mid+.08*grain),0.,1.);
		col*=1.-saturation*(woven?.38:(moving_part?.34:.29));
		if(woven){
			float hem=smoothstep(.018,.13,water)*(1.-smoothstep(.15,.46,water));
			col*=1.-hem*(.068+.065*mid);
		}
		rough=mix(rough,woven?.59:(moving_part?.34+.07*mid:.135),saturation);
		relief*=1.-saturation*(woven?.19:(moving_part?.28:.67));
	}
	// Indirect light falls off where the upstairs finish meets skirting.
	if (world.y>3.22 && world.y<3.28 && flat_side) {
		float rim=min(5.91-abs(world.x),5.91-abs(world.z));
		float wall=min(abs(world.x+1.65),abs(world.x-1.91));
		if (abs(world.x-.13)>1.8) { wall=min(wall,abs(world.z-.32)); }
		occlusion=.61+.39*smoothstep(.04,.44,min(rim,wall));
	}
	// Height gradient in world space. No tangent/UV seam dependence.
	vec3 dx=dFdx(world);
	vec3 dy=dFdy(world);
	vec3 cx=cross(dy,n);
	vec3 cy=cross(n,dx);
	float det=dot(dx,cx);
	vec3 slope=(cx*dFdx(relief)+cy*dFdy(relief))*sign(det)/max(.00000001,abs(det));
	n=normalize(n-slope/max(1.,length(slope)*1.85));
	NORMAL=normalize(mat3(VIEW_MATRIX)*n);
	ALBEDO=col*wear;
	AO=occlusion;
	EMISSION=glow;
	ROUGHNESS=clamp(rough,.08,1.);
	METALLIC=metal;
}
