shader_type spatial;
// Névoa de guerra em tela cheia: reconstrói a posição no mundo de cada pixel
// pela profundidade e escurece conforme a textura de visão do time
// (L: 1 = visível, ~0.4 = explorado, 0 = nunca visto).
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, blend_mix, fog_disabled, shadows_disabled;

uniform sampler2D tex_profundidade : hint_depth_texture, filter_nearest;
uniform sampler2D nevoa : filter_linear, repeat_disable;
uniform vec2 tamanho_mapa = vec2(128.0, 128.0);
uniform vec3 cor_nevoa : source_color = vec3(0.025, 0.035, 0.06);
uniform float forca = 0.9;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	float d = texture(tex_profundidade, SCREEN_UV).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	v.xyz /= v.w;
	vec3 mundo = (INV_VIEW_MATRIX * vec4(v.xyz, 1.0)).xyz;
	vec2 uv = mundo.xz / tamanho_mapa;
	float vis = texture(nevoa, uv).r;
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) {
		vis = 0.0;
	}
	// ruído leve para a borda não parecer uma grade
	float n = fract(sin(dot(floor(mundo.xz * 2.0), vec2(12.9898, 78.233))) * 43758.5453);
	vis = clamp(vis + (n - 0.5) * 0.06, 0.0, 1.0);
	float a = 1.0 - smoothstep(0.02, 0.95, vis);
	ALBEDO = cor_nevoa;
	ALPHA = a * forca;
}
