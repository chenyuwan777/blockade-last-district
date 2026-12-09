shader_type spatial;
render_mode cull_disabled;

uniform sampler2D atlas_tex : source_color, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(0.68, 0.72, 0.67, 1.0);

void fragment() {
 vec3 color = texture(atlas_tex, UV).rgb;
 float gray = dot(color, vec3(0.2126, 0.7152, 0.0722));
 ALBEDO = mix(color, vec3(gray), 0.68) * tint.rgb;
 ROUGHNESS = 0.94;
}
