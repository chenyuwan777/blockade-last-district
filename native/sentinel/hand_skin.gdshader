shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D skin_color : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D skin_normal : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D skin_specular : filter_linear_mipmap_anisotropic;
uniform vec4 complexion : source_color = vec4(1.0);
uniform float squeeze = 0.;
uniform mat4 world_to_magazine;
uniform vec4 sections[4];
uniform vec3 half_span;
uniform vec2 work_pressure=vec2(0.);
uniform mat4 world_to_beam;
uniform vec3 beam_extent;
uniform vec3 latch_center;
varying float contact;

void vertex() {
	contact = 0.;
	if (squeeze > 0.) {
		// The live skinned vertex and the four casing sections are in
		// magazine space. The pressure tint falls off just past the ribs.
		vec3 p = (world_to_magazine * MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
		float gap = 1.;
		for (int i = 0; i < 4; i++) {
			vec4 s = sections[i];
			vec2 d = p.xy - s.xy;
			vec3 local = vec3(dot(d, s.zw), dot(d, vec2(-s.w,s.z)), p.z);
			gap = min(gap, length(max(abs(local) - half_span, vec3(0.))));
		}
		contact = squeeze * (1. - smoothstep(.001, .0055, gap));
	}
	// Local pressure follows the actual moving surfaces, never a whole
	// finger or a pre-painted patch on the hand.
	if (work_pressure.x + work_pressure.y > 0.) {
		vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
		vec3 q=(world_to_beam*vec4(p,1.)).xyz;
		vec3 outside=max(abs(q)-beam_extent,vec3(0.));
		float base=length(vec3(outside.x,q.y+beam_extent.y,outside.z));
		float timber=work_pressure.x*(1.-smoothstep(.001,.007,base));
		float pad=work_pressure.y*(1.-smoothstep(.001,.006,abs(p.z-latch_center.z)));
		pad*=1.-smoothstep(.016,.022,length(p.xy-latch_center.xy));
		contact=max(contact,max(timber,pad));
	}
}

// Atlas coordinates keep fine detail on the skin through finger flexion.
// Fade out the relief before its spatial frequency exceeds the pixel grid.
float hash(vec2 p) {
	vec3 q = fract(p.xyx * vec3(.1031,.11369,.13787));
	q += dot(q, q.yzx + 19.19);
	return fract((q.x + q.y) * q.z);
}

void fragment() {
	vec3 skin = texture(skin_color,UV).rgb * complexion.rgb;
	float oil = texture(skin_specular,UV).r;
	vec2 p = UV * vec2(textureSize(skin_color,0)) * 1.25;
	vec2 cell = floor(p);
	vec2 delta = fract(p) - vec2(.24) - .52 * vec2(hash(cell),hash(cell+17.));
	float detail = 1. - smoothstep(.4,1.2,length(fwidth(p)));
	float pore = exp(-dot(delta,delta)*39.) * detail;
	// Slight blanching under pressure; no permanent mark after release.
	float value = dot(skin,vec3(.2126,.7152,.0722));
	skin = mix(skin, vec3(value)*vec3(1.23,1.07,.92), .32*contact);
	ALBEDO = skin * (1.-.055*pore);
	vec3 relief = texture(skin_normal,UV).rgb;
	relief.xy -= delta * pore * .42;
	NORMAL_MAP = relief;
	NORMAL_MAP_DEPTH = .48;
	ROUGHNESS = clamp(.705 - oil*.265 + .05*pore - .035*contact,.38,.83);
	SPECULAR = .315;
	SSS_STRENGTH = .106;
}
