shader_type spatial;
render_mode diffuse_toon, specular_disabled, cull_back;

uniform sampler2D albedo_tex : source_color, hint_default_white;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float shade_lift = 0.22;

void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb * tint.rgb;
	// neutralise painted red markings on the skin without touching the cloth
	float redness = c.r - max(c.g, c.b);
	if (redness > 0.10) {
		float grey = dot(c, vec3(0.299, 0.587, 0.114));
		c = mix(c, vec3(grey), clamp(redness * 2.2, 0.0, 0.85));
	}
	ALBEDO = c;
	ROUGHNESS = 0.9;
	SPECULAR = 0.0;
}
