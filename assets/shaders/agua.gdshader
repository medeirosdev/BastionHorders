shader_type spatial;
// Água: ondas (vértice + dois mapas de normal rolando), cor pela profundidade
// (raso → fundo), refração do que está embaixo, espuma na margem e reflexo
// do céu pelo ângulo de visão (Fresnel). `gelo` deixa tudo parado e branco.
render_mode blend_mix, depth_draw_never, cull_back, specular_schlick_ggx;

uniform vec3 cor_raso : source_color = vec3(0.22, 0.62, 0.72);
uniform vec3 cor_fundo : source_color = vec3(0.04, 0.18, 0.32);
uniform vec3 cor_ceu : source_color = vec3(0.62, 0.78, 0.92);
uniform float profundidade_max = 1.3;
uniform float ondas = 1.0;
uniform float gelo = 0.0;
uniform sampler2D normal_a : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_b : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_profundidade : hint_depth_texture, filter_linear_mipmap;
uniform sampler2D tex_tela : hint_screen_texture, filter_linear_mipmap;

varying vec3 pos_mundo;

void vertex() {
	pos_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * (1.0 - gelo);
	VERTEX.y += (sin(pos_mundo.x * 1.4 + t * 1.6) * 0.5 + cos(pos_mundo.z * 1.1 + t * 1.2) * 0.5) * 0.035 * ondas * (1.0 - gelo);
}

void fragment() {
	float t = TIME * (1.0 - gelo);
	vec2 uv1 = pos_mundo.xz * 0.11 + vec2(t * 0.022, t * 0.015);
	vec2 uv2 = pos_mundo.xz * 0.19 + vec2(-t * 0.018, t * 0.027);
	vec3 n = normalize(texture(normal_a, uv1).rgb * 2.0 - 1.0 + texture(normal_b, uv2).rgb * 2.0 - 1.0);
	NORMAL_MAP = n * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = mix(0.55 * ondas, 0.1, gelo);

	// profundidade da água neste pixel (fundo - superfície, em metros de vista)
	float d = texture(tex_profundidade, SCREEN_UV).r;
	vec4 fundo = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	fundo.xyz /= fundo.w;
	float prof = max(0.0, VERTEX.z - fundo.z);
	float k = clamp(prof / profundidade_max, 0.0, 1.0);

	// refração: desloca a leitura da tela pela normal (menos perto da margem)
	vec2 desloc = n.xy * 0.018 * k * (1.0 - gelo);
	vec3 embaixo = texture(tex_tela, SCREEN_UV + desloc).rgb;
	vec3 agua = mix(cor_raso, cor_fundo, smoothstep(0.0, 1.0, k));
	vec3 cor = mix(embaixo * mix(vec3(1.0), cor_raso * 1.6, 0.6), agua, clamp(k * 1.15 + 0.18, 0.0, 1.0));

	// reflexo do céu nas bordas do olhar
	float fres = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	cor = mix(cor, cor_ceu, fres * 0.55);

	// espuma na margem, pulsando devagar
	float faixa = 1.0 - smoothstep(0.0, 0.22, prof);
	float pulso = 0.65 + 0.35 * sin(t * 1.8 + pos_mundo.x * 2.3 + pos_mundo.z * 1.7);
	float espuma = faixa * pulso * (1.0 - gelo);
	cor = mix(cor, vec3(0.93, 0.97, 1.0), espuma * 0.75);

	// gelo: branco azulado, opaco e fosco
	cor = mix(cor, vec3(0.82, 0.9, 0.97) * (0.9 + 0.1 * n.x), gelo * 0.85);

	ALBEDO = cor;
	ROUGHNESS = mix(0.05, 0.4, gelo);
	SPECULAR = 0.7;
	METALLIC = 0.0;
}
