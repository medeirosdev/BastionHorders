shader_type spatial;
// Estandarte pendurado (textura em pixel art): balança devagar com o vento.
render_mode cull_disabled, diffuse_burley;

uniform sampler2D tex : source_color, filter_nearest;

void vertex() {
	float solto = UV.y;
	VERTEX.z += sin(TIME * 2.4 + UV.y * 5.0 + NODE_POSITION_WORLD.x) * 0.06 * solto;
	VERTEX.x += sin(TIME * 1.7 + UV.y * 3.0) * 0.02 * solto;
}

void fragment() {
	vec4 c = texture(tex, UV);
	if (c.a < 0.5) {
		discard;
	}
	ALBEDO = c.rgb;
	ROUGHNESS = 0.9;
}
