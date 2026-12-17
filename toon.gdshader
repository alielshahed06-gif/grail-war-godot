shader_type spatial;
render_mode diffuse_toon, specular_disabled, cull_back;

uniform sampler2D albedo_tex : source_color, hint_default_white;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float shade_lift = 0.22;

void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb * tint.rgb;
	ALBEDO = c;
	ROUGHNESS = 0.9;
	SPECULAR = 0.0;
}
